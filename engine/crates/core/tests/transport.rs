//! Checks starting, stopping and the practice tools.
//!
//! Expected times are added up as exact fractions of a sample, separately from the engine.

mod common;

use std::num::{NonZeroU16, NonZeroU32};

use common::{Fraction, assert_nearest, custom_bar, eighths, plain_bar, play, sample_rate, tempo};
use sh4downome_core::{
    BarPlan, Place, PlayedNote, Practice, SamplePosition, SpeedTrainer, Stroke, Transport,
    TransportEvent,
};

const RATE: u32 = 44_100;
const LONG_ENOUGH: SamplePosition = SamplePosition(RATE as u64 * 120);

const COUNT_IN: Practice = Practice {
    count_in: true,
    speed_trainer: None,
    timer_seconds: None,
};

fn trainer(bars: u16, step: u16, highest: u16) -> Practice {
    Practice {
        speed_trainer: Some(SpeedTrainer {
            bars_per_step: NonZeroU16::new(bars).unwrap(),
            step_bpm: NonZeroU16::new(step).unwrap(),
            highest: tempo(highest),
        }),
        ..Practice::default()
    }
}

fn timer(seconds: u32) -> Practice {
    Practice {
        timer_seconds: NonZeroU32::new(seconds),
        ..Practice::default()
    }
}

fn transport(bar: BarPlan, bpm: u16) -> Transport {
    Transport::new(sample_rate(RATE), bar, tempo(bpm))
}

fn notes(events: &[TransportEvent]) -> Vec<PlayedNote> {
    events
        .iter()
        .filter_map(|event| match event {
            TransportEvent::Note(note) => Some(*note),
            TransportEvent::TimerSet(_) | TransportEvent::TimerEnded(_) => None,
        })
        .collect()
}

/// Starts playback and gives every note before `until`.
fn started(bar: BarPlan, bpm: u16, practice: Practice, until: SamplePosition) -> Vec<PlayedNote> {
    let mut transport = transport(bar, bpm);
    transport.start(practice);
    notes(&play(&mut transport, until, 512))
}

/// Checks that each note starts where the ones before it end. Each stretch is a number of equal
/// notes, how many of them fill a beat, and their tempo.
fn assert_stretches(notes: &[PlayedNote], stretches: &[(usize, u32, u16)]) {
    let mut expected = Fraction::ZERO;
    let mut notes = notes.iter();
    for &(count, per_beat, bpm) in stretches {
        for _ in 0..count {
            let note = notes.next().expect("too few notes");
            assert_nearest(note.sample, expected, format_args!("{note:?}"));
            assert_eq!(note.tempo.bpm(), bpm, "{note:?}");
            expected = expected.plus(
                60 * u128::from(RATE),
                u128::from(per_beat) * u128::from(bpm),
            );
        }
    }
}

#[test]
fn nothing_plays_until_started_or_after_stopping() {
    let mut transport = transport(plain_bar(4, 4), 120);
    assert!(!transport.is_playing());
    assert_eq!(transport.next_event(LONG_ENOUGH), None);

    transport.start(Practice::default());
    assert!(transport.is_playing());
    assert!(transport.next_event(LONG_ENOUGH).is_some());

    transport.stop();
    assert!(!transport.is_playing());
    assert_eq!(transport.next_event(LONG_ENOUGH), None);
}

#[test]
fn a_note_belongs_to_the_block_its_first_sample_is_in() {
    let mut transport = transport(plain_bar(4, 4), 60);
    transport.start(Practice::default());
    assert_eq!(transport.next_event(SamplePosition(0)), None);
    assert!(transport.next_event(SamplePosition(1)).is_some());
    assert_eq!(transport.next_event(SamplePosition(44_100)), None);
    assert!(transport.next_event(SamplePosition(44_101)).is_some());
}

#[test]
fn starting_again_begins_from_the_first_beat() {
    let mut transport = transport(plain_bar(4, 4), 130);
    transport.start(COUNT_IN);
    let first = play(&mut transport, LONG_ENOUGH, 512);
    transport.start(COUNT_IN);
    assert_eq!(play(&mut transport, LONG_ENOUGH, 512), first);
}

#[test]
fn bars_follow_each_other_exactly() {
    let notes = started(plain_bar(3, 4), 130, Practice::default(), LONG_ENOUGH);
    assert_stretches(&notes, &[(notes.len(), 1, 130)]);
    for (index, note) in notes.iter().enumerate() {
        let place = Place::Bar {
            bar: index as u64 / 3,
            rhythm_bar: index as u64 / 3,
            note: index % 3,
        };
        assert_eq!(note.place, place);
    }
}

