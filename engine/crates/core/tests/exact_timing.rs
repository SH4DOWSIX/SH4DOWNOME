//! Checks click positions against exact values worked out a different way.
//!
//! Expected values are kept as fractions and compared by multiplying out, so the tests add no
//! rounding of their own. The limit in docs/TESTING.md is 1 sample. The engine rounds to the
//! nearest sample, so these tests hold it to half of one.

use sh4downome_core::{
    Accents, BarPlan, Beats, Note, NoteLength, NoteValue, Pattern, Polyrhythm, PolyrhythmSpan,
    Rhythm, SamplePosition, SampleRate, Stroke, Tempo, TimeSignature, Timeline,
};

const SAMPLE_RATES: [u32; 4] = [44_100, 48_000, 96_000, 192_000];
const AWKWARD_TEMPOS: [u16; 6] = [1, 7, 97, 130, 299, 300];
const EIGHT_HOURS_IN_MINUTES: u32 = 8 * 60;

/// Fails unless the sample is the nearest one to `top / bottom`.
fn assert_nearest(sample: SamplePosition, top: u128, bottom: u128, context: std::fmt::Arguments) {
    let error = (u128::from(sample.0) * bottom).abs_diff(top);
    assert!(
        error * 2 <= bottom,
        "{context}: sample {} should be {}",
        sample.0,
        top as f64 / bottom as f64
    );
}

fn timeline(sample_rate: u32, bpm: u16) -> Timeline {
    Timeline::new(
        SampleRate::new(sample_rate).unwrap(),
        Tempo::new(bpm).unwrap(),
    )
}

/// Checks a run of equal notes, `per_beat` to a beat.
fn check_steady(sample_rate: u32, bpm: u16, per_beat: u32, minutes: u32) {
    let timeline = timeline(sample_rate, bpm);
    let gap = Beats::ONE.divided_by(per_beat).unwrap();
    let notes = u32::from(bpm) * minutes * per_beat;
    for note in 0..=notes {
        assert_nearest(
            timeline.sample_at(gap * note),
            u128::from(note) * 60 * u128::from(sample_rate),
            u128::from(per_beat) * u128::from(bpm),
            format_args!("note {note} at {bpm} BPM, {sample_rate} Hz"),
        );
    }
}

#[test]
fn every_tempo_is_exact_at_every_sample_rate() {
    for sample_rate in SAMPLE_RATES {
        for bpm in 1..=300 {
            check_steady(sample_rate, bpm, 1, 3);
        }
    }
}

#[test]
fn eight_hours_do_not_drift() {
    for sample_rate in SAMPLE_RATES {
        for bpm in AWKWARD_TEMPOS {
            check_steady(sample_rate, bpm, 1, EIGHT_HOURS_IN_MINUTES);
        }
    }
    check_steady(44_100, 130, 7, EIGHT_HOURS_IN_MINUTES);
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
                    timeline.change_tempo(gap * changed_at, Tempo::new(new).unwrap());
                    for after in 0..3 {
                        let (old, new) = (u128::from(old), u128::from(new));
                        let scaled = u128::from(changed_at) * new + u128::from(after) * old;
                        assert_nearest(
                            timeline.sample_at(gap * (changed_at + after)),
                            scaled * 60 * u128::from(sample_rate),
                            old * new * u128::from(NOTES_PER_BEAT),
                            format_args!("after a tempo change"),
                        );
                    }
                }
            }
        }
    }
}

/// Repeatable random numbers (SplitMix64), so a failure can be run again.
struct Random(u64);

impl Random {
    fn below(&mut self, limit: usize) -> usize {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut bits = self.0;
        bits = (bits ^ (bits >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        bits = (bits ^ (bits >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        bits ^= bits >> 31;
        (bits % limit as u64) as usize
    }

    fn pick<T: Copy>(&mut self, options: &[T]) -> T {
        options[self.below(options.len())]
    }

    fn note(&mut self) -> Note {
        let value = self.pick(&NoteValue::ALL);
        let length = match self.below(3) {
            0 => NoteLength::plain(value),
            1 => NoteLength::dotted(value).unwrap_or(NoteLength::plain(value)),
            _ => {
                let number = 2 + self.below(8) as u8;
                NoteLength::tuplet(value, number).unwrap_or(NoteLength::plain(value))
            }
        };
        let stroke = self.pick(&[Stroke::Normal, Stroke::Accent, Stroke::Rest]);
        Note { length, stroke }
    }

    fn bar(&mut self) -> BarPlan {
        let bottom = self.pick(&[2, 4, 8, 16]);
        let signature = TimeSignature::new(1 + self.below(32) as u8, bottom).unwrap();
        let rhythm = if self.below(2) == 0 {
            let notes = (0..=self.below(12)).map(|_| self.note()).collect();
            Rhythm::Custom(Pattern::new(notes).unwrap())
        } else {
            let main = 1 + self.below(16) as u8;
            let secondary = 1 + self.below(16) as u8;
            let span = self.pick(&[PolyrhythmSpan::Beat, PolyrhythmSpan::Bar]);
            Rhythm::Polyrhythm(Polyrhythm::new(main, secondary, span).unwrap())
        };
        BarPlan::new(signature, &rhythm, Accents::NONE).unwrap()
    }
}

const UNITS_PER_BEAT: u32 = 720_720;

/// This length as a whole number of 1/720,720ths of a beat.
fn count_units(length: Beats) -> u128 {
    let unit = Beats::ONE.divided_by(UNITS_PER_BEAT).unwrap();
    let (mut left, mut count) = (length, 0);
    for power in (0..32).rev() {
        let step = unit * (1 << power);
        while left >= step {
            left = left - step;
            count += 1 << power;
        }
    }
    assert_eq!(left, Beats::ZERO);
    count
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
                    elapsed * 60 * u128::from(sample_rate),
                    COMMON * u128::from(UNITS_PER_BEAT),
                    format_args!("seed {seed}"),
                );
                assert!(last_sample < Some(sample), "clicks out of order or doubled");
                last_sample = Some(sample);

                if random.below(4) == 0 {
                    bpm = random.pick(&TEMPOS);
                    timeline.change_tempo(position, Tempo::new(bpm).unwrap());
                    assert_eq!(timeline.sample_at(position), sample, "the click moved");
                }
            }
            bar_start = bar_start + bar.length();
        }
    }
}
