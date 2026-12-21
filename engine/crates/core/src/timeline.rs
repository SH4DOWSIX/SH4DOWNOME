use std::fmt;

use crate::beats::Beats;
use crate::error::RhythmError;

const SECONDS_PER_MINUTE: u128 = 60;

/// A tempo in whole beats per minute, from 1 to 300.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Tempo {
    bpm: u16,
}

impl Tempo {
    /// The slowest tempo.
    pub const MIN: Self = Self { bpm: 1 };
    /// The fastest tempo.
    pub const MAX: Self = Self { bpm: 300 };

    /// A tempo from 1 to 300 BPM.
    pub const fn new(bpm: u16) -> Result<Self, RhythmError> {
        if bpm < Self::MIN.bpm || bpm > Self::MAX.bpm {
            return Err(RhythmError::NoSuchTempo { bpm });
        }
        Ok(Self { bpm })
    }

    /// Beats per minute.
    pub const fn bpm(self) -> u16 {
        self.bpm
    }
}

impl fmt::Display for Tempo {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{} BPM", self.bpm)
    }
}

/// How many samples the sound card plays each second.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct SampleRate {
    hz: u32,
}

impl SampleRate {
    /// 48,000 samples per second, which most sound cards use.
    pub const COMMON: Self = Self { hz: 48_000 };

    /// Any rate above zero.
    pub const fn new(hz: u32) -> Result<Self, RhythmError> {
        if hz == 0 {
            return Err(RhythmError::NoSampleRate);
        }
        Ok(Self { hz })
    }

    /// Samples per second.
    pub const fn hz(self) -> u32 {
        self.hz
    }
}

/// One audio sample, counted from the start of playback.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct SamplePosition(pub u64);

impl SamplePosition {
    /// The sample at the same moment, on a sound card with another sample rate.
    #[must_use]
    pub fn at_other_rate(self, from: SampleRate, to: SampleRate) -> Self {
        FractionalSample::from(self)
            .at_other_rate(from, to)
            .rounded()
    }
}

/// Turns positions in beats into samples, through any number of tempo changes.
///
/// Every position is worked out in one step from the last tempo change, so rounding never adds up.
///
/// ```
/// use sh4downome_core::{Beats, SamplePosition, SampleRate, Tempo, Timeline};
///
/// let mut timeline = Timeline::new(SampleRate::new(48_000)?, Tempo::new(120)?);
/// assert_eq!(timeline.sample_at(Beats::whole(4)), SamplePosition(96_000));
///
/// timeline.change_tempo(Beats::whole(4), Tempo::new(60)?);
/// assert_eq!(timeline.sample_at(Beats::whole(5)), SamplePosition(144_000));
/// # Ok::<(), sh4downome_core::RhythmError>(())
/// ```
#[derive(Clone, Debug)]
pub struct Timeline {
    sample_rate: SampleRate,
    tempo: Tempo,
    changed_at_beat: Beats,
    changed_at_sample: FractionalSample,
}

impl Timeline {
    /// A timeline that starts at beat zero and sample zero.
    pub const fn new(sample_rate: SampleRate, tempo: Tempo) -> Self {
        Self {
            sample_rate,
            tempo,
            changed_at_beat: Beats::ZERO,
            changed_at_sample: FractionalSample::ZERO,
        }
    }

    /// The current tempo.
    pub const fn tempo(&self) -> Tempo {
        self.tempo
    }

    /// The sample nearest to this position.
    ///
    /// Positions before the last tempo change are no longer known, and give the change itself.
    pub fn sample_at(&self, position: Beats) -> SamplePosition {
        self.exact_sample_at(position).rounded()
    }

    /// Plays everything after this position at a new tempo.
    ///
    /// The position must not be before the last change. If it is, the tempo changes there instead.
    pub fn change_tempo(&mut self, at: Beats, tempo: Tempo) {
        self.changed_at_sample = self.exact_sample_at(at);
        self.changed_at_beat = self.changed_at_beat.max(at);
        self.tempo = tempo;
    }

    /// Counts in samples of another length from here on. Every position keeps its moment in time.
    pub fn change_sample_rate(&mut self, sample_rate: SampleRate) {
        self.changed_at_sample = self
            .changed_at_sample
            .at_other_rate(self.sample_rate, sample_rate);
        self.sample_rate = sample_rate;
    }

    fn exact_sample_at(&self, position: Beats) -> FractionalSample {
        let ticks = u128::from((position - self.changed_at_beat).ticks());
        let samples_per_minute = u128::from(self.sample_rate.hz) * SECONDS_PER_MINUTE;
        let ticks_per_minute = u128::from(Beats::TICKS_PER_BEAT) * u128::from(self.tempo.bpm);
        self.changed_at_sample
            .plus_fraction(ticks * samples_per_minute, ticks_per_minute)
    }
}