#[test]
fn a_count_in_is_one_bar_of_beats_with_the_first_accented() {
    // 6/8 has two beats, and a custom pattern does not change the count-in.
    let bars = [
        (plain_bar(4, 4), 4),
        (plain_bar(6, 8), 2),
        (plain_bar(1, 4), 1),
        (custom_bar(5, 4, eighths(3)), 5),
    ];
    for (bar, beats) in bars {
        let notes = started(bar, 97, COUNT_IN, LONG_ENOUGH);
        let (count_in, rest) = notes.split_at(beats);
        for (beat, note) in (0_u8..).zip(count_in) {
            assert_eq!(note.place, Place::CountIn { beat });
            assert_eq!(note.stroke == Stroke::Accent, beat == 0);
        }
        assert_eq!(
            rest[0].place,
            Place::Bar {
                bar: 0,
                rhythm_bar: 0,
                note: 0
            }
        );
        assert_stretches(&notes, &[(beats + 1, 1, 97)]);
    }
}

#[test]
fn the_speed_trainer_steps_on_the_first_beat_after_the_set_bars() {
    let notes = started(plain_bar(4, 4), 120, trainer(4, 7, 140), LONG_ENOUGH);
    let at_highest = notes.len() - 48;
    assert_stretches(
        &notes,
        &[
            (16, 1, 120),
            (16, 1, 127),
            (16, 1, 134),
            (at_highest, 1, 140),
        ],
    );
    // A step counts the bars again, but the rhythm goes on.
    assert_eq!(
        notes[15].place,
        Place::Bar {
            bar: 3,
            rhythm_bar: 3,
            note: 3
        }
    );
    assert_eq!(
        notes[16].place,
        Place::Bar {
            bar: 0,
            rhythm_bar: 4,
            note: 0
        }
    );
}

#[test]
fn the_speed_trainer_counts_in_before_each_step_but_not_at_the_highest_tempo() {
    let practice = Practice {
        count_in: true,
        ..trainer(2, 10, 110)
    };
    let notes = started(plain_bar(3, 4), 90, practice, LONG_ENOUGH);
    let at_highest = notes.len() - 18;
    assert_stretches(&notes, &[(9, 1, 90), (9, 1, 100), (at_highest, 1, 110)]);
    for (index, note) in notes.iter().enumerate() {
        let is_count_in = matches!(note.place, Place::CountIn { .. });
        assert_eq!(is_count_in, index < 27 && index % 9 < 3, "note {index}");
    }
}

/// Four bars of 4/4 are 16 beats, so a pattern that fits the bar steps up after 32 eighths.
#[test]
fn the_speed_trainer_counts_real_bars_for_custom_patterns_that_fit_the_bar() {
    // The pattern's length in eighth notes, and how many plays reach 32 of them.
    for (length, plays) in [(1, 32), (2, 16), (8, 4), (16, 2), (40, 1)] {
        assert_custom_pattern_counts(4, length, plays, 8);
    }
}

/// A pattern that does not fit the bar counts each play as a bar, so every step starts with the
/// pattern, as "Bar 1".
#[test]
fn the_speed_trainer_counts_plays_of_custom_patterns_that_do_not_fit_the_bar() {
    for (beats_per_bar, length) in [(4, 3), (4, 6), (4, 20), (32, 10)] {
        assert_custom_pattern_counts(beats_per_bar, length, 4, length);
    }
}

/// Plays a pattern of `length` eighths with a speed trainer of every 4 bars. Each step should take
/// `plays` of the pattern, with a counted bar of `bar` eighths.
fn assert_custom_pattern_counts(beats_per_bar: u8, length: usize, plays: usize, bar: usize) {
    let step = length * plays;
    let pattern = || custom_bar(beats_per_bar, 4, eighths(length));
    let notes = started(pattern(), 300, trainer(4, 20, 280), LONG_ENOUGH);
    assert!(notes.iter().all(|note| note.tempo.bpm() == 300));

    let notes = started(pattern(), 200, trainer(4, 20, 240), LONG_ENOUGH);
    let at_highest = notes.len() - 2 * step;
    assert_stretches(
        &notes,
        &[(step, 2, 200), (step, 2, 220), (at_highest, 2, 240)],
    );

    for (index, note) in notes[..2 * step].iter().enumerate() {
        let since_step = index % step;
        let place = Place::Bar {
            bar: (since_step / bar) as u64,
            rhythm_bar: (index / bar) as u64,
            note: since_step % length,
        };
        assert_eq!(
            note.place, place,
            "note {index}, pattern of {length} in {beats_per_bar}/4"
        );
    }
}

