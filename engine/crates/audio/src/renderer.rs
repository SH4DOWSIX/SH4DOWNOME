use std::mem;
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::time::{Duration, Instant};

use sh4downome_core::{BarPlan, SampleRate};

use crate::checkup::Checkup;
use crate::controls::{Command, PlayerEvent};
use crate::fade::StopFade;
use crate::mixer::Mixer;
use crate::queue::{Receiver, Sender};
use crate::reports::{Block, Reports};
use crate::samples_in_ms;
use crate::sounds::{ClickSounds, SoundError};

/// Fills the sound card's buffer, and is controlled through [`Controls`](crate::Controls).
///
/// Runs on the audio thread. Nothing there waits, allocates or frees memory.
///
/// It can be moved from one sound card to the next. The beat carries on in time, as if it had been
/// playing all along.
#[derive(Debug)]
pub struct Renderer {
    mixer: Mixer,
    commands: Receiver<Command>,
    reports: Reports,
    finished_bars: Sender<BarPlan>,
    link: Arc<Link>,
    checkup: Checkup,
    route: Route,
    /// When the mixer's next sample leaves the sound card.
    next_heard_at: Option<Instant>,
}

/// What the audio thread and the thread that looks after the sound card tell each other.
#[derive(Debug, Default)]
pub struct Link {
    /// Set to fade out, because the sound card is about to be closed.
    pub leaving: AtomicBool,
    /// Counts the times the sound card asked for sound.
    pub fills: AtomicU32,
}

/// Where the renderer is in moving between sound cards.
#[derive(Debug)]
enum Route {
    Playing,
    /// The beat carries on, but fades to silence.
    Leaving(StopFade),
    /// Silent for this many samples, until the new sound card's clock can be trusted.
    Joining(usize),
}

impl Renderer {
    /// The most sound made in one go. Commands are looked at in between.
    const BLOCK: usize = 512;
    /// Keeps commands from taking up the time meant for making sound. The rest wait for the next
    /// block.
    const COMMANDS_PER_BLOCK: usize = 64;
    /// Clicks go to the front left and right speakers. Others, if there are any, stay silent.
    const SPEAKERS: usize = 2;
    /// A sound card's first times are off by however long it takes to start. That was 35 ms on the
    /// one measured.
    const JOIN_MS: u32 = 150;
    /// After a longer gap than this the computer was asleep, and nobody expects a beat any more.
    const LONGEST_GAP: Duration = Duration::from_secs(10);

    pub(crate) fn new(
        mixer: Mixer,
        commands: Receiver<Command>,
        events: Sender<PlayerEvent>,
        finished_bars: Sender<BarPlan>,
    ) -> Self {
        Self {
            mixer,
            commands,
            reports: Reports::new(events),
            finished_bars,
            link: Arc::default(),
            checkup: Checkup::default(),
            route: Route::Playing,
            next_heard_at: None,
        }
    }

    pub(crate) fn link(&self) -> Arc<Link> {
        self.link.clone()
    }

    /// Counts each fill, and how long it took. They stay with the renderer from one sound card to
    /// the next.
    pub fn checkup(&self) -> Checkup {
        self.checkup.clone()
    }

    /// Gets ready for another sound card. Not for the audio thread, because this can load sounds.
    pub fn move_to(&mut self, sample_rate: SampleRate) -> Result<(), SoundError> {
        if sample_rate != self.mixer.sample_rate() {
            self.mixer.move_to(ClickSounds::load(sample_rate)?);
        }
        self.link.leaving.store(false, Ordering::Relaxed);
        self.route = Route::Joining(samples_in_ms(Self::JOIN_MS, sample_rate));
        Ok(())
    }

    /// Fills the sound card's buffer, which has one sample for each channel in turn.
    ///
    /// `heard_at` is when the first sample leaves the sound card.
    pub fn fill(&mut self, buffer: &mut [f32], channels: usize, mut heard_at: Instant) {
        let began = Instant::now();
        self.link.fills.fetch_add(1, Ordering::Relaxed);
        let channels = channels.max(1);
        let mut mono = [0.0; Self::BLOCK];
        for part in buffer.chunks_mut(Self::BLOCK * channels) {
            let sound = &mut mono[..part.len() / channels];
            self.render(sound, heard_at);
            for (frame, &sample) in part.chunks_exact_mut(channels).zip(&*sound) {
                frame.fill(0.0);
                for speaker in frame.iter_mut().take(Self::SPEAKERS) {
                    *speaker = sample;
                }
            }
            let length = duration_of(sound.len() as u64, self.mixer.sample_rate());
            heard_at = later(heard_at, length);
        }
        let sound = duration_of((buffer.len() / channels) as u64, self.mixer.sample_rate());
        self.checkup.count_callback(began.elapsed(), sound);
    }

    /// Keeps the beat going up to this moment while there is no sound card.
    pub fn play_silently(&mut self, until: Instant) {
        self.stop_after_long_gap(until);
        self.follow_commands();
        self.reports.send_late_end();
        self.catch_up(until);
    }

