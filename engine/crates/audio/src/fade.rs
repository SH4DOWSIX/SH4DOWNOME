//! Loudness that glides instead of jumping. A jump would be heard as a pop.

use sh4downome_core::SampleRate;

use crate::samples_in_ms;

/// How loud the clicks are, from silent to full.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub struct Volume {
    percent: u8,
}

impl Volume {
    /// The recordings at their own level.
    pub const FULL: Self = Self { percent: 100 };

    /// A volume from 0 to 100. Anything higher counts as 100.
    pub const fn from_percent(percent: u8) -> Self {
        if percent > Self::FULL.percent {
            Self::FULL
        } else {
            Self { percent }
        }
    }

    fn gain(self) -> f32 {
        f32::from(self.percent) / f32::from(Self::FULL.percent)
    }
}

/// Follows the chosen volume at a steady speed.
#[derive(Debug)]
pub struct VolumeGlide {
    gain: f32,
    target: f32,
    step: f32,
}

impl VolumeGlide {
    /// How long it takes to go from silent to full.
    const FULL_RANGE_MS: u32 = 20;

    pub fn new(volume: Volume, sample_rate: SampleRate) -> Self {
        Self {
            gain: volume.gain(),
            target: volume.gain(),
            step: Self::step(sample_rate),
        }
    }

    /// Goes on at another sample rate. Only for when nothing can be heard.
    pub fn change_sample_rate(&mut self, sample_rate: SampleRate) {
        self.step = Self::step(sample_rate);
    }

    fn step(sample_rate: SampleRate) -> f32 {
        1.0 / samples_in_ms(Self::FULL_RANGE_MS, sample_rate) as f32
    }

    /// Goes straight to the chosen volume. Only for when nothing can be heard.
    pub fn arrive(&mut self) {
        self.gain = self.target;
    }

    pub fn change(&mut self, volume: Volume) {
        self.target = volume.gain();
    }

    /// What to multiply the next sample by.
    pub fn next_gain(&mut self) -> f32 {
        self.gain = if self.gain < self.target {
            (self.gain + self.step).min(self.target)
        } else {
            (self.gain - self.step).max(self.target)
        };
        self.gain
    }
}

/// Fades to silence once.
#[derive(Debug)]
pub struct StopFade {
    samples_left: usize,
    length: usize,
}

impl StopFade {
    const STOP_FADE_MS: u32 = 5;

    pub fn new(sample_rate: SampleRate) -> Self {
        let length = samples_in_ms(Self::STOP_FADE_MS, sample_rate);
        Self {
            samples_left: length,
            length,
        }
    }

    pub const fn samples_left(&self) -> usize {
        self.samples_left
    }

    /// What to multiply the next sample by. Reaches zero with the last sample.
    pub fn next_gain(&mut self) -> f32 {
        self.samples_left = self.samples_left.saturating_sub(1);
        self.samples_left as f32 / self.length as f32
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn rate() -> SampleRate {
        SampleRate::new(48_000).unwrap()
    }

    #[test]
    fn volume_stops_at_100_percent() {
        assert_eq!(Volume::from_percent(101), Volume::FULL);
        assert_eq!(Volume::from_percent(u8::MAX), Volume::FULL);
        assert!(Volume::from_percent(99) < Volume::FULL);
    }

    #[test]
    fn volume_glides_in_both_directions_and_arrives_exactly() {
        let mut glide = VolumeGlide::new(Volume::from_percent(90), rate());
        assert_eq!(glide.next_gain(), 0.9);
        for percent in [0, 100, 37] {
            let mut before = glide.next_gain();
            glide.change(Volume::from_percent(percent));
            for _ in 0..1_000 {
                let gain = glide.next_gain();
                assert!((gain - before).abs() <= 1.01 / 960.0);
                before = gain;
            }
            assert_eq!(before, f32::from(percent) / 100.0);
        }
    }

    #[test]
    fn a_stop_fade_ends_in_silence() {
        let mut fade = StopFade::new(rate());
        let gains: Vec<f32> = (0..fade.samples_left()).map(|_| fade.next_gain()).collect();
        assert_eq!(gains.len(), 240);
        assert!(gains.is_sorted_by(|a, b| a > b));
        assert_eq!(gains.last(), Some(&0.0));
        assert_eq!(fade.next_gain(), 0.0);
    }
}
