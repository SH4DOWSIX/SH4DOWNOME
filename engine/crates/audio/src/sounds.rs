use std::error::Error;
use std::fmt;

use sh4downome_core::SampleRate;

use crate::resample::Resampler;
use crate::{samples_in_ms, wav};

/// The rate of every sound file.
const RECORDED_HZ: u32 = 44_100;
/// An attack is where a sound first reaches this share of its peak.
const ATTACK_LEVEL: f32 = 0.1;
/// Below this share of its peak, 60 dB down, a sound has ended.
const SILENCE_LEVEL: f32 = 0.001;
const END_FADE_MS: u32 = 5;

/// The sounds a click can have. Each has a normal and an accented version.
#[allow(missing_docs, reason = "the names say it all")]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub enum SoundSet {
    #[default]
    Default,
    Wooden,
    Wooden2,
    Wooden3,
    Bongo,
    Cowbell,
    Digital,
    Drum,
    Hihat,
    Metal,
}

/// The recordings of one sound set, as files.
struct SoundFiles {
    normal: &'static [u8],
    accent: &'static [u8],
}

macro_rules! sound_files {
    ($name:literal) => {
        SoundFiles {
            normal: include_bytes!(concat!("../../../assets/sounds/", $name, ".wav")),
            accent: include_bytes!(concat!("../../../assets/sounds/", $name, "_accent.wav")),
        }
    };
}

impl SoundSet {
    /// Every sound set.
    pub const ALL: [Self; 10] = [
        Self::Default,
        Self::Wooden,
        Self::Wooden2,
        Self::Wooden3,
        Self::Bongo,
        Self::Cowbell,
        Self::Digital,
        Self::Drum,
        Self::Hihat,
        Self::Metal,
    ];

    /// The name shown to the user, which the Qt app also saves in its settings.
    pub const fn name(self) -> &'static str {
        match self {
            Self::Default => "Default",
            Self::Wooden => "Wooden",
            Self::Wooden2 => "Wooden 2",
            Self::Wooden3 => "Wooden 3",
            Self::Bongo => "Bongo",
            Self::Cowbell => "Cowbell",
            Self::Digital => "Digital",
            Self::Drum => "Drum",
            Self::Hihat => "Hihat",
            Self::Metal => "Metal",
        }
    }

    const fn files(self) -> SoundFiles {
        match self {
            Self::Default => sound_files!("default"),
            Self::Wooden => sound_files!("wooden"),
            Self::Wooden2 => sound_files!("wooden_2"),
            Self::Wooden3 => sound_files!("wooden_3"),
            Self::Bongo => sound_files!("bongo"),
            Self::Cowbell => sound_files!("cowbell"),
            Self::Digital => sound_files!("digital"),
            Self::Drum => sound_files!("drum"),
            Self::Hihat => sound_files!("hihat"),
            Self::Metal => sound_files!("metal"),
        }
    }
}

/// Why the click sounds could not be loaded.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum SoundError {
    /// The sample rate is outside what any sound card uses.
    UnsupportedSampleRate {
        /// Samples per second.
        hz: u32,
    },
    /// A sound file is damaged, silent, or in a format that is not supported.
    UnreadableSound(SoundSet),
}

impl fmt::Display for SoundError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::UnsupportedSampleRate { hz } => {
                write!(f, "a sample rate of {hz} Hz is not supported")
            }
            Self::UnreadableSound(set) => {
                write!(f, "the {} click sound could not be read", set.name())
            }
        }
    }
}

impl Error for SoundError {}

/// Every click sound, ready to play at one sample rate.
///
/// Loading takes time and memory, so do it before playback starts. The first sample of each sound
/// is its attack, so a sound that starts at a click's position is heard exactly there.
#[derive(Clone, Debug)]
pub struct ClickSounds {
    sample_rate: SampleRate,
    /// In the order of [`SoundSet::ALL`].
    sets: Vec<LoadedSet>,
}

#[derive(Clone, Debug)]
struct LoadedSet {
    normal: Vec<f32>,
    accent: Vec<f32>,
}

impl ClickSounds {
    const LOWEST_HZ: u32 = 8_000;
    const HIGHEST_HZ: u32 = 768_000;

    /// Loads all sound sets for a sound card with this sample rate.
    pub fn load(sample_rate: SampleRate) -> Result<Self, SoundError> {
        let hz = sample_rate.hz();
        if !(Self::LOWEST_HZ..=Self::HIGHEST_HZ).contains(&hz) {
            return Err(SoundError::UnsupportedSampleRate { hz });
        }
        let resampler = Resampler::new(RECORDED_HZ, hz);
        let sets = SoundSet::ALL
            .into_iter()
            .map(|set| {
                let files = set.files();
                let load = |file| {
                    load_sound(file, &resampler, sample_rate)
                        .ok_or(SoundError::UnreadableSound(set))
                };
                Ok(LoadedSet {
                    normal: load(files.normal)?,
                    accent: load(files.accent)?,
                })
            })
            .collect::<Result<_, _>>()?;
        Ok(Self { sample_rate, sets })
    }

