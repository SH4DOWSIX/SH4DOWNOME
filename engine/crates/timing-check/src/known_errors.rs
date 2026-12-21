//! Recordings with deliberate errors, to prove that a pass can be trusted.
//!
//! Each recording is written and read as a sound file, so this also proves that way in.

use std::error::Error;

use sh4downome_audio::{ClickSounds, SoundSet, decode_wav};
use sh4downome_core::{Accents, BarPlan, BeatUnit, SampleRate, Tempo, TimeSignature};

use crate::expected::expected_clicks;
use crate::finder::Finder;
use crate::measure::{GAP_LIMIT_MS, Measurement};
use crate::parse;

pub const SETTINGS: &str = "130 BPM, quarter notes in 4/4, first beat accented, 48,000 Hz";
const HZ: u32 = 48_000;
const BPM: u16 = 130;
const CLICKS: usize = 40;
/// The volume of the clicks.
const GAIN: f32 = 0.5;
/// The recording begins with silence, as real ones do.
const LEAD_IN: usize = 12_345;
/// What a sound card usually asks for at once, and so what goes missing in a dropout.
const TEN_MS: usize = 480;

/// The click that errors are on or after. It is a normal one, and its exact position is just above
/// a whole sample, so one more sample is still allowed.
const FAULTY: usize = 13;
const ACCENTED: usize = 20;

struct Click {
    at: usize,
    accented: bool,
}

/// A deliberate error, and how to tell whether it was measured correctly.
pub struct KnownError {
    pub name: &'static str,
    /// Changes the clicks before they become sound.
    move_clicks: fn(&mut Vec<Click>),
    /// Changes the sound itself.
    damage: fn(&mut Vec<f32>),
    is_measured: fn(&Measurement) -> bool,
}

const NO_ERROR: KnownError = KnownError {
    name: "None",
    move_clicks: |_| {},
    damage: |_| {},
    is_measured: |found| found.problems().is_empty(),
};

pub const KNOWN_ERRORS: [KnownError; 14] = [
    NO_ERROR,
    KnownError {
        name: "One click 1 sample late, which is allowed",
        move_clicks: |clicks| clicks[FAULTY].at += 1,
        is_measured: |found| {
            found.problems().is_empty() && samples(found, found.worst_position.ms) == 1
        },
        ..NO_ERROR
    },
    KnownError {
        name: "One click 4 samples late: gap allowed, position not",
        move_clicks: |clicks| clicks[FAULTY].at += 4,
        is_measured: |found| {
            found.worst_gap.ms.abs() < GAP_LIMIT_MS
                && samples(found, found.worst_position.ms) == 4
                && found.problems().len() == 1
        },
        ..NO_ERROR
    },
    KnownError {
        name: "One click 6 samples late",
        move_clicks: |clicks| clicks[FAULTY].at += 6,
        is_measured: |found| {
            found.worst_gap.ms.abs() > GAP_LIMIT_MS
                && samples(found, found.worst_position.ms) == 6
                && found.problems().len() == 2
        },
        ..NO_ERROR
    },
    KnownError {
        name: "Every normal click 2.5 ms late",
        move_clicks: |clicks| {
            for click in clicks.iter_mut().filter(|click| !click.accented) {
                click.at += 120;
            }
        },
        is_measured: |found| {
            let apart = found.normal_after_accent_ms.unwrap_or(0.0);
            samples(found, apart) == 120
                && samples(found, found.drift_ms) == 0
                && found.dropouts == 0
                && found.problems().len() == 3
        },
        ..NO_ERROR
    },
    KnownError {
        name: "Every beat cut to whole samples: 137 ms an hour fast",
        move_clicks: |clicks| {
            let beat = (HZ * 60 / u32::from(BPM)) as usize;
            for (number, click) in clicks.iter_mut().enumerate() {
                click.at = LEAD_IN + number * beat;
            }
        },
        is_measured: |found| {
            found.worst_gap.ms.abs() < GAP_LIMIT_MS
                && samples(found, found.drift_ms) == -32
                && (found.drift_ms_per_hour() + 137.5).abs() < 0.1
                && found.dropouts == 0
                && found.problems().len() == 1
        },
        ..NO_ERROR
    },
    KnownError {
        name: "A missing click",
        move_clicks: |clicks| clicks.retain(|click| click.at != exact_sample(FAULTY)),
        is_measured: |found| found.missing == 1 && found.problems().len() == 1,
        ..NO_ERROR
    },
    KnownError {
        name: "An extra click",
        move_clicks: |clicks| {
            let extra = Click {
                at: clicks[FAULTY].at + 5_000,
                accented: false,
            };
            clicks.insert(FAULTY + 1, extra);
        },
        is_measured: |found| found.extra == 1 && found.problems().len() == 1,
        ..NO_ERROR
    },
    KnownError {
        name: "A normal click instead of an accent",
        move_clicks: |clicks| clicks[ACCENTED].accented = false,
        is_measured: |found| found.wrong_sound == 1 && found.problems().len() == 1,
        ..NO_ERROR
    },
    KnownError {
        name: "A dropout of 10 ms between two clicks",
        damage: |sound| drop(sound.splice(quiet()..quiet(), [0.0; TEN_MS])),
        is_measured: |found| {
            found.dropouts == 1
                && samples(found, found.worst_gap.ms) == TEN_MS as i64
                && samples(found, found.drift_ms) == TEN_MS as i64
        },
        ..NO_ERROR
    },
    KnownError {
        name: "10 ms skipped between two clicks",
        damage: |sound| drop(sound.drain(quiet()..quiet() + TEN_MS)),
        is_measured: |found| {
            samples(found, found.worst_gap.ms) == -(TEN_MS as i64) && found.dropouts == 0
        },
        ..NO_ERROR
    },
    KnownError {
        name: "10 ms of a click silenced",
        damage: |sound| sound[exact_sample(FAULTY) + 1..][..TEN_MS].fill(0.0),
        is_measured: |found| {
            found.missing + found.strange_sounds.unwrap_or(0) > 0
                && found.worst_gap.ms.abs() < GAP_LIMIT_MS
        },
        ..NO_ERROR
    },
    KnownError {
        name: "A pop between two clicks",
        damage: |sound| sound[quiet()] = GAIN,
        is_measured: |found| found.strange_sounds == Some(1) && found.problems().len() == 1,
        ..NO_ERROR
    },
    KnownError {
        name: "Playback stops halfway",
        move_clicks: |clicks| clicks.truncate(CLICKS / 2),
        is_measured: |found| found.missing == CLICKS / 2 && found.problems().len() == 1,
        ..NO_ERROR
    },
];

