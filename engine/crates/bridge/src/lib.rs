//! Lets the Flutter interface use the engine: commands in, beats and status out.
//!
//! Run `cargo xtask bridge` after changing [`api`], to write the Dart side again.

#![warn(missing_docs)]
#![warn(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

pub mod api;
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
mod playback;

pub use playback::Playback;
