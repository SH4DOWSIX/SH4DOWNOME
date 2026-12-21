//! Works out where every click goes. Knows nothing about audio, files or the interface.

#![forbid(unsafe_code)]
#![warn(missing_docs)]
#![warn(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

mod beats;
mod error;
mod note;
mod pattern;

pub use beats::{BeatUnit, Beats};
pub use error::RhythmError;
pub use note::{NoteLength, NoteValue};
pub use pattern::{Note, Pattern, Stroke};
