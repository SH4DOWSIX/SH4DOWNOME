use std::fmt;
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
    /// Every whole number from 1 to 16 divides into it exactly, and every note that fits a beat
    /// (see [`crate::NoteLength::fits`]) is a whole number of them: the shortest is a 64th-note
    /// triplet with a dotted-whole beat, a 144th of it, and a dotted 32nd with that beat is a
    /// 32nd. The tests check every one.
    pub(crate) const TICKS_PER_BEAT: u64 = 1_441_440;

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

/// The written note that lasts one beat: the bottom number of the time signature, dotted in
/// compound time. 3/8 has eighth-note beats, 2/2 half-note beats, 6/4 dotted-half beats.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum BeatUnit {
    /// Simple time over 2, such as 2/2.
    Half,
    /// Simple time over 4, such as 4/4.
    Quarter,
    /// Simple time over 8, such as 3/8.
    Eighth,
    /// Simple time over 16, such as 5/16.
    Sixteenth,
    /// Compound time over 2, such as 6/2.
    DottedWhole,
    /// Compound time over 4, such as 6/4.
    DottedHalf,
    /// Compound time over 8, such as 6/8.
    DottedQuarter,
    /// Compound time over 16, such as 12/16.
    DottedEighth,
}

impl BeatUnit {
    /// Every beat note, simple ones first.
    pub const ALL: [Self; 8] = [
        Self::Half,
        Self::Quarter,
        Self::Eighth,
        Self::Sixteenth,
        Self::DottedWhole,
        Self::DottedHalf,
        Self::DottedQuarter,
        Self::DottedEighth,
    ];

    /// Whether the beat is a dotted note, as in compound time.
    pub const fn is_dotted(self) -> bool {
        matches!(
            self,
            Self::DottedWhole | Self::DottedHalf | Self::DottedQuarter | Self::DottedEighth
        )
    }

    /// How many times longer this beat is than a quarter note in simple time, or a dotted quarter
    /// in compound time, as a power of two: 1 for a half note, -1 for an eighth.
    ///
    /// Each beat note is written as 4/4 or 6/8 is, with every note value moved by this much. A
    /// half-note beat splits into quarters where a quarter-note beat splits into eighths.
    pub(crate) const fn steps_from_quarter(self) -> i8 {
        match self {
            Self::DottedWhole => 2,
            Self::Half | Self::DottedHalf => 1,
            Self::Quarter | Self::DottedQuarter => 0,
            Self::Eighth | Self::DottedEighth => -1,
            Self::Sixteenth => -2,
        }
    }

    /// The beat note of 4/4 or 6/8 that this one is written like.
    #[cfg(test)]
    pub(crate) const fn reference(self) -> Self {
        if self.is_dotted() {
            Self::DottedQuarter
        } else {
            Self::Quarter
        }
    }

    /// How long a whole note lasts.
    pub(crate) const fn whole_note(self) -> Beats {
        // In simple time the bottom number of beats fill a whole note. In compound time a beat
        // is three of those notes, so a whole note is a third as many beats.
        let (beats, thirds) = match self {
            Self::Half => (2, false),
            Self::Quarter => (4, false),
            Self::Eighth => (8, false),
            Self::Sixteenth => (16, false),
            Self::DottedWhole => (2, true),
            Self::DottedHalf => (4, true),
            Self::DottedQuarter => (8, true),
            Self::DottedEighth => (16, true),
        };
        let ticks = Beats::TICKS_PER_BEAT * beats;
        Beats::from_ticks(if thirds { ticks / 3 } else { ticks })
    }
}

impl fmt::Display for BeatUnit {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::Half => "half",
            Self::Quarter => "quarter",
            Self::Eighth => "eighth",
            Self::Sixteenth => "16th",
            Self::DottedWhole => "dotted whole",
            Self::DottedHalf => "dotted half",
            Self::DottedQuarter => "dotted quarter",
            Self::DottedEighth => "dotted eighth",
        })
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
    fn a_whole_note_lasts_as_many_beats_as_the_bottom_number_says() {
        // In simple time the bottom number is how many beats fill a whole note.
        assert_eq!(BeatUnit::Half.whole_note(), Beats::whole(2));
        assert_eq!(BeatUnit::Quarter.whole_note(), Beats::whole(4));
        assert_eq!(BeatUnit::Eighth.whole_note(), Beats::whole(8));
        assert_eq!(BeatUnit::Sixteenth.whole_note(), Beats::whole(16));
        // In compound time a beat is three of the bottom number's notes.
        assert_eq!(BeatUnit::DottedWhole.whole_note() * 3, Beats::whole(2));
        assert_eq!(BeatUnit::DottedHalf.whole_note() * 3, Beats::whole(4));
        assert_eq!(BeatUnit::DottedQuarter.whole_note() * 3, Beats::whole(8));
        assert_eq!(BeatUnit::DottedEighth.whole_note() * 3, Beats::whole(16));
    }
}
