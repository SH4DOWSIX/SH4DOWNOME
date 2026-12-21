use std::time::Instant;

use sh4downome_core::{SampleRate, TransportEvent};

use crate::controls::{HeardEvent, PlayerEvent};
use crate::mixer::{Mixer, MixerEvent, OutputPosition};
use crate::queue::Sender;
use crate::renderer::{duration_of, later};

/// Tells the interface what happens. Runs on the audio thread.
#[derive(Debug)]
pub struct Reports {
    events: Sender<PlayerEvent>,
    /// The end of playback, if there was no room to report it yet. The interface has to know that
    /// playback stopped, however long it was away.
    late_end: Option<PlayerEvent>,
}

/// Ties the mixer's samples to moments in time.
#[derive(Clone, Copy, Debug)]
pub struct Block {
    begins: OutputPosition,
    heard_at: Instant,
    sample_rate: SampleRate,
}

impl Block {
    /// For the mixer's next samples, the first of which can be heard at this moment.
    pub const fn new(mixer: &Mixer, heard_at: Instant) -> Self {
        Self {
            begins: mixer.position(),
            heard_at,
            sample_rate: mixer.sample_rate(),
        }
    }
}

impl Reports {
    pub const fn new(events: Sender<PlayerEvent>) -> Self {
        Self {
            events,
            late_end: None,
        }
    }

    pub fn send(&mut self, MixerEvent { event, heard_at }: MixerEvent, block: Block) {
        let samples = heard_at.0.saturating_sub(block.begins.0);
        let heard = PlayerEvent::Heard(HeardEvent {
            event,
            heard_at: later(block.heard_at, duration_of(samples, block.sample_rate)),
        });
        match event {
            TransportEvent::TimerEnded(_) => self.send_end(heard),
            TransportEvent::Note(_) | TransportEvent::TimerSet(_) => {
                // Lost if nobody has been listening for a long time.
                let _ = self.events.push(heard);
            }
        }
    }

    pub fn send_end(&mut self, end: PlayerEvent) {
        self.late_end = self.events.push(end).err();
    }

    pub fn send_late_end(&mut self) {
        if let Some(end) = self.late_end.take() {
            self.send_end(end);
        }
    }

    /// For when playback starts again, or was stopped anyway.
    pub fn forget_late_end(&mut self) {
        self.late_end = None;
    }
}