    fn render(&mut self, sound: &mut [f32], heard_at: Instant) {
        let silent = self.join(sound.len(), heard_at);
        let (silence, sound) = sound.split_at_mut(silent);
        silence.fill(0.0);
        if sound.is_empty() {
            return;
        }
        let sample_rate = self.mixer.sample_rate();
        let heard_at = later(heard_at, duration_of(silent as u64, sample_rate));
        self.stop_after_long_gap(heard_at);
        self.follow_commands();
        self.reports.send_late_end();

        let block = Block::new(&self.mixer, heard_at);
        let reports = &mut self.reports;
        self.mixer.render(sound, |event| reports.send(event, block));
        self.next_heard_at = Some(later(
            heard_at,
            duration_of(sound.len() as u64, sample_rate),
        ));
        self.fade_if_leaving(sound);
    }

    /// Lines the beat up with a new sound card. Gives how many samples to stay silent for first.
    ///
    /// Commands wait until this is done, so that a start is never partly skipped.
    fn join(&mut self, length: usize, heard_at: Instant) -> usize {
        let Route::Joining(wait) = &mut self.route else {
            return 0;
        };
        if *wait > 0 {
            *wait = wait.saturating_sub(length);
            return length;
        }
        // With a quicker sound card, the beat has already been played further than this.
        let early = self.next_heard_at.map_or(Duration::ZERO, |next| {
            next.saturating_duration_since(heard_at)
        });
        let early = samples_during(early, self.mixer.sample_rate());
        if early >= length as u64 {
            return length;
        }
        self.stop_after_long_gap(heard_at);
        self.catch_up(heard_at);
        self.route = Route::Playing;
        early as usize
    }

    /// Skips everything that should have been heard before this moment.
    fn catch_up(&mut self, until: Instant) {
        let sample_rate = self.mixer.sample_rate();
        let from = self.next_heard_at.unwrap_or(until);
        let samples = samples_during(until.saturating_duration_since(from), sample_rate);
        let block = Block::new(&self.mixer, from);
        let reports = &mut self.reports;
        self.mixer.skip(samples, |event| reports.send(event, block));
        self.next_heard_at = Some(later(from, duration_of(samples, sample_rate)));
    }

    fn stop_after_long_gap(&mut self, heard_at: Instant) {
        let gap = self.next_heard_at.map_or(Duration::ZERO, |expected| {
            heard_at.saturating_duration_since(expected)
        });
        if gap <= Self::LONGEST_GAP {
            return;
        }
        self.next_heard_at = Some(heard_at);
        if self.mixer.is_playing() {
            self.mixer.stop();
            self.reports.send_end(PlayerEvent::StoppedBySleep);
        }
    }

    fn fade_if_leaving(&mut self, sound: &mut [f32]) {
        if matches!(self.route, Route::Playing) && self.link.leaving.load(Ordering::Relaxed) {
            self.route = Route::Leaving(StopFade::new(self.mixer.sample_rate()));
        }
        if let Route::Leaving(fade) = &mut self.route {
            for sample in sound {
                *sample *= fade.next_gain();
            }
        }
    }

    fn follow_commands(&mut self) {
        for _ in 0..Self::COMMANDS_PER_BLOCK {
            let Some(command) = self.commands.pop() else {
                return;
            };
            let finished_bar = self.follow(command);
            if let Some(Err(bar)) = finished_bar.map(|bar| self.finished_bars.push(bar)) {
                // Never expected, because `Controls` makes room first. Freeing it here could hold
                // up the sound, so it is left in memory.
                mem::forget(bar);
            }
        }
    }

    /// Gives back a bar that is no longer needed.
    fn follow(&mut self, command: Command) -> Option<BarPlan> {
        match command {
            Command::Start(practice) => {
                self.reports.forget_late_end();
                self.mixer.start(practice);
            }
            Command::Stop => {
                self.reports.forget_late_end();
                self.mixer.stop();
            }
            Command::ChangePractice(practice) => self.mixer.change_practice(practice),
            Command::ChangeVolume(volume) => self.mixer.change_volume(volume),
            Command::ChangeSound(sound_set) => self.mixer.change_sound(sound_set),
            Command::TrySound(sound_set) => self.mixer.try_sound(sound_set),
            Command::ChangeTempo(tempo) => self.mixer.change_tempo(tempo),
            Command::ChangeAccents(accents) => self.mixer.change_accents(accents),
            Command::ChangeBar(bar) => return self.mixer.change_bar(bar),
            Command::ChangeSection(bar, tempo) => return self.mixer.change_section(bar, tempo),
        }
        None
    }
}

const NANOS_PER_SECOND: u64 = 1_000_000_000;

/// How long this many samples last.
pub fn duration_of(samples: u64, sample_rate: SampleRate) -> Duration {
    // Never more than a few seconds of samples, but a wrong time is better than a panic here.
    Duration::from_nanos(samples.saturating_mul(NANOS_PER_SECOND) / u64::from(sample_rate.hz()))
}

/// How many samples fit in this time.
fn samples_during(time: Duration, sample_rate: SampleRate) -> u64 {
    (time.as_nanos() * u128::from(sample_rate.hz()) / u128::from(NANOS_PER_SECOND)) as u64
}

/// Adding to a time can panic, which the audio thread must not do.
pub fn later(time: Instant, by: Duration) -> Instant {
    time.checked_add(by).unwrap_or(time)
}
