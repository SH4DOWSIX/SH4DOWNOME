//! Works out where every click goes. Knows nothing about audio, files or the interface.

#![forbid(unsafe_code)]
#![warn(missing_docs)]
#![warn(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

mod bar;
mod beats;
mod error;
mod meter;
mod note;
mod pattern;
mod polyrhythm;
mod subdivision;
mod timeline;

pub use bar::{BarPlan, PlannedNote, Rhythm};
pub use beats::{BeatUnit, Beats};
pub use error::RhythmError;
pub use meter::{Accents, TimeSignature};
pub use note::{NoteLength, NoteValue};
pub use pattern::{Note, Pattern, Stroke};
pub use polyrhythm::{Polyrhythm, PolyrhythmSpan};
pub use subdivision::{BuiltInSubdivision, SubdivisionGroup, built_in_subdivisions};
pub use timeline::{SamplePosition, SampleRate, Tempo, Timeline};
