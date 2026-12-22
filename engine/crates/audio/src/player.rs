use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc;
use std::thread::{self, JoinHandle};

use sh4downome_core::{BarPlan, SampleRate, Tempo};

use crate::checkup::Checkup;
use crate::controls::{Command, Controls, PlayerEvent};
use crate::fade::Volume;
use crate::mixer::Mixer;
use crate::output::{OutputError, SystemOutput};
use crate::sounds::{ClickSounds, SoundSet};
use crate::supervisor::{Output, OutputDevice, Supervisor};

/// Plays through the speakers or headphones. Dropping it ends the sound.
///
/// Follows the system's default device. When that changes, playback carries on in time on the new
/// one. Without any device it carries on silently.
#[derive(Debug)]
pub struct Player {
    controls: Controls,
    /// About the sound device. Everything about playback comes through `controls`.
    device_events: mpsc::Receiver<PlayerEvent>,
    closing: Arc<AtomicBool>,
    checkup: Checkup,
    /// Only empty while closing.
    supervisor: Option<JoinHandle<()>>,
}

impl Player {
    /// Silent until it is sent [`Command::Start`].
    ///
    /// This loads every sound, which takes a moment. A missing sound device is not an error here:
    /// it is reported as an event, and used as soon as it is there.
    pub fn open(
        sound_set: SoundSet,
        volume: Volume,
        bar: BarPlan,
        tempo: Tempo,
    ) -> Result<Self, OutputError> {
        // Without a device, any rate will do until there is one.
        let sample_rate = SystemOutput
            .find_device()
            .map_or(SampleRate::COMMON, |device| device.sample_rate());
        let sounds = ClickSounds::load(sample_rate)?;
        Self::play_on(
            SystemOutput,
            Mixer::new(sounds, sound_set, volume, bar, tempo),
        )
    }

    pub(crate) fn play_on(
        output: impl Output + Send + 'static,
        mixer: Mixer,
    ) -> Result<Self, OutputError> {
        let (controls, renderer) = Controls::connect(mixer);
        let checkup = renderer.checkup();
        let (events, device_events) = mpsc::channel();
        let closing = Arc::new(AtomicBool::new(false));
        let supervisor = Supervisor::new(output, events, closing.clone());
        let supervisor = thread::Builder::new()
            .name("sound device".to_owned())
            .spawn(move || supervisor.run(renderer))
            .map_err(|_| OutputError::NoThread)?;
        Ok(Self {
            controls,
            device_events,
            closing,
            checkup,
            supervisor: Some(supervisor),
        })
    }

    /// How well the sound card has been kept supplied. Stays the same from one sound card to the
    /// next.
    pub fn checkup(&self) -> Checkup {
        self.checkup.clone()
    }

    /// See [`Controls::send`].
    pub fn send(&mut self, command: Command) {
        self.controls.send(command);
    }

    /// The next event, if there is one. Call this regularly, as for [`Controls::next_event`].
    pub fn next_event(&mut self) -> Option<PlayerEvent> {
        self.device_events
            .try_recv()
            .ok()
            .or_else(|| self.controls.next_event())
    }
}

impl Drop for Player {
    fn drop(&mut self) {
        self.closing.store(true, Ordering::Release);
        if let Some(supervisor) = self.supervisor.take() {
            supervisor.thread().unpark();
            // Fails only if the thread panicked, and the sound has ended either way.
            let _ = supervisor.join();
        }
    }
}
