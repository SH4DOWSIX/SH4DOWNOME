//! Sound devices that come, go and misbehave, played in real time without a sound card.

use std::sync::{Mutex, MutexGuard};
use std::thread::JoinHandle;

use sh4downome_core::{
    Accents, BarPlan, BeatUnit, Practice, Rhythm, Tempo, TimeSignature, built_in_subdivisions,
};

use super::*;
use crate::controls::Command;
use crate::fade::Volume;
use crate::mixer::Mixer;
use crate::player::Player;
use crate::sounds::{ClickSounds, SoundSet};

const LONG_ENOUGH: Duration = Duration::from_secs(10);

/// What the simulated computer has connected.
#[derive(Clone, Default)]
struct Computer(Arc<Mutex<State>>);

#[derive(Default)]
struct State {
    device: Option<FakeDevice>,
    /// Rings when the default device changes.
    alarm: Option<Alarm>,
    /// Everything that was heard on each stream.
    heard: Vec<Vec<f32>>,
}

#[derive(Clone, Copy)]
struct FakeDevice {
    name: &'static str,
    hz: u32,
    behaviour: Behaviour,
}

#[derive(Clone, Copy, PartialEq)]
enum Behaviour {
    Works,
    Refuses,
    /// Stops asking for sound after a moment, and says nothing.
    Stalls,
}

struct FakeStream {
    closing: Arc<AtomicBool>,
    thread: Option<JoinHandle<()>>,
}

impl Computer {
    fn state(&self) -> MutexGuard<'_, State> {
        self.0.lock().unwrap()
    }

    fn connect(&self, name: &'static str, hz: u32, behaviour: Behaviour) {
        self.change_device(Some(FakeDevice {
            name,
            hz,
            behaviour,
        }));
    }

    fn change_device(&self, device: Option<FakeDevice>) {
        let mut state = self.state();
        state.device = device;
        if let Some(alarm) = state.alarm.take() {
            alarm.raise();
        }
    }
}

impl Output for Computer {
    type Device = (FakeDevice, Computer);

    fn find_device(&mut self) -> Result<Self::Device, OutputError> {
        let device = self.state().device.ok_or(OutputError::NoDevice)?;
        Ok((device, self.clone()))
    }
}

impl OutputDevice for (FakeDevice, Computer) {
    type Stream = FakeStream;

    fn name(&self) -> String {
        self.0.name.to_owned()
    }

    fn sample_rate(&self) -> SampleRate {
        SampleRate::new(self.0.hz).unwrap()
    }

    fn play(&self, mut renderer: LentRenderer, alarm: Alarm) -> Result<FakeStream, OutputError> {
        let (device, computer) = self.clone();
        if device.behaviour == Behaviour::Refuses {
            return Err(OutputError::Refused("busy".to_owned()));
        }
        let mut state = computer.state();
        state.alarm = Some(alarm);
        state.heard.push(Vec::new());
        let stream = state.heard.len() - 1;
        drop(state);

        let closing = Arc::new(AtomicBool::new(false));
        let is_closing = closing.clone();
        let thread = thread::spawn(move || {
            let begins = Instant::now();
            let mut block = vec![0.0; device.hz as usize / 100];
            for index in 0.. {
                let stalled = device.behaviour == Behaviour::Stalls && index > 20;
                if !stalled {
                    let heard_at = begins + Duration::from_millis(10) * (index + 2);
                    renderer.fill(&mut block, 1, heard_at);
                    computer.state().heard[stream].extend(&block);
                }
                if is_closing.load(Ordering::Relaxed) {
                    return;
                }
                let next = begins + Duration::from_millis(10) * (index + 1);
                thread::sleep(next.saturating_duration_since(Instant::now()));
            }
        });
        Ok(FakeStream {
            closing,
            thread: Some(thread),
        })
    }
}

impl Drop for FakeStream {
    fn drop(&mut self) {
        self.closing.store(true, Ordering::Relaxed);
        self.thread.take().unwrap().join().unwrap();
    }
}

fn start_playing(computer: &Computer) -> Player {
    let quarters = built_in_subdivisions(BeatUnit::Quarter).unwrap().remove(0);
    let bar = BarPlan::new(
        TimeSignature::new(4, 4).unwrap(),
        &Rhythm::Subdivision(quarters.pattern),
        Accents::NONE,
    )
    .unwrap();
    let sounds = ClickSounds::load(SampleRate::COMMON).unwrap();
    // Metal rings the longest, so the sound is likely to be cut off in the middle of it.
    let tempo = Tempo::new(300).unwrap();
    let mixer = Mixer::new(sounds, SoundSet::Metal, Volume::FULL, bar, tempo);
    let mut player = Player::play_on(computer.clone(), mixer).unwrap();
    player.send(Command::Start(Practice::default()));
    player
}

