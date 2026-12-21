use std::fmt;

use crate::beats::{BeatUnit, Beats};
use crate::error::RhythmError;

/// A written note, before any dot or tuplet.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum NoteValue {
    /// Four quarter notes.
    Whole,
    /// Two quarter notes.
    Half,
    /// One beat in simple time.
    Quarter,
    /// Half a quarter note.
    Eighth,
    /// A quarter of a quarter note.
    Sixteenth,
    /// An eighth of a quarter note.
    ThirtySecond,
    /// A sixteenth of a quarter note.
    SixtyFourth,
}

impl NoteValue {
    /// Every note value, longest first.
    pub const ALL: [Self; 7] = [
        Self::Whole,
        Self::Half,
        Self::Quarter,
        Self::Eighth,
        Self::Sixteenth,
        Self::ThirtySecond,
        Self::SixtyFourth,
    ];

    /// How many of these fill a whole note.
    const fn per_whole_note(self) -> u64 {
        match self {
            Self::Whole => 1,
            Self::Half => 2,
            Self::Quarter => 4,
            Self::Eighth => 8,
            Self::Sixteenth => 16,
            Self::ThirtySecond => 32,
            Self::SixtyFourth => 64,
        }
    }

    const fn can_be_dotted(self) -> bool {
        matches!(
            self,
            Self::Half | Self::Quarter | Self::Eighth | Self::Sixteenth
        )
    }

    const fn allows_tuplet(self, number: u8) -> bool {
        match self {
            Self::Quarter => matches!(number, 2..=7),
            Self::Eighth | Self::Sixteenth => matches!(number, 2..=9),
            Self::ThirtySecond => number == 3,
            Self::Whole | Self::Half | Self::SixtyFourth => false,
        }
    }
}

impl fmt::Display for NoteValue {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::Whole => "whole",
            Self::Half => "half",
            Self::Quarter => "quarter",
            Self::Eighth => "eighth",
            Self::Sixteenth => "16th",
            Self::ThirtySecond => "32nd",
            Self::SixtyFourth => "64th",
        })
    }
}

