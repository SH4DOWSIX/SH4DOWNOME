//! Lets the Flutter interface use the engine: commands in, beats and status out.
//!
//! Run `cargo xtask bridge` after changing [`api`] or [`section`], to write the Dart side again.

#![warn(missing_docs)]
#![warn(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

#[cfg(target_os = "android")]
mod android;
pub mod api;
mod beat_window;
#[allow(
    missing_docs,
    unsafe_code,
    clippy::all,
    clippy::expect_used,
    clippy::panic,
    clippy::undocumented_unsafe_blocks,
    clippy::unwrap_used,
    reason = "written by flutter_rust_bridge"
)]
#[rustfmt::skip]
mod frb_generated;
mod message;
mod news;
mod playback;
pub mod section;

pub use news::News;
pub use playback::Playback;
