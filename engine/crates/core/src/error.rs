use std::error::Error;
use std::fmt;

use crate::beats::BeatUnit;
use crate::note::NoteValue;

/// Why a rhythm was rejected.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RhythmError {
    /// A note is not written this way with this beat, such as a 128th note or a quarter-note
    /// quintuplet. See [`crate::NoteLength::fits`].
    NotWrittenWithBeat(BeatUnit),
    /// Tuplets go from 2 to 9.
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
    /// Tempo must be 1 to 300 BPM.
    NoSuchTempo {
        /// Beats per minute.
        bpm: u16,
    },
    /// The sample rate must be above zero.
    NoSampleRate,
}

impl fmt::Display for RhythmError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NotWrittenWithBeat(unit) => {
                write!(
                    f,
                    "a note is not written this way with a beat of a {unit} note"
                )
            }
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
            Self::NoSuchTempo { bpm } => write!(f, "{bpm} BPM is not between 1 and 300"),
            Self::NoSampleRate => write!(f, "the sample rate must be above zero"),
        }
    }
}

impl Error for RhythmError {}
