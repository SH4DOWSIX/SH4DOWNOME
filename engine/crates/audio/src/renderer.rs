use std::mem;
use std::time::{Duration, Instant};

use sh4downome_core::{BarPlan, SampleRate, TransportEvent};

use crate::controls::{Command, HeardEvent};
use crate::mixer::{Mixer, MixerEvent};
use crate::queue::{Receiver, Sender};

/// Fills the sound card's buffer, and is controlled through [`Controls`](crate::Controls).
///
/// Runs on the audio thread. Nothing here waits, allocates or frees memory once it is built.
#[derive(Debug)]
pub struct Renderer {
    mixer: Mixer,
    commands: Receiver<Command>,
    events: Sender<HeardEvent>,
    finished_bars: Sender<BarPlan>,
    /// The end of the timer, if there was no room to report it yet.
    unreported_end: Option<HeardEvent>,
}

impl Renderer {
    /// The most sound made in one go. Commands are looked at in between.
    const BLOCK: usize = 512;
    /// Keeps commands from taking up the time meant for making sound. The rest wait for the next
    /// block.
    const COMMANDS_PER_BLOCK: usize = 64;
    /// Clicks go to the front left and right speakers. Others, if there are any, stay silent.
    const SPEAKERS: usize = 2;

    pub(crate) const fn new(
        mixer: Mixer,
        commands: Receiver<Command>,
        events: Sender<HeardEvent>,
        finished_bars: Sender<BarPlan>,
    ) -> Self {
        Self {
            mixer,
            commands,
            events,
            finished_bars,
            unreported_end: None,
        }
    }

    /// Fills the sound card's buffer, which has one sample for each channel in turn.
    ///
    /// `heard_at` is when the first sample leaves the sound card.
    pub fn fill(&mut self, buffer: &mut [f32], channels: usize, mut heard_at: Instant) {
        let channels = channels.max(1);
        let mut mono = [0.0; Self::BLOCK];
        for part in buffer.chunks_mut(Self::BLOCK * channels) {
            let sound = &mut mono[..part.len() / channels];
            self.render(sound, heard_at);
            for (frame, &sample) in part.chunks_exact_mut(channels).zip(&*sound) {
                frame.fill(0.0);
                for speaker in frame.iter_mut().take(Self::SPEAKERS) {
                    *speaker = sample;
                }
            }
            let length = duration_of(sound.len() as u64, self.mixer.sample_rate());
            heard_at = later(heard_at, length);
        }
    }

    fn render(&mut self, sound: &mut [f32], heard_at: Instant) {
        self.follow_commands();
        self.report_late_end();

        let begins_at = self.mixer.position().0;
        let sample_rate = self.mixer.sample_rate();
        let Self {
            mixer,
            events,
            unreported_end,
            ..
        } = self;
        mixer.render(
            sound,
            |MixerEvent {
                 event,
                 heard_at: at,
             }| {
                let after = duration_of(at.0.saturating_sub(begins_at), sample_rate);
                let heard = HeardEvent {
                    event,
                    heard_at: later(heard_at, after),
                };
                let is_end = matches!(event, TransportEvent::TimerEnded(_));
                if events.push(heard).is_err() && is_end {
                    *unreported_end = Some(heard);
                }
            },
        );
    }

    fn follow_commands(&mut self) {
        for _ in 0..Self::COMMANDS_PER_BLOCK {
            let Some(command) = self.commands.pop() else {
                return;
            };
            let finished_bar = self.follow(command);
            if let Some(Err(bar)) = finished_bar.map(|bar| self.finished_bars.push(bar)) {
                // Never expected, because `Controls` makes room first. Freeing it here could hold
                // up the sound, so it is left in memory.
                mem::forget(bar);
            }
        }
    }

    /// Gives back a bar that is no longer needed.
    fn follow(&mut self, command: Command) -> Option<BarPlan> {
        match command {
            Command::Start(practice) => {
                self.unreported_end = None;
                self.mixer.start(practice);
            }
            Command::Stop => {
                self.unreported_end = None;
                self.mixer.stop();
            }
            Command::ChangeVolume(volume) => self.mixer.change_volume(volume),
            Command::ChangeSound(sound_set) => self.mixer.change_sound(sound_set),
            Command::ChangeTempo(tempo) => self.mixer.change_tempo(tempo),
            Command::ChangeAccents(accents) => self.mixer.change_accents(accents),
            Command::ChangeBar(bar) => return self.mixer.change_bar(bar),
            Command::ChangeSection(bar, tempo) => return self.mixer.change_section(bar, tempo),
        }
        None
    }

    /// The interface has to know that playback stopped, however long it was away.
    fn report_late_end(&mut self) {
        if let Some(end) = self.unreported_end {
            self.unreported_end = self.events.push(end).err();
        }
    }
}

/// How long this many samples last.
fn duration_of(samples: u64, sample_rate: SampleRate) -> Duration {
    const NANOS_PER_SECOND: u64 = 1_000_000_000;
    // Never more than a few seconds of samples, but a wrong time is better than a panic here.
    Duration::from_nanos(samples.saturating_mul(NANOS_PER_SECOND) / u64::from(sample_rate.hz()))
}

/// Adding to a time can panic, which the audio thread must not do.
pub fn later(time: Instant, by: Duration) -> Instant {
    time.checked_add(by).unwrap_or(time)
}
