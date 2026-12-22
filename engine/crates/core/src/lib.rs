//! Works out where every click goes. Knows nothing about audio, files or the interface.

#![forbid(unsafe_code)]
#![warn(missing_docs)]
#![warn(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

mod bar;
mod bar_queue;
mod beats;
mod error;
mod meter;
mod note;
mod old_beats;
mod pattern;
mod polyrhythm;
mod practice;
mod subdivision;
mod timeline;
mod transport;

pub use bar::{BarPlan, PlannedNote, Rhythm};
pub use beats::{BeatUnit, Beats};
pub use error::RhythmError;
pub use meter::{Accents, TimeSignature};
pub use note::{NoteLength, NoteValue};
pub use old_beats::{ConvertedBar, convert_old_beats};
pub use pattern::{Note, Pattern, Stroke};
pub use polyrhythm::{Polyrhythm, PolyrhythmSpan};
pub use practice::{Practice, SpeedTrainer};
pub use subdivision::{BuiltInSubdivision, SubdivisionGroup, built_in_subdivisions};
pub use timeline::{SamplePosition, SampleRate, Tempo, Timeline};
pub use transport::{Place, PlayedNote, Transport, TransportEvent};
