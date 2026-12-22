//! Turns clicks into sound: loads the click sounds, mixes them and fills the sound card's buffer.

#![warn(missing_docs)]
#![warn(clippy::expect_used, clippy::panic, clippy::unwrap_used)]

mod checkup;
mod controls;
mod fade;
mod limiter;
mod mixer;
mod output;
mod player;
mod queue;
mod renderer;
mod reports;
mod resample;
mod sounds;
mod supervisor;
mod voices;
mod wav;

pub use checkup::{Checkup, CheckupReport, MOST_OF_CALLBACK_TIME};
pub use controls::{Command, Controls, HeardEvent, PlayerEvent};
pub use fade::Volume;
pub use mixer::{Mixer, MixerEvent, OutputPosition};
pub use output::OutputError;
pub use player::Player;
pub use renderer::Renderer;
pub use sounds::{ClickSounds, SoundError, SoundSet};
pub use wav::{Recording, decode as decode_wav};

use sh4downome_core::SampleRate;

const MS_PER_SECOND: u64 = 1_000;

/// How many samples this lasts, at least one.
fn samples_in_ms(ms: u32, sample_rate: SampleRate) -> usize {
    (u64::from(ms) * u64::from(sample_rate.hz()) / MS_PER_SECOND).max(1) as usize
}
