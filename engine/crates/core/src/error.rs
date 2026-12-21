use std::error::Error;
use std::fmt;

use crate::note::NoteValue;

/// Why a rhythm was rejected.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RhythmError {
    /// This note value cannot be dotted.
    CannotDot(NoteValue),
    /// This note value has no tuplet with this number.
    NoSuchTuplet {
        /// The written note.
        value: NoteValue,
        /// The number over the bracket.
        number: u8,
    },
    /// A pattern needs at least one note.
    EmptyPattern,
}

impl fmt::Display for RhythmError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::CannotDot(value) => write!(f, "a {value} note cannot be dotted"),
            Self::NoSuchTuplet { value, number } => {
                write!(f, "a {value} note cannot be in a tuplet of {number}")
            }
            Self::EmptyPattern => write!(f, "a pattern needs at least one note"),
        }
    }
}

impl Error for RhythmError {}