#[test]
fn the_speed_trainer_starts_again_from_the_sections_tempo() {
    let mut transport = transport(plain_bar(1, 4), 120);
    transport.start(trainer(1, 10, 300));
    let last = *notes(&play(&mut transport, LONG_ENOUGH, 512))
        .last()
        .unwrap();
    assert_eq!(last.tempo.bpm(), 300);

    transport.start(Practice::default());
    let first = notes(&play(&mut transport, SamplePosition(1), 512));
    assert_eq!(first[0].tempo.bpm(), 120);
}

#[test]
fn the_timer_stops_on_the_exact_sample() {
    for seconds in [1, 7, 60] {
        for block in [1, 441, 512, 8_192] {
            let mut transport = transport(plain_bar(4, 4), 120);
            transport.start(timer(seconds));
            let events = play(&mut transport, LONG_ENOUGH, block);
            let end = SamplePosition(u64::from(seconds) * u64::from(RATE));
            assert_eq!(events.last(), Some(&TransportEvent::TimerEnded(end)));
            // The click that would start on the last sample is not played.
            assert_eq!(notes(&events).len(), seconds as usize * 2);
            assert!(!transport.is_playing());
        }
    }
}

#[test]
fn the_timer_includes_the_count_in() {
    let practice = Practice {
        count_in: true,
        ..timer(3)
    };
    let mut transport = transport(plain_bar(4, 4), 120);
    transport.start(practice);
    let events = play(&mut transport, LONG_ENOUGH, 512);
    assert_eq!(notes(&events).len(), 6);
    let end = SamplePosition(3 * u64::from(RATE));
    assert_eq!(events.last(), Some(&TransportEvent::TimerEnded(end)));
}

#[test]
fn all_practice_tools_work_together_whatever_the_block_size() {
    let practice = Practice {
        count_in: true,
        ..trainer(1, 9, 299)
    };
    let practice = Practice {
        timer_seconds: NonZeroU32::new(30),
        ..practice
    };
    let events_with = |block| {
        let mut transport = transport(custom_bar(4, 4, eighths(5)), 97);
        transport.start(practice);
        play(&mut transport, LONG_ENOUGH, block)
    };
    let expected = events_with(1);
    let end = SamplePosition(30 * u64::from(RATE));
    assert_eq!(expected.last(), Some(&TransportEvent::TimerEnded(end)));
    // The pattern does not fit the bar, so each play is a bar, and each step is 4 beats and 5 eighths.
    assert_stretches(
        &notes(&expected),
        &[(4, 1, 97), (5, 2, 97), (4, 1, 106), (5, 2, 106)],
    );
    for block in [2, 64, 441, 8_192, LONG_ENOUGH.0] {
        assert_eq!(events_with(block), expected, "blocks of {block}");
    }
}

/// Plays up to `now`, changes the practice tools there, and plays on.
fn changed_at(
    transport: &mut Transport,
    now: SamplePosition,
    practice: Practice,
) -> (Vec<TransportEvent>, Vec<TransportEvent>) {
    let before = play(transport, now, 512);
    transport.change_practice(practice, now);
    let after = play_from(transport, now, LONG_ENOUGH);
    (before, after)
}

/// As [`play`], from a sample other than 0.
fn play_from(
    transport: &mut Transport,
    from: SamplePosition,
    until: SamplePosition,
) -> Vec<TransportEvent> {
    let mut events = Vec::new();
    let mut block_end = from.0;
    while block_end < until.0 {
        block_end = (block_end + 512).min(until.0);
        while let Some(event) = transport.next_event(SamplePosition(block_end)) {
            events.push(event);
        }
    }
    events
}

#[test]
fn a_new_timer_counts_from_the_moment_it_is_set() {
    for (from, to) in [(None, 2), (Some(60), 2), (Some(1), 3)] {
        let mut transport = transport(plain_bar(4, 4), 120);
        transport.start(Practice {
            timer_seconds: from.and_then(NonZeroU32::new),
            ..Practice::default()
        });
        let now = SamplePosition(u64::from(RATE) / 3);
        let (_, after) = changed_at(&mut transport, now, timer(to));
        let end = SamplePosition(now.0 + u64::from(to) * u64::from(RATE));
        assert_eq!(
            after.first(),
            Some(&TransportEvent::TimerSet(now)),
            "{from:?}"
        );
        assert_eq!(
            after.last(),
            Some(&TransportEvent::TimerEnded(end)),
            "{from:?}"
        );
        assert!(!transport.is_playing());
    }
}

