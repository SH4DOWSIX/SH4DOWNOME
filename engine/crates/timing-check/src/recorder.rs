//! Records what Windows sends to the speakers, before it leaves the computer.

use std::error::Error;
use std::sync::mpsc::{self, Receiver, RecvTimeoutError};
use std::time::Duration;

use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
use cpal::{BufferSize, ErrorKind, InputCallbackInfo, Stream, StreamInstant};
use sh4downome_core::SampleRate;

/// Room for this much sound, so that a busy computer does not interrupt the recording.
const BUFFER_SECONDS: u32 = 1;
/// Sound arrives all the time while anything plays, even if that is silence.
const NOTHING_FOR: Duration = Duration::from_secs(5);
/// The times Windows gives wobble by a few milliseconds, which only averages out in a long recording.
const CLOCK_KNOWN_AFTER: Duration = Duration::from_mins(10);

enum News {
    Sound {
        samples: Vec<f32>,
        /// When the first sample was sent to the speakers, on the computer's own clock.
        sent_at: StreamInstant,
    },
    Interrupted,
    Ended(String),
}

/// Records everything the default device plays, whichever program it comes from.
pub struct Recorder {
    news: Receiver<News>,
    pub device: String,
    pub sample_rate: SampleRate,
    /// Samples received so far.
    length: u64,
    /// The first sample's time, and when the next one is due.
    clock: Option<Clock>,
    interruptions: Vec<u64>,
    _stream: Stream,
}

#[derive(Clone, Copy)]
struct Clock {
    began: StreamInstant,
    ended: StreamInstant,
}

impl Recorder {
    pub fn start() -> Result<Self, Box<dyn Error>> {
        let device = cpal::default_host()
            .default_output_device()
            .ok_or("No speakers or headphones were found")?;
        let mut config = device.default_output_config()?.config();
        let sample_rate = SampleRate::new(config.sample_rate)?;
        config.buffer_size = BufferSize::Fixed(config.sample_rate * BUFFER_SECONDS);
        let channels = usize::from(config.channels);

        let (sound, news) = mpsc::channel();
        let problems = sound.clone();
        // On Windows, recording from a device that plays gives what is sent to it.
        let stream = device.build_input_stream(
            config,
            move |recorded: &[f32], info: &InputCallbackInfo| {
                // Clicks are the same on both sides, so the first channel is enough.
                let samples = recorded.iter().copied().step_by(channels).collect();
                let sent_at = info.timestamp().capture;
                let _ = sound.send(News::Sound { samples, sent_at });
            },
            move |error| {
                let _ = match error.kind() {
                    ErrorKind::Xrun => problems.send(News::Interrupted),
                    ErrorKind::RealtimeDenied => Ok(()),
                    _ => problems.send(News::Ended(error.to_string())),
                };
            },
            None,
        )?;
        stream.play()?;
        Ok(Self {
            news,
            device: device.to_string(),
            sample_rate,
            length: 0,
            clock: None,
            interruptions: Vec::new(),
            _stream: stream,
        })
    }

    /// Waits for the next part of the recording. Fails if the device is gone or falls silent.
    pub fn next_part(&mut self) -> Result<Vec<f32>, Box<dyn Error>> {
        loop {
            match self.news.recv_timeout(NOTHING_FOR) {
                Ok(News::Sound { samples, sent_at }) => {
                    self.follow_clock(samples.len(), sent_at);
                    self.length += samples.len() as u64;
                    return Ok(samples);
                }
                Ok(News::Interrupted) => self.note_interruption(),
                Ok(News::Ended(problem)) => {
                    return Err(format!("The recording ended early: {problem}").into());
                }
                Err(RecvTimeoutError::Timeout) => return Err("Nothing is playing".into()),
                Err(RecvTimeoutError::Disconnected) => return Err("The recording ended".into()),
            }
        }
    }

    /// The samples where something is missing from the recording.
    pub fn interruptions(&self) -> &[u64] {
        &self.interruptions
    }

    /// How much faster the sound card runs than the computer's clock, in parts per million.
    ///
    /// This moves every click by the same share, so it is not an error in the timing. Clicks are
    /// counted in the sound card's own samples, so it does not affect the measurement either.
    /// `None` if the recording is too short to tell.
    pub fn sound_card_ppm(&self) -> Option<f64> {
        let clock = self.clock?;
        let elapsed = clock.ended.saturating_duration_since(clock.began);
        let recorded = self.length as f64 / f64::from(self.sample_rate.hz());
        (elapsed >= CLOCK_KNOWN_AFTER)
            .then(|| (recorded / elapsed.as_secs_f64() - 1.0) * 1_000_000.0)
    }

    fn follow_clock(&mut self, samples: usize, sent_at: StreamInstant) {
        let length = Duration::from_secs_f64(samples as f64 / f64::from(self.sample_rate.hz()));
        let clock = self.clock.get_or_insert(Clock {
            began: sent_at,
            ended: sent_at,
        });
        // Sound goes missing in whole parts like this one. Anything less is the times wobbling.
        let hole = sent_at.saturating_duration_since(clock.ended) > length / 2;
        clock.ended = sent_at + length;
        if hole {
            self.note_interruption();
        }
    }

    /// Windows and the clock can both notice the same one.
    fn note_interruption(&mut self) {
        if self.interruptions.last() != Some(&self.length) {
            self.interruptions.push(self.length);
        }
    }
}
