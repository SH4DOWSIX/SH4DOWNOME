//! Moving playback from one sound card to another, on a simulated clock.

mod common;

use std::num::NonZeroU32;
use std::time::{Duration, Instant};

use common::{delay, find_attacks, mixer, peak, quarters, sounds, tempo};
use sh4downome_audio::{Command, Controls, HeardEvent, PlayerEvent, Renderer, SoundSet};
use sh4downome_core::{Place, Practice, SampleRate, TransportEvent};

const BEAT: Duration = Duration::from_millis(500);

/// Playback on a sound card whose clock is exact.
struct Playback {
    controls: Controls,
    renderer: Renderer,
    hz: u32,
    /// When the next sample can be heard.
    now: Instant,
}

impl Playback {
    fn new(practice: Practice) -> Self {
        let hz = 48_000;
        let (mut controls, renderer) =
            Controls::connect(mixer(hz, SoundSet::Digital, 80, quarters(&[0]), 120));
        controls.send(Command::Start(practice));
        Self {
            controls,
            renderer,
            hz,
            now: Instant::now(),
        }
    }

    /// Moves to another sound card, which is first heard this much later.
    fn change_card(&mut self, hz: u32, gap: Duration) {
        self.renderer.move_to(SampleRate::new(hz).unwrap()).unwrap();
        self.hz = hz;
        self.now += gap;
    }

    /// Plays this long, and gives the moment of each click that is heard.
    fn play(&mut self, length: Duration) -> Vec<Instant> {
        let begins = self.now;
        let samples = (length.as_secs_f64() * f64::from(self.hz)) as usize;
        let mut sound = vec![0.0; samples];
        let mut done = 0;
        for block in sound.chunks_mut(441) {
            self.renderer.fill(block, 1, begins + self.time(done));
            done += block.len();
        }
        self.now = begins + self.time(done);
        find_attacks(&sound, self.hz)
            .into_iter()
            .map(|attack| begins + self.time(attack - delay(self.hz)))
            .collect()
    }

    fn time(&self, samples: usize) -> Duration {
        Duration::from_secs_f64(samples as f64 / f64::from(self.hz))
    }

    fn events(&mut self) -> Vec<PlayerEvent> {
        std::iter::from_fn(|| self.controls.next_event()).collect()
    }

    fn heard(&mut self) -> Vec<HeardEvent> {
        self.events()
            .into_iter()
            .map(|event| match event {
                PlayerEvent::Heard(heard) => heard,
                other => panic!("unexpected {other:?}"),
            })
            .collect()
    }
}

/// Two samples at the lowest rate used here: one for each card's rounding.
fn assert_same_moment(actual: Instant, expected: Instant) {
    let error = actual.max(expected) - actual.min(expected);
    assert!(error < Duration::from_micros(46), "{error:?} off");
}

fn assert_on_the_beat(clicks: &[Instant], begins: Instant, beats: impl Iterator<Item = u32>) {
    let beats: Vec<u32> = beats.collect();
    assert_eq!(clicks.len(), beats.len());
    for (&click, beat) in clicks.iter().zip(beats) {
        assert_same_moment(click, begins + BEAT * beat);
    }
}

#[test]
fn the_beat_carries_on_in_time_on_every_other_card() {
    for hz in [44_100, 48_000, 96_000, 192_000] {
        let mut playback = Playback::new(Practice::default());
        let begins = playback.now;
        let before = playback.play(Duration::from_millis(1_200));
        assert_on_the_beat(&before, begins, 0..3);

        // Beats 3 and 4 fall in the gap, and in the time the new card needs to settle.
        playback.change_card(hz, Duration::from_millis(700));
        let after = playback.play(Duration::from_secs(5));
        assert_on_the_beat(&after, begins, 5..14);

        // The interface hears about every beat, also the silent ones.
        for (beat, event) in playback.heard().into_iter().enumerate() {
            let heard_at = event.heard_at - Duration::from_secs(1) * delay(48_000) as u32 / 48_000;
            assert_same_moment(heard_at, begins + BEAT * beat as u32);
        }
    }
}

#[test]
fn a_card_with_less_delay_waits_for_the_beat() {
    for early in [20, 60, 400] {
        let mut playback = Playback::new(Practice::default());
        let begins = playback.now;
        playback.play(Duration::from_secs(2));
        playback.renderer.move_to(SampleRate::COMMON).unwrap();
        let back = Duration::from_millis(150 + early);
        playback.now -= back;
        let after = playback.play(Duration::from_secs(3) + back);
        assert_on_the_beat(&after, begins, 4..10);
    }
}

