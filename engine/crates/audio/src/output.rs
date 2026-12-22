use std::error::Error;
use std::fmt;
use std::time::Instant;

use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
use cpal::{ErrorKind, OutputCallbackInfo, Stream, StreamConfig};
use sh4downome_core::SampleRate;

use crate::renderer::later;
use crate::sounds::SoundError;
use crate::supervisor::{Alarm, LentRenderer, Output, OutputDevice};

/// Why there is no sound.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum OutputError {
    /// Nothing that can play sound is connected or switched on.
    NoDevice,
    /// The sound card refused, in its own words.
    Refused(String),
    /// The system would not give the engine a thread to run on.
    NoThread,
    /// The click sounds do not work with this sound card.
    Sounds(SoundError),
}

impl fmt::Display for OutputError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NoDevice => write!(f, "no speakers or headphones were found"),
            Self::Refused(reason) => write!(f, "the sound card could not be used: {reason}"),
            Self::NoThread => write!(f, "the system is out of resources"),
            Self::Sounds(error) => write!(f, "the clicks could not be prepared: {error}"),
        }
    }
}

impl Error for OutputError {}

impl From<cpal::Error> for OutputError {
    fn from(error: cpal::Error) -> Self {
        match error.kind() {
            ErrorKind::DeviceNotAvailable => Self::NoDevice,
            _ => Self::Refused(error.to_string()),
        }
    }
}

impl From<SoundError> for OutputError {
    fn from(error: SoundError) -> Self {
        Self::Sounds(error)
    }
}

/// Plays on whichever device the system uses by default.
pub struct SystemOutput;

pub struct SystemDevice {
    device: cpal::Device,
    config: StreamConfig,
    sample_rate: SampleRate,
}

impl Output for SystemOutput {
    type Device = SystemDevice;

    fn find_device(&mut self) -> Result<SystemDevice, OutputError> {
        let device = cpal::default_host()
            .default_output_device()
            .ok_or(OutputError::NoDevice)?;
        // The device's own sample rate, so the system does not convert the sound again.
        let config = device.default_output_config()?.config();
        let hz = config.sample_rate;
        let sample_rate =
            SampleRate::new(hz).map_err(|_| SoundError::UnsupportedSampleRate { hz })?;
        Ok(SystemDevice {
            device,
            config,
            sample_rate,
        })
    }
}

impl OutputDevice for SystemDevice {
    type Stream = Stream;

    fn name(&self) -> String {
        self.device.to_string()
    }

    fn sample_rate(&self) -> SampleRate {
        self.sample_rate
    }

    fn play(&self, mut renderer: LentRenderer, alarm: Alarm) -> Result<Stream, OutputError> {
        let channels = usize::from(self.config.channels);
        let checkup = renderer.checkup();
        let stream = self.device.build_output_stream(
            self.config,
            move |buffer: &mut [f32], info: &OutputCallbackInfo| {
                renderer.fill(buffer, channels, first_heard_at(info));
            },
            move |error| {
                if matches!(error.kind(), ErrorKind::Xrun) {
                    checkup.count_dropout();
                } else if needs_new_stream(error.kind()) {
                    alarm.raise();
                }
            },
            None,
        )?;
        stream.play()?;
        Ok(stream)
    }
}

/// Everything else, such as a new default device or one that was unplugged, ends the stream.
const fn needs_new_stream(error: ErrorKind) -> bool {
    !matches!(
        error,
        ErrorKind::DeviceChanged | ErrorKind::RealtimeDenied | ErrorKind::Xrun
    )
}

/// The sound card reports times on its own clock, so only the delay is taken from it.
fn first_heard_at(info: &OutputCallbackInfo) -> Instant {
    let times = info.timestamp();
    let delay = times.playback.saturating_duration_since(times.callback);
    later(Instant::now(), delay)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// On Android, AAudio reports a stream it disconnected, as when headphones are plugged in,
    /// in this way. The new stream plays on the new output, in time.
    #[test]
    fn a_lost_device_needs_a_new_stream() {
        assert!(needs_new_stream(ErrorKind::DeviceNotAvailable));
    }

    #[test]
    fn a_late_buffer_keeps_the_stream() {
        assert!(!needs_new_stream(ErrorKind::Xrun));
    }
}