    /// The sample rate the sounds were loaded for.
    pub const fn sample_rate(&self) -> SampleRate {
        self.sample_rate
    }

    /// The samples of a normal click.
    pub fn normal(&self, set: SoundSet) -> &[f32] {
        &self.sets[set as usize].normal
    }

    /// The samples of an accented click.
    pub fn accent(&self, set: SoundSet) -> &[f32] {
        &self.sets[set as usize].accent
    }
}

/// Reads, converts and trims one sound. `None` if the file is damaged or silent.
fn load_sound(file: &[u8], resampler: &Resampler, sample_rate: SampleRate) -> Option<Vec<f32>> {
    let recording = wav::decode(file)?;
    if recording.hz != RECORDED_HZ {
        return None;
    }
    let mut sound = trimmed(&resampler.resample(&recording.samples))?.to_vec();
    fade_end(&mut sound, samples_in_ms(END_FADE_MS, sample_rate));
    Some(sound)
}

/// Cuts off everything before the attack, and the silence at the end.
fn trimmed(sound: &[f32]) -> Option<&[f32]> {
    let peak = sound.iter().fold(0.0, |peak: f32, s| peak.max(s.abs()));
    if peak == 0.0 {
        return None;
    }
    let attack = sound.iter().position(|s| s.abs() >= peak * ATTACK_LEVEL)?;
    let last = sound
        .iter()
        .rposition(|s| s.abs() >= peak * SILENCE_LEVEL)?;
    sound.get(attack..=last)
}

/// Fades out the last samples. Some recordings are cut off while still loud, which would click.
fn fade_end(sound: &mut [f32], fade_length: usize) {
    for (from_end, sample) in sound.iter_mut().rev().take(fade_length).enumerate() {
        *sample *= from_end as f32 / fade_length as f32;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const RATES: [u32; 4] = [44_100, 48_000, 96_000, 192_000];

    fn load(hz: u32) -> ClickSounds {
        ClickSounds::load(SampleRate::new(hz).unwrap()).unwrap()
    }

    fn peak(sound: &[f32]) -> f32 {
        sound.iter().fold(0.0, |peak, s| peak.max(s.abs()))
    }

    #[test]
    fn every_sound_starts_with_its_attack_at_every_rate() {
        for hz in RATES {
            let sounds = load(hz);
            for set in SoundSet::ALL {
                for sound in [sounds.normal(set), sounds.accent(set)] {
                    assert!(sound[0].abs() >= peak(sound) * 0.1, "{set:?} at {hz} Hz");
                }
            }
        }
    }

    #[test]
    fn every_sound_ends_quietly() {
        let sounds = load(44_100);
        for set in SoundSet::ALL {
            for sound in [sounds.normal(set), sounds.accent(set)] {
                // Nothing is cut short, and the last step down to silence is too small to hear.
                assert!(sound.len() > 1_000, "{set:?}");
                assert_eq!(sound[sound.len() - 1], 0.0, "{set:?}");
                assert!(peak(&sound[sound.len() - 5..]) < 0.01, "{set:?}");
            }
        }
    }

    #[test]
    fn sounds_last_equally_long_at_every_rate() {
        let recorded = load(RECORDED_HZ);
        for hz in RATES {
            let sounds = load(hz);
            for set in SoundSet::ALL {
                let seconds = sounds.accent(set).len() as f64 / f64::from(hz);
                let expected = recorded.accent(set).len() as f64 / f64::from(RECORDED_HZ);
                assert!((seconds - expected).abs() < 0.002, "{set:?} at {hz} Hz");
            }
        }
    }

    #[test]
    fn each_sound_set_has_its_own_sounds() {
        let sounds = load(44_100);
        let all: Vec<&[f32]> = SoundSet::ALL
            .into_iter()
            .flat_map(|set| [sounds.normal(set), sounds.accent(set)])
            .collect();
        for (index, sound) in all.iter().enumerate() {
            assert!(!all[..index].contains(sound), "sound {index} is a copy");
        }
    }

    #[test]
    fn trimming_keeps_only_the_sound() {
        let sound = [0.0, 0.05, -0.2, 1.0, 0.0, 0.3, 0.0005, 0.0];
        assert_eq!(trimmed(&sound), Some(&sound[2..6]));
        assert_eq!(trimmed(&[0.0; 4]), None);
        assert_eq!(trimmed(&[]), None);
    }

    #[test]
    fn rates_no_sound_card_uses_are_refused() {
        for hz in [1, 7_999, 768_001, u32::MAX] {
            assert_eq!(
                ClickSounds::load(SampleRate::new(hz).unwrap()).err(),
                Some(SoundError::UnsupportedSampleRate { hz })
            );
        }
    }
}