#[test]
fn a_timer_switched_off_while_playing_never_stops_playback() {
    let mut transport = transport(plain_bar(4, 4), 120);
    transport.start(timer(1));
    let (_, after) = changed_at(&mut transport, SamplePosition(100), Practice::default());
    assert_eq!(notes(&after).len(), 239);
    assert!(transport.is_playing());
}

#[test]
fn an_unchanged_timer_goes_on_counting_from_the_start() {
    let mut transport = transport(plain_bar(4, 4), 120);
    transport.start(timer(2));
    let practice = Practice {
        count_in: true,
        ..timer(2)
    };
    let (_, after) = changed_at(&mut transport, SamplePosition(100), practice);
    let end = SamplePosition(2 * u64::from(RATE));
    assert_eq!(after.last(), Some(&TransportEvent::TimerEnded(end)));
    assert!(!after.contains(&TransportEvent::TimerSet(SamplePosition(100))));
}

#[test]
fn practice_tools_changed_while_stopped_wait_for_the_start() {
    let mut transport = transport(plain_bar(4, 4), 120);
    transport.change_practice(timer(1), SamplePosition(0));
    transport.start(Practice::default());
    assert!(notes(&play(&mut transport, LONG_ENOUGH, 512)).len() > 2);
    assert!(transport.is_playing());
}

#[test]
fn a_speed_trainer_switched_on_counts_from_the_next_bar() {
    let mut transport = transport(plain_bar(4, 4), 120);
    transport.start(Practice::default());
    // In the middle of the second bar.
    let now = SamplePosition(u64::from(RATE) * 5 / 2 + 1);
    let (before, after) = changed_at(&mut transport, now, trainer(1, 10, 300));
    let mut all = notes(&before);
    all.extend(notes(&after));
    assert_stretches(&all, &[(12, 1, 120), (4, 1, 130), (4, 1, 140)]);
    assert_eq!(
        all[8].place,
        Place::Bar {
            bar: 0,
            rhythm_bar: 2,
            note: 0
        }
    );
}

#[test]
fn a_speed_trainer_switched_off_keeps_the_tempo_until_playback_stops() {
    let mut transport = transport(plain_bar(2, 4), 100);
    transport.start(trainer(1, 10, 300));
    // In the middle of the third bar, at 120. It stops before stepping up again.
    let now = SamplePosition(u64::from(RATE) * 3);
    let (before, after) = changed_at(&mut transport, now, Practice::default());
    let mut all = notes(&before);
    all.extend(notes(&after).into_iter().take(10));
    assert_stretches(&all, &[(2, 1, 100), (2, 1, 110), (12, 1, 120)]);

    transport.start(Practice::default());
    assert_eq!(
        notes(&play(&mut transport, SamplePosition(1), 512))[0]
            .tempo
            .bpm(),
        100
    );
}

#[test]
fn a_tempo_changed_after_switching_the_speed_trainer_off_belongs_to_the_section() {
    let mut transport = transport(plain_bar(2, 4), 100);
    transport.start(trainer(1, 10, 300));
    let _ = play(&mut transport, SamplePosition(100), 512);
    transport.change_practice(Practice::default(), SamplePosition(100));
    transport.change_tempo(tempo(150));
    transport.start(Practice::default());
    assert_eq!(
        notes(&play(&mut transport, SamplePosition(1), 512))[0]
            .tempo
            .bpm(),
        150
    );
}

#[test]
fn a_count_in_switched_on_plays_before_the_next_step() {
    let mut transport = transport(plain_bar(2, 4), 100);
    transport.start(trainer(2, 10, 300));
    let practice = Practice {
        count_in: true,
        ..trainer(2, 10, 300)
    };
    let (before, after) = changed_at(&mut transport, SamplePosition(100), practice);
    let mut all = notes(&before);
    all.extend(notes(&after).into_iter().take(9));
    let count_in: Vec<usize> = all
        .iter()
        .enumerate()
        .filter(|(_, note)| matches!(note.place, Place::CountIn { .. }))
        .map(|(index, _)| index)
        .collect();
    assert_eq!(count_in, [4, 5]);
    assert_stretches(&all, &[(4, 1, 100), (6, 1, 110)]);
}
