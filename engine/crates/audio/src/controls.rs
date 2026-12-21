use std::collections::VecDeque;
use std::time::Instant;

use sh4downome_core::{Accents, BarPlan, Practice, Tempo, TransportEvent};

use crate::fade::Volume;
use crate::mixer::Mixer;
use crate::output::OutputError;
use crate::queue::{Receiver, Sender, queue};
use crate::renderer::Renderer;
use crate::sounds::SoundSet;

/// Something for the audio thread to do. Each one does what the [`Mixer`] method of the same name
/// does.
#[allow(missing_docs, reason = "described by the mixer")]
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Command {
    Start(Practice),
    Stop,
    ChangePractice(Practice),
    ChangeVolume(Volume),
    ChangeSound(SoundSet),
    TrySound(SoundSet),
    ChangeTempo(Tempo),
    ChangeAccents(Accents),
    ChangeBar(BarPlan),
    ChangeSection(BarPlan, Tempo),
}

/// A transport event, and when it can be heard.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct HeardEvent {
    /// What happens.
    pub event: TransportEvent,
    /// When it leaves the sound card. Reported in advance, so this is usually still to come.
    pub heard_at: Instant,
}

/// Something the interface should know about.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum PlayerEvent {
    /// Playback reached a note or rest, or the end of the timer.
    Heard(HeardEvent),
    /// Playback stopped, because the computer was asleep.
    StoppedBySleep,
    /// Sound now comes from this device. Playback that was going on carries on in time.
    PlayingOn {
        /// Its name, as the system shows it.
        device: String,
    },
    /// There is no sound. Playback carries on silently, and is heard again once a device works.
    NoSound(OutputError),
}

/// How many commands the audio thread can be behind before more have to wait here.
const COMMANDS: usize = 256;
/// The audio thread holds one bar for each command it was sent, and one it is replacing. Bars are
/// collected before each command is sent, so twice as many places can never run out.
const FINISHED_BARS: usize = 2 * COMMANDS;
/// Half a minute of the densest rhythm, in case the interface is held up.
const EVENTS: usize = 4_096;

/// Controls a [`Renderer`] on the audio thread. Neither ever waits for the other.
#[derive(Debug)]
pub struct Controls {
    commands: Sender<Command>,
    /// Commands that did not fit in the queue yet.
    waiting: VecDeque<Command>,
    events: Receiver<PlayerEvent>,
    finished_bars: Receiver<BarPlan>,
}

impl Controls {
    /// Splits playback into the part that controls it and the part that runs on the audio thread.
    pub fn connect(mixer: Mixer) -> (Self, Renderer) {
        let (commands, commands_out) = queue(COMMANDS);
        let (events_in, events) = queue(EVENTS);
        let (finished_bars_in, finished_bars) = queue(FINISHED_BARS);
        let controls = Self {
            commands,
            waiting: VecDeque::new(),
            events,
            finished_bars,
        };
        let renderer = Renderer::new(mixer, commands_out, events_in, finished_bars_in);
        (controls, renderer)
    }

    /// Has the audio thread do this from the next block of sound on. Commands stay in order.
    pub fn send(&mut self, command: Command) {
        self.waiting.push_back(command);
        self.send_waiting();
    }

    /// The next event, if there is one. Call this regularly, because it also sends commands that
    /// had to wait.
    ///
    /// If it is not called for a long time, the events after the first few thousand are lost, but
    /// never the end of the timer.
    pub fn next_event(&mut self) -> Option<PlayerEvent> {
        self.send_waiting();
        self.events.pop()
    }

    fn send_waiting(&mut self) {
        self.free_finished_bars();
        while let Some(command) = self.waiting.pop_front() {
            if let Err(refused) = self.commands.push(command) {
                self.waiting.push_front(refused);
                return;
            }
            self.free_finished_bars();
        }
    }

    /// Frees bars here, because the audio thread must not.
    fn free_finished_bars(&mut self) {
        while self.finished_bars.pop().is_some() {}
    }
}
