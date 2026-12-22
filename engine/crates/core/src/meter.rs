use std::fmt;

use crate::beats::BeatUnit;
use crate::error::RhythmError;

/// The most beats a bar can have.
const MAX_BEATS: u8 = 32;

/// A time signature, such as 4/4 or 6/8.
///
/// ```
/// use sh4downome_core::TimeSignature;
///
/// assert_eq!(TimeSignature::new(4, 4)?.beats_per_bar(), 4);
/// assert_eq!(TimeSignature::new(6, 8)?.beats_per_bar(), 2);
/// # Ok::<(), sh4downome_core::RhythmError>(())
/// ```
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct TimeSignature {
    top: u8,
    bottom: u8,
}

impl TimeSignature {
    /// The top number is 1 to 32. The bottom number is 2, 4, 8 or 16.
    pub const fn new(top: u8, bottom: u8) -> Result<Self, RhythmError> {
        if top == 0 || top > MAX_BEATS || !matches!(bottom, 2 | 4 | 8 | 16) {
            return Err(RhythmError::NoSuchTimeSignature { top, bottom });
        }
        Ok(Self { top, bottom })
    }

    /// The top number.
    pub const fn top(self) -> u8 {
        self.top
    }

    /// The bottom number.
    pub const fn bottom(self) -> u8 {
        self.bottom
    }

    /// Whether this is compound time: a top number of 6, 9, 12 or more threes, over any bottom
    /// number. Its beats are dotted notes, each three of the bottom number's notes. 3/8 and 3/4
    /// are simple time with three beats.
    pub const fn is_compound(self) -> bool {
        self.top > 3 && self.top.is_multiple_of(3)
    }

    /// How many beats are in a bar. 6/8 and 6/4 have two.
    pub const fn beats_per_bar(self) -> u8 {
        if self.is_compound() {
            self.top / 3
        } else {
            self.top
        }
    }

    /// The written note that lasts one beat: the bottom number's note in simple time, and a dotted
    /// note twice as long in compound time.
    pub const fn beat_unit(self) -> BeatUnit {
        match (self.is_compound(), self.bottom) {
            (false, 2) => BeatUnit::Half,
            (false, 4) => BeatUnit::Quarter,
            (false, 8) => BeatUnit::Eighth,
            (false, _) => BeatUnit::Sixteenth,
            (true, 2) => BeatUnit::DottedWhole,
            (true, 4) => BeatUnit::DottedHalf,
            (true, 8) => BeatUnit::DottedQuarter,
            (true, _) => BeatUnit::DottedEighth,
        }
    }
}

impl fmt::Display for TimeSignature {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}/{}", self.top, self.bottom)
    }
}

/// Which beats of the bar are accented. Beats count from 0.
///
/// Small enough to copy, so accents can change during playback without allocating memory.
///
/// ```
/// use sh4downome_core::Accents;
///
/// let accents: Accents = [true, false, true, false].into_iter().collect();
/// assert!(accents.contains(2));
/// assert!(!accents.contains(3));
/// ```
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub struct Accents {
    /// The lowest bit is the first beat.
    beats: u32,
}

const _: () = assert!(u32::BITS >= MAX_BEATS as u32);

impl Accents {
    /// No accents.
    pub const NONE: Self = Self { beats: 0 };

    /// Whether this beat is accented.
    pub const fn contains(self, beat: u8) -> bool {
        self.beats & Self::bit(beat) != 0
    }

    /// The same accents with one beat turned on or off. A beat no bar can have is ignored.
    #[must_use]
    pub const fn with(self, beat: u8, accented: bool) -> Self {
        let beats = if accented {
            self.beats | Self::bit(beat)
        } else {
            self.beats & !Self::bit(beat)
        };
        Self { beats }
    }

    const fn bit(beat: u8) -> u32 {
        if beat < MAX_BEATS { 1 << beat } else { 0 }
    }
}

/// Takes one on/off setting per beat, starting with the first.
impl FromIterator<bool> for Accents {
    fn from_iter<I: IntoIterator<Item = bool>>(beats: I) -> Self {
        (0..MAX_BEATS)
            .zip(beats)
            .fold(Self::NONE, |accents, (beat, on)| accents.with(beat, on))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn impossible_time_signatures_are_refused() {
        for (top, bottom) in [(0, 4), (33, 4), (4, 0), (4, 1), (4, 3), (4, 32)] {
            assert_eq!(
                TimeSignature::new(top, bottom),
                Err(RhythmError::NoSuchTimeSignature { top, bottom })
            );
        }
    }

    #[test]
    fn threes_above_three_are_compound_over_any_bottom_number() {
        let compound = [6, 9, 12, 15, 18, 21, 24, 27, 30];
        for bottom in [2, 4, 8, 16] {
            for top in 1..=32 {
                let signature = TimeSignature::new(top, bottom).unwrap();
                let expected = compound.contains(&top);
                assert_eq!(signature.is_compound(), expected, "{signature}");

                let beats = if expected { top / 3 } else { top };
                assert_eq!(signature.beats_per_bar(), beats, "{signature}");
                assert_eq!(signature.beat_unit().is_dotted(), expected, "{signature}");
            }
        }
    }

    #[test]
    fn the_beat_is_the_bottom_number_or_a_dotted_note_twice_as_long() {
        for (top, bottom, unit) in [
            (2, 2, BeatUnit::Half),
            (4, 4, BeatUnit::Quarter),
            (3, 8, BeatUnit::Eighth),
            (5, 16, BeatUnit::Sixteenth),
            (6, 2, BeatUnit::DottedWhole),
            (6, 4, BeatUnit::DottedHalf),
            (9, 4, BeatUnit::DottedHalf),
            (6, 8, BeatUnit::DottedQuarter),
            (12, 8, BeatUnit::DottedQuarter),
            (12, 16, BeatUnit::DottedEighth),
        ] {
            let signature = TimeSignature::new(top, bottom).unwrap();
            assert_eq!(signature.beat_unit(), unit, "{signature}");
        }
    }

    #[test]
    fn a_bar_lasts_what_the_time_signature_says() {
        // Top number times the bottom number's note, measured in whole notes.
        for bottom in [2u8, 4, 8, 16] {
            for top in 1..=32u8 {
                let signature = TimeSignature::new(top, bottom).unwrap();
                let bar = crate::Beats::whole(u32::from(signature.beats_per_bar()));
                let whole = signature.beat_unit().whole_note();
                assert_eq!(
                    bar.ticks() * u64::from(bottom),
                    whole.ticks() * u64::from(top),
                    "{signature}"
                );
            }
        }
    }

    #[test]
    fn three_eight_is_simple_time_with_three_beats() {
        let signature = TimeSignature::new(3, 8).unwrap();
        assert!(!signature.is_compound());
        assert_eq!(signature.beats_per_bar(), 3);
    }

    #[test]
    fn each_beat_is_accented_on_its_own() {
        for beat in 0..MAX_BEATS {
            let one = Accents::NONE.with(beat, true);
            for other in 0..=u8::MAX {
                assert_eq!(one.contains(other), other == beat);
            }
            assert_eq!(one.with(beat, false), Accents::NONE);
        }
    }

    #[test]
    fn too_many_accents_are_ignored() {
        assert_eq!(Accents::NONE.with(MAX_BEATS, true), Accents::NONE);
        let all: Accents = [true; 100].into_iter().collect();
        assert!(all.contains(31) && !all.contains(32));
    }
}