/// A position between samples, in steps of 1/2^64 of a sample.
///
/// A tempo change nearly always falls between two samples. Rounding it to a whole one would add
/// up to half a sample of error for every change. At this size, a billion changes add less than a
/// billionth of a sample.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct FractionalSample {
    steps: u128,
}

impl From<SamplePosition> for FractionalSample {
    fn from(position: SamplePosition) -> Self {
        Self {
            steps: u128::from(position.0) << Self::FRACTION_BITS,
        }
    }
}

impl FractionalSample {
    const ZERO: Self = Self { steps: 0 };
    const FRACTION_BITS: u32 = 64;
    const HALF: u128 = 1 << (Self::FRACTION_BITS - 1);

    /// Adds `top / bottom` samples. `bottom` must be above zero and fit in 64 bits.
    fn plus_fraction(self, top: u128, bottom: u128) -> Self {
        // Whole samples and the remainder are scaled separately, so neither can overflow.
        let whole = (top / bottom).min(u128::from(u64::MAX)) << Self::FRACTION_BITS;
        let fraction = ((top % bottom) << Self::FRACTION_BITS) / bottom;
        Self {
            steps: self.steps.saturating_add(whole).saturating_add(fraction),
        }
    }

    fn at_other_rate(self, from: SampleRate, to: SampleRate) -> Self {
        let (from, to) = (u128::from(from.hz), u128::from(to.hz));
        let whole = self.steps >> Self::FRACTION_BITS;
        let fraction = self.steps & u128::from(u64::MAX);
        let moved = Self::ZERO.plus_fraction(whole * to, from);
        Self {
            steps: moved.steps.saturating_add(fraction * to / from),
        }
    }

    fn rounded(self) -> SamplePosition {
        // The shift leaves 64 bits, so nothing is cut off.
        SamplePosition((self.steps.saturating_add(Self::HALF) >> Self::FRACTION_BITS) as u64)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn timeline(bpm: u16) -> Timeline {
        Timeline::new(SampleRate::new(44_100).unwrap(), Tempo::new(bpm).unwrap())
    }

    #[test]
    fn tempo_is_limited_to_1_to_300() {
        assert!(Tempo::new(1).is_ok());
        assert!(Tempo::new(300).is_ok());
        for bpm in [0, 301, u16::MAX] {
            assert_eq!(Tempo::new(bpm), Err(RhythmError::NoSuchTempo { bpm }));
        }
    }

    #[test]
    fn a_sample_rate_of_zero_is_refused() {
        assert_eq!(SampleRate::new(0), Err(RhythmError::NoSampleRate));
    }

    #[test]
    fn a_position_before_the_last_change_gives_the_change() {
        let mut timeline = timeline(60);
        timeline.change_tempo(Beats::whole(2), Tempo::MAX);
        assert_eq!(timeline.sample_at(Beats::ONE), SamplePosition(88_200));

        timeline.change_tempo(Beats::ONE, Tempo::new(60).unwrap());
        assert_eq!(timeline.sample_at(Beats::whole(3)), SamplePosition(132_300));
    }

    #[test]
    fn changing_to_the_same_tempo_moves_nothing() {
        let untouched = timeline(130);
        let mut changed = timeline(130);
        let third = Beats::ONE.divided_by(3).unwrap();
        for note in 1..100_000 {
            let position = third * note;
            changed.change_tempo(position, untouched.tempo());
            assert_eq!(changed.sample_at(position), untouched.sample_at(position));
        }
    }

    #[test]
    fn another_sample_rate_moves_nothing_in_time() {
        let rates = [48_000, 192_000, 8_000, 96_000, 44_100].map(|hz| SampleRate::new(hz).unwrap());
        let mut moved = timeline(130);
        let third = Beats::ONE.divided_by(3).unwrap();
        for note in 0..10_000 {
            let rate = rates[note as usize % rates.len()];
            moved.change_tempo(third * note, Tempo::new(130).unwrap());
            moved.change_sample_rate(rate);
            let fresh = Timeline::new(rate, moved.tempo());
            for later in [note, note + 1, note + 1_000] {
                let position = third * later;
                let error = moved
                    .sample_at(position)
                    .0
                    .abs_diff(fresh.sample_at(position).0);
                // A position exactly between two samples may round either way.
                assert!(error <= 1, "note {later}");
            }
        }
    }

    #[test]
    fn extreme_positions_do_not_panic() {
        let furthest = Beats::from_ticks(u64::MAX);
        let mut timeline = Timeline::new(SampleRate::new(u32::MAX).unwrap(), Tempo::MIN);
        assert_eq!(timeline.sample_at(furthest), SamplePosition(u64::MAX));
        timeline.change_tempo(furthest, Tempo::MAX);
        assert_eq!(timeline.sample_at(furthest), SamplePosition(u64::MAX));
        timeline.change_sample_rate(SampleRate::new(1).unwrap());
        timeline.change_sample_rate(SampleRate::new(u32::MAX).unwrap());
        assert!(timeline.sample_at(furthest) > SamplePosition(u64::MAX / 2));
    }
}
