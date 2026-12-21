//! Checks click positions against exact values worked out a different way.
//!
//! Expected values are kept as fractions and compared by multiplying out, so the tests add no
//! rounding of their own. The limit in docs/TESTING.md is 1 sample. The engine rounds to the
//! nearest sample, so these tests hold it to half of one.

mod common;

use common::random::Random;
use common::{
    Fraction, UNITS_PER_BEAT, assert_nearest, count_units, plain_bar, sample_rate, tempo,
};
use sh4downome_core::{
    Accents, BarPlan, Beats, Note, NoteLength, NoteValue, Pattern, Practice, Rhythm,
    SamplePosition, Stroke, TimeSignature, Timeline, Transport, TransportEvent,
};

const SAMPLE_RATES: [u32; 4] = [44_100, 48_000, 96_000, 192_000];
const AWKWARD_TEMPOS: [u16; 6] = [1, 7, 97, 130, 299, 300];
const EIGHT_HOURS_IN_MINUTES: u32 = 8 * 60;

fn timeline(hz: u32, bpm: u16) -> Timeline {
    Timeline::new(sample_rate(hz), tempo(bpm))
}

/// Plays a bar of equal notes over and over, `per_beat` to a beat, and checks each one.
fn check_steady(hz: u32, bpm: u16, (bar, per_beat): (BarPlan, u32), minutes: u32) {
    let end = SamplePosition(u64::from(minutes) * 60 * u64::from(hz));
    let mut transport = Transport::new(sample_rate(hz), bar, tempo(bpm));
    transport.start(Practice::default());
    let mut played = 0;
    while let Some(event) = transport.next_event(end) {
        let TransportEvent::Note(note) = event else {
            panic!("no timer was set");
        };
        assert_nearest(
            note.sample,
            Fraction::new(
                u128::from(played) * 60 * u128::from(hz),
                u128::from(per_beat) * u128::from(bpm),
            ),
            format_args!("note {played} at {bpm} BPM, {hz} Hz"),
        );
        played += 1;
    }
    assert_eq!(played, u32::from(bpm) * minutes * per_beat, "at {bpm} BPM");
}

fn septuplets() -> BarPlan {
    let septuplet = Note {
        length: NoteLength::tuplet(NoteValue::Sixteenth, 7).unwrap(),
        stroke: Stroke::Normal,
    };
    let rhythm = Rhythm::Subdivision(Pattern::new(vec![septuplet; 7]).unwrap());
    BarPlan::new(TimeSignature::new(5, 4).unwrap(), &rhythm, Accents::NONE).unwrap()
}

#[test]
fn every_tempo_is_exact_at_every_sample_rate() {
    for sample_rate in SAMPLE_RATES {
        for bpm in 1..=300 {
            check_steady(sample_rate, bpm, (plain_bar(4, 4), 1), 3);
        }
    }
}

#[test]
fn eight_hours_do_not_drift() {
    for sample_rate in SAMPLE_RATES {
        for bpm in AWKWARD_TEMPOS {
            check_steady(
                sample_rate,
                bpm,
                (plain_bar(4, 4), 1),
                EIGHT_HOURS_IN_MINUTES,
            );
        }
    }
    check_steady(44_100, 130, (septuplets(), 7), EIGHT_HOURS_IN_MINUTES);
}

#[test]
fn a_tempo_change_on_any_click_gives_exactly_the_new_gap() {
    const NOTES_PER_BEAT: u32 = 3;
    const NOTES: u32 = 60;
    let gap = Beats::ONE.divided_by(NOTES_PER_BEAT).unwrap();
    for sample_rate in SAMPLE_RATES {
        for old in AWKWARD_TEMPOS {
            for new in AWKWARD_TEMPOS {
                for changed_at in 0..NOTES {
                    let mut timeline = timeline(sample_rate, old);
                    timeline.change_tempo(gap * changed_at, tempo(new));
                    for after in 0..3 {
                        let (old, new) = (u128::from(old), u128::from(new));
                        let scaled = u128::from(changed_at) * new + u128::from(after) * old;
                        assert_nearest(
                            timeline.sample_at(gap * (changed_at + after)),
                            Fraction::new(
                                scaled * 60 * u128::from(sample_rate),
                                old * new * u128::from(NOTES_PER_BEAT),
                            ),
                            format_args!("after a tempo change"),
                        );
                    }
                }
            }
        }
    }
}

/// Time is the sum of (beats played at a tempo) / tempo. Over this common denominator every term
/// is a whole number, so the expected position stays exact through any number of changes.
#[test]
fn random_bars_with_random_tempo_changes_stay_exact_and_in_order() {
    const TEMPOS: [u16; 7] = [1, 7, 97, 120, 130, 299, 300];
    const COMMON: u128 = 7 * 97 * 13 * 23 * 600;
    assert!(
        TEMPOS
            .iter()
            .all(|&bpm| COMMON.is_multiple_of(u128::from(bpm)))
    );

    for seed in 0..40 {
        let mut random = Random(seed);
        let sample_rate = random.pick(&SAMPLE_RATES);
        let mut bpm = random.pick(&TEMPOS);
        let mut timeline = timeline(sample_rate, bpm);
        let mut bar_start = Beats::ZERO;
        let mut last_position = Beats::ZERO;
        let mut last_sample = None;
        let mut elapsed = 0_u128;

        for _ in 0..200 {
            let bar = random.bar();
            for note in bar.notes() {
                let position = bar_start + note.position;
                let units = count_units(position - last_position);
                elapsed += units * (COMMON / u128::from(bpm));
                last_position = position;

                let sample = timeline.sample_at(position);
                assert_nearest(
                    sample,
                    Fraction::new(
                        elapsed * 60 * u128::from(sample_rate),
                        COMMON * u128::from(UNITS_PER_BEAT),
                    ),
                    format_args!("seed {seed}"),
                );
                assert!(last_sample < Some(sample), "clicks out of order or doubled");
                last_sample = Some(sample);

                if random.below(4) == 0 {
                    bpm = random.pick(&TEMPOS);
                    timeline.change_tempo(position, tempo(bpm));
                    assert_eq!(timeline.sample_at(position), sample, "the click moved");
                }
            }
            bar_start = bar_start + bar.length();
        }
    }
}
