use std::f64::consts::PI;

/// Converts recordings from one sample rate to another, without moving them in time.
///
/// Each new sample is a weighted sum of the recorded samples around it (a windowed sinc filter).
/// The weights only depend on where the new sample falls between two recorded ones. Those places
/// repeat, so the weights are worked out once and shared by every click sound.
pub struct Resampler {
    /// Both rates, divided by what they have in common.
    from: usize,
    to: usize,
    /// How many recorded samples count on each side.
    reach: usize,
    /// `2 * reach` weights for each of the `to` places between two recorded samples.
    weights: Vec<f32>,
}

/// How many times the filter crosses zero on each side. More makes a sharper filter.
const ZERO_CROSSINGS: f64 = 32.0;
/// Where the filter starts to cut, as a share of the highest pitch both rates can hold.
const CUTOFF: f64 = 0.95;
/// The shape of the Kaiser window. This value keeps unwanted sound about 90 dB down.
const KAISER_BETA: f64 = 9.0;

impl Resampler {
    /// Both rates must be above zero.
    pub fn new(from_hz: u32, to_hz: u32) -> Self {
        let shared = greatest_common_divisor(from_hz, to_hz);
        let (from, to) = ((from_hz / shared) as usize, (to_hz / shared) as usize);
        // A lower rate cannot hold the highest pitches. Left in, they would turn into wrong ones.
        let cutoff = CUTOFF * (f64::from(to_hz) / f64::from(from_hz)).min(1.0);
        let reach = (ZERO_CROSSINGS / cutoff).ceil() as usize;
        let weights = if from == to {
            Vec::new()
        } else {
            (0..to)
                .flat_map(|place| weights_at(place as f64 / to as f64, cutoff, reach))
                .collect()
        };
        Self {
            from,
            to,
            reach,
            weights,
        }
    }

    pub fn resample(&self, recorded: &[f32]) -> Vec<f32> {
        if self.from == self.to {
            return recorded.to_vec();
        }
        let length = (recorded.len() * self.to).div_ceil(self.from);
        (0..length)
            .map(|index| {
                let position = index * self.from;
                self.sample_at(recorded, position / self.to, position % self.to)
            })
            .collect()
    }

    /// The sound at `place / to` of the way from the recorded sample `before` to the next.
    fn sample_at(&self, recorded: &[f32], before: usize, place: usize) -> f32 {
        let count = 2 * self.reach;
        let weights = &self.weights[place * count..][..count];
        // The first weight belongs to the sample `reach - 1` before. There is only silence
        // outside the recording.
        let first = (before + 1).saturating_sub(self.reach);
        let skipped = (self.reach - 1).saturating_sub(before);
        recorded[first..]
            .iter()
            .zip(&weights[skipped..])
            .map(|(sample, weight)| sample * weight)
            .sum()
    }
}

/// The weights of the recorded samples around a new one that falls `fraction` past one of them.
fn weights_at(fraction: f64, cutoff: f64, reach: usize) -> Vec<f32> {
    let weights: Vec<f64> = (0..2 * reach)
        .map(|index| {
            let distance = index as f64 - (reach as f64 - 1.0) - fraction;
            sinc(distance * cutoff) * kaiser(distance / reach as f64)
        })
        .collect();
    // Adding up to exactly one keeps the loudness the same.
    let total: f64 = weights.iter().sum();
    weights
        .iter()
        .map(|weight| (weight / total) as f32)
        .collect()
}

fn sinc(x: f64) -> f64 {
    if x == 0.0 {
        1.0
    } else {
        (PI * x).sin() / (PI * x)
    }
}

/// Fades the filter out towards its ends, at -1 and 1.
fn kaiser(x: f64) -> f64 {
    bessel_i0(KAISER_BETA * (1.0 - x * x).max(0.0).sqrt()) / bessel_i0(KAISER_BETA)
}

/// The modified Bessel function that the Kaiser window is made from, as a power series.
fn bessel_i0(x: f64) -> f64 {
    const TERMS: u32 = 30;
    let mut term = 1.0;
    let mut sum = 1.0;
    for n in 1..=TERMS {
        term *= (x / 2.0 / f64::from(n)).powi(2);
        sum += term;
    }
    sum
}

fn greatest_common_divisor(a: u32, b: u32) -> u32 {
    if b == 0 {
        a
    } else {
        greatest_common_divisor(b, a % b)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const RECORDED_HZ: u32 = 44_100;

    fn tone(pitch_hz: f64, sample_rate: u32) -> Vec<f32> {
        (0..sample_rate.div_ceil(10))
            .map(|index| (2.0 * PI * pitch_hz * f64::from(index) / f64::from(sample_rate)).sin())
            .map(|sample| sample as f32)
            .collect()
    }

    /// The part that is not affected by the silence before and after the tone.
    fn middle(samples: &[f32]) -> &[f32] {
        &samples[samples.len() / 4..samples.len() * 3 / 4]
    }

    #[test]
    fn tones_keep_their_pitch_loudness_and_place() {
        for to in [32_000, 44_101, 48_000, 88_200, 96_000, 192_000] {
            let resampler = Resampler::new(RECORDED_HZ, to);
            for pitch in [100.0, 1_000.0, 12_000.0] {
                let resampled = resampler.resample(&tone(pitch, RECORDED_HZ));
                let expected = tone(pitch, to);
                assert_eq!(resampled.len(), expected.len());
                for (got, wanted) in middle(&resampled).iter().zip(middle(&expected)) {
                    assert!((got - wanted).abs() < 0.000_2, "{pitch} Hz at {to} Hz");
                }
            }
        }
    }

    #[test]
    fn pitches_too_high_for_the_new_rate_are_removed() {
        let resampled = Resampler::new(RECORDED_HZ, 16_000).resample(&tone(12_000.0, RECORDED_HZ));
        assert!(middle(&resampled).iter().all(|s| s.abs() < 0.000_2));
    }

    #[test]
    fn the_same_rate_changes_nothing() {
        let recorded = tone(1_000.0, RECORDED_HZ);
        assert_eq!(
            Resampler::new(RECORDED_HZ, RECORDED_HZ).resample(&recorded),
            recorded
        );
    }

    #[test]
    fn very_short_recordings_do_not_panic() {
        let resampler = Resampler::new(RECORDED_HZ, 48_000);
        for length in 0..100 {
            let resampled = resampler.resample(&vec![0.5; length]);
            assert_eq!(resampled.len(), (length * 160).div_ceil(147));
        }
    }
}