/// Waits for news about the device, and checks that the beat never misses a step meanwhile.
fn next_news(player: &mut Player, last_beat: &mut Option<Instant>) -> PlayerEvent {
    let begins = Instant::now();
    while begins.elapsed() < LONG_ENOUGH {
        match player.next_event() {
            Some(PlayerEvent::Heard(heard)) => check_beat(heard.heard_at, last_beat),
            Some(news) => return news,
            None => thread::sleep(Duration::from_millis(5)),
        }
    }
    panic!("nothing happened");
}

fn listen_for(length: Duration, player: &mut Player, last_beat: &mut Option<Instant>) {
    let begins = Instant::now();
    while begins.elapsed() < length {
        match player.next_event() {
            Some(PlayerEvent::Heard(heard)) => check_beat(heard.heard_at, last_beat),
            Some(news) => panic!("unexpected {news:?}"),
            None => thread::sleep(Duration::from_millis(5)),
        }
    }
}

fn check_beat(heard_at: Instant, last_beat: &mut Option<Instant>) {
    if let Some(last) = last_beat {
        let gap = heard_at.saturating_duration_since(*last);
        let error = gap.abs_diff(Duration::from_millis(200));
        assert!(error < Duration::from_millis(1), "a beat of {gap:?}");
    }
    *last_beat = Some(heard_at);
}

fn playing_on(device: &str) -> PlayerEvent {
    PlayerEvent::PlayingOn {
        device: device.to_owned(),
    }
}

#[test]
fn playback_follows_the_default_device_without_missing_a_beat() {
    let computer = Computer::default();
    computer.connect("speakers", 48_000, Behaviour::Works);
    let mut player = start_playing(&computer);
    let beat = &mut None;
    assert_eq!(next_news(&mut player, beat), playing_on("speakers"));
    listen_for(Duration::from_millis(900), &mut player, beat);

    computer.connect("headphones", 44_100, Behaviour::Works);
    assert_eq!(next_news(&mut player, beat), playing_on("headphones"));
    listen_for(Duration::from_millis(900), &mut player, beat);
    drop(player);

    let heard = &computer.state().heard;
    assert_eq!(heard.len(), 2);
    for sound in heard {
        assert!(sound.iter().any(|sample| sample.abs() > 0.1));
        // Faded out before the stream was closed, so there is no pop.
        assert!(sound[sound.len() - 480..].iter().all(|&s| s == 0.0));
    }
}

#[test]
fn playback_goes_on_silently_until_there_is_a_device() {
    let computer = Computer::default();
    let mut player = start_playing(&computer);
    let beat = &mut None;
    let no_device = PlayerEvent::NoSound(OutputError::NoDevice);
    assert_eq!(next_news(&mut player, beat), no_device);
    // Reported only once, although it keeps trying.
    listen_for(Duration::from_millis(1_300), &mut player, beat);
    assert!(beat.is_some(), "the beat should be visible");

    computer.connect("headphones", 48_000, Behaviour::Works);
    assert_eq!(next_news(&mut player, beat), playing_on("headphones"));
    listen_for(Duration::from_millis(600), &mut player, beat);
    computer.change_device(None);
    assert_eq!(next_news(&mut player, beat), no_device);
    listen_for(Duration::from_millis(600), &mut player, beat);
}

#[test]
fn a_device_that_refuses_is_tried_again() {
    let computer = Computer::default();
    computer.connect("speakers", 48_000, Behaviour::Refuses);
    let mut player = start_playing(&computer);
    let beat = &mut None;
    let refused = PlayerEvent::NoSound(OutputError::Refused("busy".to_owned()));
    assert_eq!(next_news(&mut player, beat), refused);
    computer.connect("speakers", 48_000, Behaviour::Works);
    assert_eq!(next_news(&mut player, beat), playing_on("speakers"));
}

#[test]
fn a_device_that_goes_quiet_is_opened_again() {
    let computer = Computer::default();
    computer.connect("speakers", 48_000, Behaviour::Stalls);
    let mut player = start_playing(&computer);
    let beat = &mut None;
    assert_eq!(next_news(&mut player, beat), playing_on("speakers"));
    // Without raising the alarm.
    computer.state().device = Some(FakeDevice {
        name: "speakers again",
        hz: 48_000,
        behaviour: Behaviour::Works,
    });
    assert_eq!(next_news(&mut player, beat), playing_on("speakers again"));
    listen_for(Duration::from_millis(600), &mut player, beat);
}

#[test]
fn closing_is_quick_with_and_without_a_device() {
    let computer = Computer::default();
    for connected in [false, true] {
        if connected {
            computer.connect("speakers", 48_000, Behaviour::Works);
        }
        let player = start_playing(&computer);
        thread::sleep(Duration::from_millis(300));
        let begins = Instant::now();
        drop(player);
        assert!(begins.elapsed() < Duration::from_millis(400));
    }
}
