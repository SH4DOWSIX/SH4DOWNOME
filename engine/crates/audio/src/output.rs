use std::error::Error;
use std::fmt;
use std::time::Instant;

use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
use cpal::{OutputCallbackInfo, Stream, StreamConfig};
use sh4downome_core::SampleRate;

use crate::renderer::{Renderer, later};
use crate::sounds::SoundError;

/// Why there is no sound.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum OutputError {
    /// Nothing that can play sound is connected or switched on.
    NoDevice,
    /// The sound card refused, in its own words.
    Refused(String),
    /// The click sounds do not work with this sound card.
    Sounds(SoundError),
}

impl fmt::Display for OutputError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NoDevice => write!(f, "no speakers or headphones were found"),
            Self::Refused(reason) => write!(f, "the sound card could not be used: {reason}"),
            Self::Sounds(error) => write!(f, "the clicks could not be prepared: {error}"),
        }
    }
}

impl Error for OutputError {}

impl From<cpal::Error> for OutputError {
    fn from(error: cpal::Error) -> Self {
        Self::Refused(error.to_string())
    }
}

impl From<SoundError> for OutputError {
    fn from(error: SoundError) -> Self {
        Self::Sounds(error)
    }
}

/// The device the system plays sound on by default.
pub struct OutputDevice {
    device: cpal::Device,
    config: StreamConfig,
    sample_rate: SampleRate,
}

impl OutputDevice {
    pub fn system_default() -> Result<Self, OutputError> {
        let device = cpal::default_host()
            .default_output_device()
            .ok_or(OutputError::NoDevice)?;
        // The device's own sample rate, so the system does not convert the sound again.
        let config = device.default_output_config()?.config();
        let hz = config.sample_rate;
        let sample_rate = SampleRate::new(hz)
            .map_err(|_| OutputError::Sounds(SoundError::UnsupportedSampleRate { hz }))?;
        Ok(Self {
            device,
            config,
            sample_rate,
        })
    }

    pub const fn sample_rate(&self) -> SampleRate {
        self.sample_rate
    }

    /// Plays until the stream is dropped.
    pub fn play(&self, mut renderer: Renderer) -> Result<Stream, OutputError> {
        let channels = usize::from(self.config.channels);
        let stream = self.device.build_output_stream(
            self.config,
            move |buffer: &mut [f32], info: &OutputCallbackInfo| {
                renderer.fill(buffer, channels, first_heard_at(info));
            },
            // A lost device goes silent. Recovering from that is the next step in the plan.
            |_| {},
            None,
        )?;
        stream.play()?;
        Ok(stream)
    }
}

/// The sound card reports times on its own clock, so only the delay is taken from it.
fn first_heard_at(info: &OutputCallbackInfo) -> Instant {
    let times = info.timestamp();
    let delay = times.playback.saturating_duration_since(times.callback);
    later(Instant::now(), delay)
}
