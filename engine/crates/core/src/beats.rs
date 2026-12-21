use std::iter::Sum;
use std::ops::{Add, Mul, Sub};

/// An exact length or position, measured in beats.
///
/// Held as a whole number of ticks. Every note length and polyrhythm the app allows is a whole
/// number of ticks, so adding them up never rounds.
///
/// ```
/// use sh4downome_core::Beats;
///
/// let quintuplet = Beats::ONE.divided_by(5).unwrap();
/// assert_eq!(quintuplet * 5, Beats::ONE);
/// ```
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Beats {
    ticks: u64,
}

impl Beats {
    /// The smallest number that every whole number from 1 to 16 divides into exactly.
    pub(crate) const TICKS_PER_BEAT: u64 = 720_720;

    /// No time at all: the start.
    pub const ZERO: Self = Self { ticks: 0 };
    /// One beat.
    pub const ONE: Self = Self::whole(1);

    /// A whole number of beats.
    pub const fn whole(beats: u32) -> Self {
        Self {
            ticks: beats as u64 * Self::TICKS_PER_BEAT,
        }
    }

    /// An equal share of this length, or `None` if it cannot be split exactly.
    pub const fn divided_by(self, parts: u32) -> Option<Self> {
        match self.ticks.checked_rem(parts as u64) {
            Some(0) => Some(Self {
                ticks: self.ticks / parts as u64,
            }),
            _ => None,
        }
    }

    /// The number of beats, for working out times. Not exact, but closer than any clock can measure.
    ///
    /// ```
    /// use sh4downome_core::Beats;
    ///
    /// assert_eq!(Beats::ONE.divided_by(4).unwrap().to_f64(), 0.25);
    /// ```
    pub const fn to_f64(self) -> f64 {
        self.ticks as f64 / Self::TICKS_PER_BEAT as f64
    }

    pub(crate) const fn from_ticks(ticks: u64) -> Self {
        Self { ticks }
    }

    pub(crate) const fn ticks(self) -> u64 {
        self.ticks
    }
}

impl Add for Beats {
    type Output = Self;

    fn add(self, other: Self) -> Self {
        Self::from_ticks(self.ticks.saturating_add(other.ticks))
    }
}

/// Stops at zero: there are no negative lengths.
impl Sub for Beats {
    type Output = Self;

    fn sub(self, other: Self) -> Self {
        Self::from_ticks(self.ticks.saturating_sub(other.ticks))
    }
}

impl Mul<u32> for Beats {
    type Output = Self;

    fn mul(self, times: u32) -> Self {
        Self::from_ticks(self.ticks.saturating_mul(u64::from(times)))
    }
}

impl Sum for Beats {
    fn sum<I: Iterator<Item = Self>>(lengths: I) -> Self {
        lengths.fold(Self::ZERO, Add::add)
    }
}

/// The written note that lasts one beat.
///
/// In simple time a beat is always written as a quarter note, whatever the bottom number of the
/// time signature. The Qt app does the same, and saved pieces depend on it.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum BeatUnit {
    /// Simple time.
    Quarter,
    /// Compound time.
    DottedQuarter,
}

impl BeatUnit {
    /// How long a whole note lasts.
    pub(crate) const fn whole_note(self) -> Beats {
        match self {
            Self::Quarter => Beats::whole(4),
            // Eight eighth notes, three to a beat.
            Self::DottedQuarter => Beats::from_ticks(Beats::TICKS_PER_BEAT * 8 / 3),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_beat_splits_exactly_into_every_number_up_to_sixteen() {
        for parts in 1..=16 {
            assert_eq!(Beats::ONE.divided_by(parts).unwrap() * parts, Beats::ONE);
        }
    }

    #[test]
    fn an_inexact_split_is_refused() {
        assert_eq!(Beats::ONE.divided_by(17), None);
        assert_eq!(Beats::ONE.divided_by(0), None);
    }

    #[test]
    fn extreme_lengths_do_not_panic() {
        let longest = Beats::from_ticks(u64::MAX);
        assert_eq!(longest + Beats::ONE, longest);
        assert_eq!(longest * 2, longest);
        assert_eq!(Beats::ZERO - Beats::ONE, Beats::ZERO);
    }

    #[test]
    fn a_whole_note_is_four_quarters_or_eight_eighths() {
        assert_eq!(BeatUnit::Quarter.whole_note(), Beats::whole(4));
        assert_eq!(BeatUnit::DottedQuarter.whole_note() * 3, Beats::whole(8));
    }
}
