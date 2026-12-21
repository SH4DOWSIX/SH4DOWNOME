use crate::beats::{BeatUnit, Beats};
use crate::error::RhythmError;
use crate::note::NoteLength;

/// How a written note is played.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Stroke {
    /// A normal click.
    Normal,
    /// An accented click.
    Accent,
    /// Silence.
    Rest,
}

/// One note or rest in a pattern.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Note {
    /// How long it lasts.
    pub length: NoteLength,
    /// How it is played.
    pub stroke: Stroke,
}

/// A rhythm: one or more notes and rests, played in order.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct Pattern {
    notes: Vec<Note>,
}

impl Pattern {
    /// A pattern of these notes. It must have at least one.
    pub fn new(notes: Vec<Note>) -> Result<Self, RhythmError> {
        if notes.is_empty() {
            return Err(RhythmError::EmptyPattern);
        }
        Ok(Self { notes })
    }

    /// The notes and rests, in order.
    pub fn notes(&self) -> &[Note] {
        &self.notes
    }

    /// How long the whole pattern lasts.
    pub fn length(&self, unit: BeatUnit) -> Beats {
        self.notes.iter().map(|n| n.length.in_beats(unit)).sum()
    }

    /// Each note with the exact position where it starts.
    pub fn placed_notes(&self, unit: BeatUnit) -> impl Iterator<Item = (Beats, Note)> + '_ {
        self.notes.iter().scan(Beats::ZERO, move |next, &note| {
            let start = *next;
            *next = start + note.length.in_beats(unit);
            Some((start, note))
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::note::NoteValue;

    fn note(length: NoteLength, stroke: Stroke) -> Note {
        Note { length, stroke }
    }

    #[test]
    fn an_empty_pattern_is_refused() {
        assert_eq!(Pattern::new(vec![]), Err(RhythmError::EmptyPattern));
    }

    #[test]
    fn notes_and_rests_follow_each_other_exactly() {
        let dotted_eighth = NoteLength::dotted(NoteValue::Eighth).unwrap();
        let sixteenth = NoteLength::plain(NoteValue::Sixteenth);
        let quintuplet = NoteLength::tuplet(NoteValue::Sixteenth, 5).unwrap();
        let pattern = Pattern::new(vec![
            note(dotted_eighth, Stroke::Accent),
            note(sixteenth, Stroke::Rest),
            note(quintuplet, Stroke::Normal),
            note(quintuplet, Stroke::Normal),
        ])
        .unwrap();

        let placed: Vec<_> = pattern
            .placed_notes(BeatUnit::Quarter)
            .map(|(start, note)| (start, note.stroke))
            .collect();
        let quarter_beat = Beats::ONE.divided_by(4).unwrap();
        let fifth = Beats::ONE.divided_by(5).unwrap();
        assert_eq!(
            placed,
            [
                (Beats::ZERO, Stroke::Accent),
                (quarter_beat * 3, Stroke::Rest),
                (Beats::ONE, Stroke::Normal),
                (Beats::ONE + fifth, Stroke::Normal),
            ]
        );
        assert_eq!(pattern.length(BeatUnit::Quarter), Beats::ONE + fifth * 2);
    }

    #[test]
    fn the_same_notes_are_shorter_against_a_dotted_beat() {
        let eighth = note(NoteLength::plain(NoteValue::Eighth), Stroke::Normal);
        let pattern = Pattern::new(vec![eighth; 6]).unwrap();
        assert_eq!(pattern.length(BeatUnit::Quarter), Beats::whole(3));
        assert_eq!(pattern.length(BeatUnit::DottedQuarter), Beats::whole(2));
    }
}
