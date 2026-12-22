//! Every sound set is equally loud, and every accent is the same amount louder than its normal
//! click. Loudness is measured as ITU-R BS.1770 does, through its K-weighting filter, over the
//! first 100 ms of each click.

mod common;

use std::f64::consts::{FRAC_1_SQRT_2, PI};

use common::{RATES, sounds};
use sh4downome_audio::SoundSet;

/// How much louder an accent is than a normal click. The owner chose 6 dB.
const ACCENT_DB: f64 = 6.0;
/// How far a sound may be from where it should be. The ear notices about 1 dB.
const ALLOWED_DB: f64 = 0.5;
const WINDOW_MS: usize = 100;

/// One stage of a filter, as a biquad.
struct Biquad {
    b: [f64; 3],
    a: [f64; 3],
}

impl Biquad {
    fn run(&self, input: &[f64]) -> Vec<f64> {
        let [b0, b1, b2] = self.b.map(|b| b / self.a[0]);
        let [_, a1, a2] = self.a.map(|a| a / self.a[0]);
        let (mut x1, mut x2, mut y1, mut y2) = (0.0, 0.0, 0.0, 0.0);
        input
            .iter()
            .map(|&x| {
                let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
                (x2, x1, y2, y1) = (x1, x, y1, y);
                y
            })
            .collect()
    }
}

/// BS.1770's two stages, a high shelf for the head and a high pass, designed for any rate.
fn k_weighting(hz: f64) -> [Biquad; 2] {
    let shelf = {
        let a = 10f64.powf(4.0 / 40.0);
        let w = 2.0 * PI * 1_681.974_450_955_533 / hz;
        let alpha = w.sin() / (2.0 * FRAC_1_SQRT_2);
        let (cos, root) = (w.cos(), 2.0 * a.sqrt() * alpha);
        Biquad {
            b: [
                a * ((a + 1.0) + (a - 1.0) * cos + root),
                -2.0 * a * ((a - 1.0) + (a + 1.0) * cos),
                a * ((a + 1.0) + (a - 1.0) * cos - root),
            ],
            a: [
                (a + 1.0) - (a - 1.0) * cos + root,
                2.0 * ((a - 1.0) - (a + 1.0) * cos),
                (a + 1.0) - (a - 1.0) * cos - root,
            ],
        }
    };
    let high_pass = {
        let w = 2.0 * PI * 38.135_470_876_024_44 / hz;
        let alpha = w.sin() / (2.0 * 0.500_327_037_323_877_3);
        let cos = w.cos();
        Biquad {
            b: [(1.0 + cos) / 2.0, -(1.0 + cos), (1.0 + cos) / 2.0],
            a: [1.0 + alpha, -2.0 * cos, 1.0 - alpha],
        }
    };
    [shelf, high_pass]
}

/// In dB of full scale, from the sound's attack, where every loaded sound starts.
fn loudness(sound: &[f32], hz: u32) -> f64 {
    let length = hz as usize * WINDOW_MS / 1000;
    let mut samples: Vec<f64> = sound.iter().take(length).map(|&s| f64::from(s)).collect();
    samples.resize(length, 0.0);
    let weighted = k_weighting(f64::from(hz))
        .iter()
        .fold(samples, |samples, stage| stage.run(&samples));
    let power = weighted.iter().map(|s| s * s).sum::<f64>() / length as f64;
    -0.691 + 10.0 * power.log10()
}

#[test]
fn every_sound_set_is_equally_loud_with_accents_louder_by_the_same_amount() {
    for hz in RATES {
        let loaded = sounds(hz);
        let first = loudness(loaded.normal(SoundSet::Default), hz);
        for set in SoundSet::ALL {
            let normal = loudness(loaded.normal(set), hz);
            let accent = loudness(loaded.accent(set), hz);
            let name = set.name();
            assert!(
                (normal - first).abs() <= ALLOWED_DB,
                "{name} at {hz} Hz is {:+.1} dB from Default",
                normal - first
            );
            assert!(
                (accent - normal - ACCENT_DB).abs() <= ALLOWED_DB,
                "the {name} accent at {hz} Hz is {:+.1} dB louder, not {ACCENT_DB}",
                accent - normal
            );
        }
    }
}

#[test]
fn no_sound_reaches_full_scale() {
    for hz in RATES {
        for set in SoundSet::ALL {
            for sound in [sounds(hz).normal(set), sounds(hz).accent(set)] {
                let peak = sound.iter().fold(0.0_f32, |peak, s| peak.max(s.abs()));
                assert!(peak < 0.95, "{} at {hz} Hz peaks at {peak}", set.name());
            }
        }
    }
}