/// Rounded, because exact positions are between two samples.
fn samples(found: &Measurement, ms: f64) -> i64 {
    found.in_samples(ms).round() as i64
}

fn exact_sample(click: usize) -> usize {
    LEAD_IN + (click as f64 * 60.0 / f64::from(BPM) * f64::from(HZ)).round() as usize
}

/// Between two clicks. Only the longest sound can still be heard there, and barely.
fn quiet() -> usize {
    exact_sample(FAULTY) + 18_000
}

pub fn load_sounds() -> Result<ClickSounds, Box<dyn Error>> {
    Ok(ClickSounds::load(SampleRate::new(HZ)?)?)
}

impl KnownError {
    /// Whether the error is measured as what it is.
    pub fn check(
        &self,
        sounds: &ClickSounds,
        set: SoundSet,
    ) -> Result<(Measurement, bool), Box<dyn Error>> {
        let rhythm = parse::rhythm("quarters", BeatUnit::Quarter)?;
        let accents = Accents::NONE.with(0, true);
        let bar = BarPlan::new(TimeSignature::new(4, 4)?, &rhythm, accents)?;
        let tempo = Tempo::new(BPM)?;

        let file = self.record(sounds, set, &bar, tempo);
        let recording = decode_wav(&file).ok_or("the sound file could not be read")?;
        let mut finder = Finder::new(sounds, set);
        // In pieces, as a sound card delivers it.
        for piece in recording.samples.chunks(TEN_MS) {
            finder.listen(piece);
        }
        let found = Measurement::new(&finder.finish(), &[], &bar, tempo, recording.hz);
        let is_measured = (self.is_measured)(&found);
        Ok((found, is_measured))
    }

    /// The recording as a sound file.
    fn record(&self, sounds: &ClickSounds, set: SoundSet, bar: &BarPlan, tempo: Tempo) -> Vec<u8> {
        let mut clicks: Vec<Click> = expected_clicks(bar, tempo)
            .take(CLICKS)
            .enumerate()
            .map(|(number, click)| Click {
                at: exact_sample(number),
                accented: click.accented,
            })
            .collect();
        (self.move_clicks)(&mut clicks);
        let mut sound = vec![0.0; exact_sample(CLICKS)];
        for click in &clicks {
            let samples = if click.accented {
                sounds.accent(set)
            } else {
                sounds.normal(set)
            };
            for (out, sample) in sound[click.at..].iter_mut().zip(samples) {
                *out += sample * GAIN;
            }
        }
        (self.damage)(&mut sound);
        encode_wav(&sound, HZ)
    }
}

/// A mono, 16-bit sound file.
fn encode_wav(sound: &[f32], hz: u32) -> Vec<u8> {
    const BYTES_PER_SAMPLE: u32 = 2;
    const PCM_MONO: [u8; 4] = [1, 0, 1, 0];
    const FULL_SCALE: f32 = 32_767.0;
    let data_length = sound.len() as u32 * BYTES_PER_SAMPLE;
    let mut file = b"RIFF".to_vec();
    file.extend((data_length + 36).to_le_bytes());
    file.extend(b"WAVEfmt ");
    file.extend(16_u32.to_le_bytes());
    file.extend(PCM_MONO);
    file.extend(hz.to_le_bytes());
    file.extend((hz * BYTES_PER_SAMPLE).to_le_bytes());
    file.extend([BYTES_PER_SAMPLE as u8, 0, 16, 0]);
    file.extend(b"data");
    file.extend(data_length.to_le_bytes());
    for sample in sound {
        file.extend(((sample * FULL_SCALE).round() as i16).to_le_bytes());
    }
    file
}