/// How long a note or rest lasts, as it is written: a note value, plus a dot or a tuplet.
///
/// ```
/// use sh4downome_core::{BeatUnit, Beats, NoteLength, NoteValue};
///
/// let triplet = NoteLength::tuplet(NoteValue::Eighth, 3)?;
/// assert_eq!(triplet.in_beats(BeatUnit::Quarter) * 3, Beats::ONE);
/// # Ok::<(), sh4downome_core::RhythmError>(())
/// ```
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct NoteLength {
    value: NoteValue,
    change: LengthChange,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
enum LengthChange {
    None,
    Dot,
    Tuplet(u8),
}

impl NoteLength {
    /// A note with no dot and no tuplet.
    pub const fn plain(value: NoteValue) -> Self {
        Self {
            value,
            change: LengthChange::None,
        }
    }

    /// A dotted note, half as long again. Whole, 32nd and 64th notes cannot be dotted.
    pub const fn dotted(value: NoteValue) -> Result<Self, RhythmError> {
        if !value.can_be_dotted() {
            return Err(RhythmError::CannotDot(value));
        }
        Ok(Self {
            value,
            change: LengthChange::Dot,
        })
    }

    /// One note of a tuplet. Quarter notes go up to 7, eighths and 16ths up to 9, and 32nds only
    /// form triplets.
    pub const fn tuplet(value: NoteValue, number: u8) -> Result<Self, RhythmError> {
        if !value.allows_tuplet(number) {
            return Err(RhythmError::NoSuchTuplet { value, number });
        }
        Ok(Self {
            value,
            change: LengthChange::Tuplet(number),
        })
    }

    /// The written note, without its dot or tuplet.
    pub const fn value(self) -> NoteValue {
        self.value
    }

    /// Whether the note has a dot.
    pub const fn is_dotted(self) -> bool {
        matches!(self.change, LengthChange::Dot)
    }

    /// The number over the tuplet bracket, if the note is in a tuplet.
    pub const fn tuplet_number(self) -> Option<u8> {
        match self.change {
            LengthChange::Tuplet(number) => Some(number),
            LengthChange::None | LengthChange::Dot => None,
        }
    }

    /// The exact length in beats.
    ///
    /// Triplets last two thirds of the written note. Every other tuplet splits one beat into
    /// equal parts, whichever note value is written.
    pub const fn in_beats(self, unit: BeatUnit) -> Beats {
        let plain = unit.whole_note().ticks() / self.value.per_whole_note();
        // The tests check that each of these divisions is exact.
        Beats::from_ticks(match self.change {
            LengthChange::None => plain,
            LengthChange::Dot => plain * 3 / 2,
            LengthChange::Tuplet(3) => plain * 2 / 3,
            LengthChange::Tuplet(number) => Beats::TICKS_PER_BEAT / number as u64,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[derive(Clone, Copy)]
    enum Expected {
        OfWholeNote(u64, u64),
        OfBeat(u64, u64),
    }
    use Expected::{OfBeat, OfWholeNote};

    /// Every length that can be written, with the fraction it should last, worked out separately
    /// from the code under test.
    fn all_lengths() -> Vec<(NoteLength, Expected)> {
        let mut lengths = Vec::new();
        for (value, share) in NoteValue::ALL.into_iter().zip([1, 2, 4, 8, 16, 32, 64]) {
            lengths.push((NoteLength::plain(value), OfWholeNote(1, share)));
            if let Ok(dotted) = NoteLength::dotted(value) {
                lengths.push((dotted, OfWholeNote(3, share * 2)));
            }
            for number in 0..=u8::MAX {
                if let Ok(tuplet) = NoteLength::tuplet(value, number) {
                    let expected = match number {
                        3 => OfWholeNote(2, share * 3),
                        _ => OfBeat(1, u64::from(number)),
                    };
                    lengths.push((tuplet, expected));
                }
            }
        }
        lengths
    }

    #[test]
    fn every_length_is_exact() {
        let lengths = all_lengths();
        // 7 plain, 4 dotted, 6 + 8 + 8 + 1 tuplets.
        assert_eq!(lengths.len(), 34);

        // A whole note is 4 beats in simple time and 8/3 beats in compound time.
        for (unit, whole, per) in [(BeatUnit::Quarter, 4, 1), (BeatUnit::DottedQuarter, 8, 3)] {
            for (length, expected) in &lengths {
                let (top, bottom) = match *expected {
                    OfWholeNote(top, bottom) => (top * whole, bottom * per),
                    OfBeat(top, bottom) => (top, bottom),
                };
                assert_eq!(
                    length.in_beats(unit).ticks() * bottom,
                    top * Beats::TICKS_PER_BEAT,
                    "{length:?} with a beat of {unit:?}"
                );
            }
        }
    }

    #[test]
    fn a_32nd_triplet_lasts_its_written_length() {
        let triplet = NoteLength::tuplet(NoteValue::ThirtySecond, 3).unwrap();
        assert_eq!(triplet.in_beats(BeatUnit::Quarter) * 12, Beats::ONE);
    }

    #[test]
    fn only_some_notes_can_be_dotted() {
        let refused = NoteValue::ALL.map(|value| NoteLength::dotted(value).is_err());
        assert_eq!(refused, [true, false, false, false, false, true, true]);
    }

    #[test]
    fn unsupported_tuplets_are_refused() {
        for (value, number) in [
            (NoteValue::Quarter, 0),
            (NoteValue::Quarter, 1),
            (NoteValue::Quarter, 8),
            (NoteValue::Eighth, 10),
            (NoteValue::ThirtySecond, 5),
            (NoteValue::Half, 3),
        ] {
            assert_eq!(
                NoteLength::tuplet(value, number),
                Err(RhythmError::NoSuchTuplet { value, number })
            );
        }
    }

    #[test]
    fn a_length_remembers_how_it_was_written() {
        let dotted = NoteLength::dotted(NoteValue::Eighth).unwrap();
        assert_eq!(dotted.value(), NoteValue::Eighth);
        assert!(dotted.is_dotted());
        assert_eq!(dotted.tuplet_number(), None);

        let tuplet = NoteLength::tuplet(NoteValue::Sixteenth, 5).unwrap();
        assert!(!tuplet.is_dotted());
        assert_eq!(tuplet.tuplet_number(), Some(5));
    }
}
