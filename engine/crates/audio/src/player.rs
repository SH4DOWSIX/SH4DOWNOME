use std::fmt;

use cpal::Stream;
use sh4downome_core::{BarPlan, SampleRate, Tempo};

use crate::controls::{Command, Controls, HeardEvent};
use crate::fade::Volume;
use crate::mixer::Mixer;
use crate::output::{OutputDevice, OutputError};
use crate::sounds::{ClickSounds, SoundSet};

/// Plays through the speakers or headphones. Dropping it ends the sound.
pub struct Player {
    controls: Controls,
    sample_rate: SampleRate,
    _stream: Stream,
}

impl Player {
    /// Opens the default sound device. Silent until it is sent [`Command::Start`].
    ///
    /// This loads every sound, which takes a moment.
    pub fn open(
        sound_set: SoundSet,
        volume: Volume,
        bar: BarPlan,
        tempo: Tempo,
    ) -> Result<Self, OutputError> {
        let device = OutputDevice::system_default()?;
        let sounds = ClickSounds::load(device.sample_rate())?;
        let mixer = Mixer::new(sounds, sound_set, volume, bar, tempo);
        let (controls, renderer) = Controls::connect(mixer);
        Ok(Self {
            controls,
            sample_rate: device.sample_rate(),
            _stream: device.play(renderer)?,
        })
    }

    /// See [`Controls::send`].
    pub fn send(&mut self, command: Command) {
        self.controls.send(command);
    }

    /// See [`Controls::next_event`].
    pub fn next_event(&mut self) -> Option<HeardEvent> {
        self.controls.next_event()
    }

    /// The sample rate of the sound device.
    pub const fn sample_rate(&self) -> SampleRate {
        self.sample_rate
    }
}

impl fmt::Debug for Player {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("Player")
            .field("controls", &self.controls)
            .field("sample_rate", &self.sample_rate)
            .finish_non_exhaustive()
    }
}
