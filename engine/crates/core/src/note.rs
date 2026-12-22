use std::fmt;

use crate::beats::{BeatUnit, Beats};
use crate::error::RhythmError;

/// A written note, before any dot or tuplet.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum NoteValue {
    /// The longest.
    Whole,
    /// Half a whole note.
    Half,
    /// A quarter of a whole note.
    Quarter,
    /// An eighth of a whole note.
    Eighth,
    /// A 16th of a whole note.
    Sixteenth,
    /// A 32nd of a whole note.
    ThirtySecond,
    /// A 64th of a whole note.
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

    /// The note value this many times twice as long, or half as long when negative. None if
    /// there is no such note value.
    pub(crate) const fn shifted(self, steps: i8) -> Option<Self> {
        let index = match self {
            Self::Whole => 0,
            Self::Half => 1,
            Self::Quarter => 2,
            Self::Eighth => 3,
            Self::Sixteenth => 4,
            Self::ThirtySecond => 5,
            Self::SixtyFourth => 6,
        } - steps;
        if index < 0 || index >= Self::ALL.len() as i8 {
            return None;
        }
        Some(Self::ALL[index as usize])
    }

    /// Whether this note can be dotted. A dotted 64th would need 128th notes beside it.
    const fn can_be_dotted(self) -> bool {
        !matches!(self, Self::SixtyFourth)
    }

    /// Whether this note can be a triplet, three in the time of two. A whole-note triplet would
    /// last longer than most bars.
    const fn can_be_triplet(self) -> bool {
        !matches!(self, Self::Whole)
    }

    /// Whether this note carries a tuplet of this number other than a triplet, as written in 4/4
    /// or, when `is_compound`, in 6/8.
    ///
    /// Such a tuplet fills exactly one beat, so it is written only in the note value that does so
    /// as music is usually written:
    ///
    /// - With a quarter-note beat, 5, 6 and 7 are 16ths, in the time of four, and 9 are 32nds, in
    ///   the time of eight.
    /// - With a dotted-quarter beat, 2 and 4 are eighths, in the time of three, and 5 and 7 are
    ///   16ths, in the time of six.
    const fn allows_tuplet(self, number: u8, is_compound: bool) -> bool {
        match (number, is_compound) {
            (5..=7, false) => matches!(self, Self::Sixteenth),
            (9, false) => matches!(self, Self::ThirtySecond),
            (2 | 4, true) => matches!(self, Self::Eighth),
            (5 | 7, true) => matches!(self, Self::Sixteenth),
            _ => false,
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
/// // In 3/8 the beat is an eighth, so an eighth-note triplet lasts two beats.
/// assert_eq!(triplet.in_beats(BeatUnit::Eighth) * 3, Beats::whole(2));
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

    /// A dotted note, half as long again. Whether it can be written depends on the beat: see
    /// [`NoteLength::fits`].
    pub const fn dotted(value: NoteValue) -> Self {
        Self {
            value,
            change: LengthChange::Dot,
        }
    }

    /// One note of a tuplet of 2 to 9. Whether it can be written depends on the beat: see
    /// [`NoteLength::fits`].
    pub const fn tuplet(value: NoteValue, number: u8) -> Result<Self, RhythmError> {
        if !matches!(number, 2..=9) {
            return Err(RhythmError::NoSuchTuplet { value, number });
        }
        Ok(Self {
            value,
            change: LengthChange::Tuplet(number),
        })
    }

    /// Whether music with this beat note is written with it.
    ///
    /// A note, a dotted note or a triplet lasts as long as it is written in any time signature,
    /// so these fit every beat: any plain note, any dotted note but a 64th, and any triplet but a
    /// whole note. Every other tuplet fills exactly one beat, so it is written in the note that
    /// does so with this beat: as 4/4 or 6/8 writes it, with the note value moved as far as the
    /// beat is. A quintuplet is five 16ths with a quarter-note beat, and five eighths with a
    /// half-note beat. See [`NoteValue`]'s rules for 4/4 and 6/8.
    pub const fn fits(self, unit: BeatUnit) -> bool {
        match self.change {
            LengthChange::None => true,
            LengthChange::Dot => self.value.can_be_dotted(),
            LengthChange::Tuplet(3) => self.value.can_be_triplet(),
            LengthChange::Tuplet(number) => match self.value.shifted(-unit.steps_from_quarter()) {
                Some(written) => written.allows_tuplet(number, unit.is_dotted()),
                None => false,
            },
        }
    }

    /// The same dot or tuplet on another note value.
    pub(crate) const fn with_value(self, value: NoteValue) -> Self {
        Self { value, ..self }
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

    /// The exact length in beats, for a length that [`NoteLength::fits`] the beat.
    ///
    /// Triplets last two thirds of the written note. Every other tuplet splits one beat into
    /// equal parts.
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

    /// Every length that can be made, whether or not it fits a beat.
    fn every_length() -> Vec<NoteLength> {
        let mut lengths = Vec::new();
        for value in NoteValue::ALL {
            lengths.push(NoteLength::plain(value));
            lengths.push(NoteLength::dotted(value));
            for number in 2..=9 {
                lengths.push(NoteLength::tuplet(value, number).unwrap());
            }
        }
        lengths
    }

    /// The length in whole notes, as a fraction, worked out separately from the code under test.
    /// A tuplet other than a triplet fills one beat, which is `beat` whole notes.
    fn in_whole_notes(length: NoteLength, beat: (u64, u64)) -> (u64, u64) {
        let share = match length.value() {
            NoteValue::Whole => 1,
            NoteValue::Half => 2,
            NoteValue::Quarter => 4,
            NoteValue::Eighth => 8,
            NoteValue::Sixteenth => 16,
            NoteValue::ThirtySecond => 32,
            NoteValue::SixtyFourth => 64,
        };
        match (length.is_dotted(), length.tuplet_number()) {
            (true, _) => (3, share * 2),
            (false, Some(3)) => (2, share * 3),
            (false, Some(number)) => (beat.0, beat.1 * u64::from(number)),
            (false, None) => (1, share),
        }
    }

    /// How long one beat lasts in whole notes: the bottom number's note, or a dotted one twice as
    /// long.
    fn beat_in_whole_notes(unit: BeatUnit) -> (u64, u64) {
        match unit {
            BeatUnit::Half => (1, 2),
            BeatUnit::Quarter => (1, 4),
            BeatUnit::Eighth => (1, 8),
            BeatUnit::Sixteenth => (1, 16),
            BeatUnit::DottedWhole => (3, 2),
            BeatUnit::DottedHalf => (3, 4),
            BeatUnit::DottedQuarter => (3, 8),
            BeatUnit::DottedEighth => (3, 16),
        }
    }

    #[test]
    fn every_length_that_fits_is_exact_with_every_beat() {
        for unit in BeatUnit::ALL {
            let beat = beat_in_whole_notes(unit);
            for length in every_length().into_iter().filter(|l| l.fits(unit)) {
                // length / beat, in beats.
                let (top, bottom) = in_whole_notes(length, beat);
                assert_eq!(
                    u128::from(length.in_beats(unit).ticks()) * u128::from(bottom * beat.0),
                    u128::from(top * beat.1) * u128::from(Beats::TICKS_PER_BEAT),
                    "{length:?} with a beat of a {unit} note"
                );
            }
        }
    }

    #[test]
    fn a_tuplet_that_fills_a_beat_is_written_as_four_four_or_six_eight_moves_it() {
        let fills_a_beat =
            |length: &NoteLength| matches!(length.tuplet_number(), Some(number) if number != 3);
        for unit in BeatUnit::ALL {
            let reference = unit.reference();
            let steps = unit.steps_from_quarter();
            let in_reference: Vec<_> = every_length()
                .into_iter()
                .filter(|l| fills_a_beat(l) && l.fits(reference))
                .collect();
            assert_eq!(in_reference.len(), 4, "{unit}");
            for length in in_reference {
                let Some(value) = length.value().shifted(steps) else {
                    continue;
                };
                let moved = length.with_value(value);
                assert!(moved.fits(unit), "{moved:?} with a {unit} beat");
                assert_eq!(
                    moved.in_beats(unit),
                    length.in_beats(reference),
                    "{moved:?}"
                );
            }
            // No other note value carries these tuplets with this beat.
            for length in every_length()
                .into_iter()
                .filter(|l| fills_a_beat(l) && l.fits(unit))
            {
                let back = length.value().shifted(-steps).map(|v| length.with_value(v));
                assert!(
                    back.is_some_and(|back| back.fits(reference)),
                    "{length:?} with a {unit} beat"
                );
            }
        }
    }

    #[test]
    fn four_four_and_six_eight_have_these_lengths() {
        let fits = |length: NoteLength| length.fits(BeatUnit::Quarter);
        // Every plain note, dots on all but a 64th, and triplets of all but a whole note.
        assert!(
            NoteValue::ALL
                .into_iter()
                .all(|v| fits(NoteLength::plain(v)))
        );
        let dotted = NoteValue::ALL.map(|v| fits(NoteLength::dotted(v)));
        assert_eq!(dotted, [true, true, true, true, true, true, false]);
        let tuplet = |v, n| fits(NoteLength::tuplet(v, n).unwrap());
        let triplets = NoteValue::ALL.map(|v| tuplet(v, 3));
        assert_eq!(triplets, [false, true, true, true, true, true, true]);
        // The tuplets that fill one beat: five, six and seven 16ths, and nine 32nds.
        use NoteValue::{Eighth, Quarter, Sixteenth, ThirtySecond};
        for number in [5, 6, 7] {
            assert!(tuplet(Sixteenth, number));
            assert!(!tuplet(Eighth, number) && !tuplet(Quarter, number));
        }
        assert!(tuplet(ThirtySecond, 9));
        for number in [2, 4, 8] {
            assert!(NoteValue::ALL.into_iter().all(|v| !tuplet(v, number)));
        }

        // In 6/8: two and four eighths, and five and seven 16ths.
        let fits = |v, n| {
            NoteLength::tuplet(v, n)
                .unwrap()
                .fits(BeatUnit::DottedQuarter)
        };
        assert!(fits(Eighth, 2) && fits(Eighth, 4));
        assert!(!fits(Quarter, 2) && !fits(Sixteenth, 4));
        assert!(fits(Sixteenth, 5) && fits(Sixteenth, 7));
        assert!(!fits(Sixteenth, 6) && !fits(Sixteenth, 8) && !fits(ThirtySecond, 9));
    }

    #[test]
    fn a_tuplet_other_than_a_triplet_fills_one_beat() {
        let quintuplet = NoteLength::tuplet(NoteValue::Sixteenth, 5).unwrap();
        assert_eq!(quintuplet.in_beats(BeatUnit::Quarter) * 5, Beats::ONE);
        let in_two_two = NoteLength::tuplet(NoteValue::Eighth, 5).unwrap();
        assert!(in_two_two.fits(BeatUnit::Half));
        assert!(!quintuplet.fits(BeatUnit::Half));
        assert_eq!(in_two_two.in_beats(BeatUnit::Half) * 5, Beats::ONE);
        let duplet = NoteLength::tuplet(NoteValue::Quarter, 2).unwrap();
        assert!(duplet.fits(BeatUnit::DottedHalf));
        assert_eq!(duplet.in_beats(BeatUnit::DottedHalf) * 2, Beats::ONE);
    }

    #[test]
    fn notes_keep_their_written_length_whatever_the_beat() {
        let quarter = NoteLength::plain(NoteValue::Quarter);
        assert_eq!(quarter.in_beats(BeatUnit::Half) * 2, Beats::ONE);
        assert_eq!(quarter.in_beats(BeatUnit::Quarter), Beats::ONE);
        assert_eq!(quarter.in_beats(BeatUnit::Eighth), Beats::whole(2));
        assert_eq!(quarter.in_beats(BeatUnit::Sixteenth), Beats::whole(4));
        assert_eq!(quarter.in_beats(BeatUnit::DottedHalf) * 3, Beats::ONE);
        assert_eq!(
            quarter.in_beats(BeatUnit::DottedQuarter) * 3,
            Beats::whole(2)
        );
        assert_eq!(
            quarter.in_beats(BeatUnit::DottedEighth) * 3,
            Beats::whole(4)
        );
    }

    #[test]
    fn a_full_bar_of_six_four_or_twelve_eight_is_a_dotted_whole_note() {
        let dotted_whole = NoteLength::dotted(NoteValue::Whole);
        assert_eq!(dotted_whole.in_beats(BeatUnit::DottedHalf), Beats::whole(2));
        assert_eq!(
            dotted_whole.in_beats(BeatUnit::DottedQuarter),
            Beats::whole(4)
        );
    }

    #[test]
    fn a_32nd_triplet_lasts_its_written_length() {
        let triplet = NoteLength::tuplet(NoteValue::ThirtySecond, 3).unwrap();
        assert_eq!(triplet.in_beats(BeatUnit::Quarter) * 12, Beats::ONE);
    }

    #[test]
    fn tuplets_go_from_two_to_nine() {
        for number in [0, 1, 10] {
            assert_eq!(
                NoteLength::tuplet(NoteValue::Eighth, number),
                Err(RhythmError::NoSuchTuplet {
                    value: NoteValue::Eighth,
                    number
                })
            );
        }
    }

    #[test]
    fn a_length_remembers_how_it_was_written() {
        let dotted = NoteLength::dotted(NoteValue::Eighth);
        assert_eq!(dotted.value(), NoteValue::Eighth);
        assert!(dotted.is_dotted());
        assert_eq!(dotted.tuplet_number(), None);

        let tuplet = NoteLength::tuplet(NoteValue::Sixteenth, 5).unwrap();
        assert!(!tuplet.is_dotted());
        assert_eq!(tuplet.tuplet_number(), Some(5));
    }
}