#[test]
fn many_changes_do_not_add_up() {
    let mut playback = Playback::new(Practice::default());
    let begins = playback.now;
    playback.play(Duration::from_millis(333));
    for change in 0..16 {
        let hz = [44_100, 192_000, 48_000, 96_000][change % 4];
        playback.change_card(hz, Duration::from_millis(130));
        playback.play(Duration::from_millis(333));
    }
    playback.change_card(48_000, Duration::from_millis(130));
    let clicks = playback.play(Duration::from_secs(4));
    assert!(clicks.len() >= 7);
    for click in clicks {
        let beat = ((click - begins).as_secs_f64() / BEAT.as_secs_f64()).round() as u32;
        let error = (click - begins).as_secs_f64() - (BEAT * beat).as_secs_f64();
        // Each change can round to a neighbouring sample, but in no particular direction.
        assert!(error.abs() < 0.000_2, "{error} seconds off");
    }
}

#[test]
fn without_a_card_the_beat_goes_on_silently() {
    let mut playback = Playback::new(Practice::default());
    let begins = playback.now;
    playback.play(Duration::from_millis(1_200));
    for _ in 0..200 {
        playback.now += Duration::from_millis(20);
        playback.renderer.play_silently(playback.now);
    }
    assert_eq!(playback.heard().len(), 11);

    // Commands work as usual.
    playback.controls.send(Command::ChangeTempo(tempo(60)));
    playback.now += Duration::from_millis(20);
    playback.renderer.play_silently(playback.now);
    playback.change_card(44_100, Duration::from_millis(100));
    let clicks = playback.play(Duration::from_secs(3));
    // Beat 11 at 5.5 s still comes at the old tempo, and the slower ones follow it.
    let expected = [5_500, 6_500, 7_500].map(|ms| begins + Duration::from_millis(ms));
    assert_eq!(clicks.len(), expected.len());
    for (click, expected) in clicks.into_iter().zip(expected) {
        assert_same_moment(click, expected);
    }
}

#[test]
fn starting_while_a_card_settles_loses_nothing() {
    let mut playback = Playback::new(Practice::default());
    playback.play(Duration::from_secs(1));
    playback.controls.send(Command::Stop);
    playback.play(Duration::from_millis(50));
    playback.heard();

    playback.change_card(48_000, Duration::from_millis(400));
    playback.play(Duration::from_millis(20));
    playback.controls.send(Command::Start(Practice::default()));
    let clicks = playback.play(Duration::from_secs(1));
    let heard = playback.heard();
    let first = heard[0];
    assert!(matches!(
        first.event,
        TransportEvent::Note(note) if matches!(note.place, Place::Bar { bar: 0, note: 0, .. })
    ));
    assert_eq!(clicks.len(), heard.len());
    let limiter = Duration::from_secs(1) * delay(48_000) as u32 / 48_000;
    assert_same_moment(clicks[0] + limiter, first.heard_at);
}

#[test]
fn the_timer_ends_on_time_on_another_card() {
    let mut playback = Playback::new(Practice {
        timer_seconds: NonZeroU32::new(4),
        ..Practice::default()
    });
    let begins = playback.now;
    playback.play(Duration::from_secs(1));
    playback.change_card(192_000, Duration::from_millis(300));
    playback.play(Duration::from_secs(4));
    let heard = playback.heard();
    let end = heard.last().unwrap();
    assert!(matches!(end.event, TransportEvent::TimerEnded(_)));
    let limiter = Duration::from_secs(1) * delay(192_000) as u32 / 192_000;
    assert_same_moment(end.heard_at - limiter, begins + Duration::from_secs(4));
}

#[test]
fn playback_stops_if_the_computer_was_asleep() {
    let hour = Duration::from_secs(3_600);
    // The sound card may carry on by itself, or have to be opened again.
    for reopened in [false, true] {
        let mut playback = Playback::new(Practice::default());
        playback.play(Duration::from_millis(1_100));
        assert_eq!(playback.events().len(), 3);
        if reopened {
            playback.change_card(44_100, hour);
        } else {
            playback.now += hour;
        }
        // At most the click that was playing fades out.
        assert!(playback.play(Duration::from_secs(3)).len() <= 1);
        assert_eq!(playback.events(), [PlayerEvent::StoppedBySleep]);

        playback.controls.send(Command::Start(Practice::default()));
        assert_eq!(playback.play(Duration::from_millis(900)).len(), 2);
    }
}

#[test]
fn a_sleeping_computer_is_no_news_if_nothing_was_playing() {
    let mut playback = Playback::new(Practice::default());
    playback.controls.send(Command::Stop);
    playback.play(Duration::from_secs(1));
    playback.now += Duration::from_secs(3_600);
    playback.play(Duration::from_secs(1));
    assert_eq!(playback.events(), []);
}

#[test]
fn nothing_of_the_old_card_is_heard_on_the_new_one() {
    let mut playback = Playback::new(Practice::default());
    // Stops in the middle of a click.
    playback.play(Duration::from_millis(505));
    playback.change_card(48_000, Duration::from_millis(50));
    let mut sound = vec![1.0; 12_000];
    for (index, block) in sound.chunks_mut(480).enumerate() {
        let heard_at = playback.now + Duration::from_millis(10) * index as u32;
        playback.renderer.fill(block, 1, heard_at);
    }
    assert_eq!(peak(&sound), 0.0);
    assert!(peak(sounds(48_000).normal(SoundSet::Digital)) > 0.1);
}
