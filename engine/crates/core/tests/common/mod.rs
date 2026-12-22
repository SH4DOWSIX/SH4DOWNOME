//! Shared by the timing tests. Each test file uses only some of it.
#![allow(dead_code)]

pub mod random;

use std::fmt::Arguments;

use sh4downome_core::{
    Accents, BarPlan, Beats, Note, NoteLength, NoteValue, Pattern, Rhythm, SamplePosition,
    SampleRate, Stroke, Tempo, TimeSignature, Transport, TransportEvent, built_in_subdivisions,
};

/// An exact position in samples. Kept as a fraction, so adding to it never rounds.
#[derive(Clone, Copy, Debug)]
pub struct Fraction {
    top: u128,
    bottom: u128,
}

impl Fraction {
    pub const ZERO: Self = Self { top: 0, bottom: 1 };

    pub fn new(top: u128, bottom: u128) -> Self {
        Self { top, bottom }
    }

    pub fn plus(self, top: u128, bottom: u128) -> Self {
        let sum = self.top * bottom + top * self.bottom;
        let total = self.bottom * bottom;
        let shared = greatest_common_divisor(sum, total);
        Self::new(sum / shared, total / shared)
    }

    pub fn times(self, top: u128, bottom: u128) -> Self {
        Self::new(self.top * top, self.bottom * bottom)
    }
}

fn greatest_common_divisor(a: u128, b: u128) -> u128 {
    if b == 0 {
        a
    } else {
        greatest_common_divisor(b, a % b)
    }
}

/// Fails unless the sample is the nearest one to the exact position.
pub fn assert_nearest(sample: SamplePosition, exact: Fraction, context: Arguments) {
    let Fraction { top, bottom } = exact;
    let error = (u128::from(sample.0) * bottom).abs_diff(top);
    assert!(
        error * 2 <= bottom,
        "{context}: sample {} should be {}",
        sample.0,
        top as f64 / bottom as f64
    );
}

pub fn tempo(bpm: u16) -> Tempo {
    Tempo::new(bpm).unwrap()
}

pub fn sample_rate(hz: u32) -> SampleRate {
    SampleRate::new(hz).unwrap()
}

/// One click on every beat.
pub fn plain_bar(top: u8, bottom: u8) -> BarPlan {
    let signature = TimeSignature::new(top, bottom).unwrap();
    let mut built_in = built_in_subdivisions(signature.beat_unit()).unwrap();
    let rhythm = Rhythm::Subdivision(built_in.remove(0).pattern);
    BarPlan::new(signature, &rhythm, Accents::NONE).unwrap()
}

pub fn custom_bar(top: u8, bottom: u8, pattern: Pattern) -> BarPlan {
    let signature = TimeSignature::new(top, bottom).unwrap();
    BarPlan::new(signature, &Rhythm::Custom(pattern), Accents::NONE).unwrap()
}

/// A pattern of this many eighth notes.
pub fn eighths(count: usize) -> Pattern {
    let note = Note {
        length: NoteLength::plain(NoteValue::Eighth),
        stroke: Stroke::Normal,
    };
    Pattern::new(vec![note; count]).unwrap()
}

/// Takes every event before `until`, asking for one block at a time as a sound card does.
pub fn play(transport: &mut Transport, until: SamplePosition, block: u64) -> Vec<TransportEvent> {
    let mut events = Vec::new();
    let mut block_end = 0;
    while block_end < until.0 {
        block_end = (block_end + block).min(until.0);
        while let Some(event) = transport.next_event(SamplePosition(block_end)) {
            events.push(event);
        }
    }
    events
}

pub const UNITS_PER_BEAT: u32 = 1_441_440;

/// This length as a whole number of 1/1,441,440ths of a beat.
pub fn count_units(length: Beats) -> u128 {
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
