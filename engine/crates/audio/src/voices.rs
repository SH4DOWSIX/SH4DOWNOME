use crate::sounds::{ClickSounds, SoundSet};

/// The clicks that can be heard right now. Clicks overlap when they follow each other quickly.
#[derive(Debug)]
pub struct Voices {
    /// Oldest first. Has room for [`Voices::MOST`], so adding one never allocates memory.
    playing: Vec<Voice>,
}

#[derive(Clone, Copy, Debug)]
struct Voice {
    set: SoundSet,
    accented: bool,
    /// The next sample of the recording to play.
    next: usize,
}

impl Voices {
    /// More than can ever overlap: at most 150 clicks a second, a 16:15 polyrhythm on every beat
    /// at 300 BPM, and no sound lasts 0.4 seconds.
    pub const MOST: usize = 64;

    pub fn new() -> Self {
        Self {
            playing: Vec::with_capacity(Self::MOST),
        }
    }

    pub fn is_silent(&self) -> bool {
        self.playing.is_empty()
    }

    pub fn silence(&mut self) {
        self.playing.clear();
    }

    /// Starts a click with the next sample.
    pub fn start(&mut self, set: SoundSet, accented: bool) {
        if self.playing.len() >= Self::MOST {
            // Never expected. The oldest is the quietest, and memory must not be allocated here.
            self.playing.remove(0);
        }
        self.playing.push(Voice {
            set,
            accented,
            next: 0,
        });
    }

    /// The next sample of every click, added together.
    pub fn next_sample(&mut self, sounds: &ClickSounds) -> f32 {
        let mut sum = 0.0;
        self.playing.retain_mut(|voice| {
            let sound = if voice.accented {
                sounds.accent(voice.set)
            } else {
                sounds.normal(voice.set)
            };
            let Some(sample) = sound.get(voice.next) else {
                return false;
            };
            sum += sample;
            voice.next += 1;
            true
        });
        sum
    }
}
