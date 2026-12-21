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
    /// The top number must be 1 to 32, and the bottom number 2, 4, 8 or 16.
    NoSuchTimeSignature {
        /// The top number.
        top: u8,
        /// The bottom number.
        bottom: u8,
    },
    /// Both sides of a polyrhythm must be 1 to 16.
    NoSuchPolyrhythm {
        /// The first number.
        main: u8,
        /// The second number.
        secondary: u8,
    },
    /// A subdivision must last exactly one beat.
    DoesNotFillOneBeat,
}

impl fmt::Display for RhythmError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::CannotDot(value) => write!(f, "a {value} note cannot be dotted"),
            Self::NoSuchTuplet { value, number } => {
                write!(f, "a {value} note cannot be in a tuplet of {number}")
            }
            Self::EmptyPattern => write!(f, "a pattern needs at least one note"),
            Self::NoSuchTimeSignature { top, bottom } => {
                write!(f, "{top}/{bottom} is not a supported time signature")
            }
            Self::NoSuchPolyrhythm { main, secondary } => {
                write!(f, "{main}:{secondary} is not a supported polyrhythm")
            }
            Self::DoesNotFillOneBeat => write!(f, "a subdivision must fill exactly one beat"),
        }
    }
}

impl Error for RhythmError {}
