use sh4downome_core::SampleRate;

use crate::samples_in_ms;

/// Turns the sound down where overlapping clicks would be too loud for the sound card.
///
/// The sound is delayed a little, so the limiter sees a peak coming and turns down smoothly before
/// it. Cutting the peak off instead would distort it. Sound that is not too loud is only delayed.
///
/// Gains are whole numbers, so adding and removing them forever never builds up an error.
#[derive(Debug)]
pub struct Limiter {
    delayed: Box<[f32]>,
    /// The gain needed around each delayed sample. The gain used is their average.
    gains: Box<[u32]>,
    total: u64,
    /// The place in `delayed` and `gains` that is written next.
    next: usize,
    gain: u32,
    /// How many samples to wait before turning back up.
    hold: usize,
    recovery_step: u32,
}

impl Limiter {
    /// The loudest sample let through. Just under full scale, because sound cards and Windows
    /// itself can distort sound that touches it.
    pub const CEILING: f32 = 0.95;

    const LOOK_AHEAD_MS: u32 = 2;
    /// How long it takes to turn back up from silence to full.
    const RECOVERY_MS: u32 = 100;
    /// The gain that changes nothing.
    const UNCHANGED: u32 = 1 << 24;

    pub fn new(sample_rate: SampleRate) -> Self {
        let length = samples_in_ms(Self::LOOK_AHEAD_MS, sample_rate);
        let recovery = samples_in_ms(Self::RECOVERY_MS, sample_rate) as u32;
        Self {
            delayed: vec![0.0; length].into(),
            gains: vec![Self::UNCHANGED; length].into(),
            total: length as u64 * u64::from(Self::UNCHANGED),
            next: 0,
            gain: Self::UNCHANGED,
            hold: 0,
            recovery_step: (Self::UNCHANGED / recovery).max(1),
        }
    }

    /// How many samples later the sound comes out.
    pub const fn delay(&self) -> usize {
        self.delayed.len() - 1
    }

    /// Forgets the sound that has not come out yet.
    pub fn reset(&mut self) {
        self.delayed.fill(0.0);
        self.gains.fill(Self::UNCHANGED);
        self.total = self.gains.len() as u64 * u64::from(Self::UNCHANGED);
        self.gain = Self::UNCHANGED;
        self.hold = 0;
    }

    /// Takes the next sample in, and gives the delayed one out.
    pub fn process(&mut self, sample: f32) -> f32 {
        self.follow(gain_needed(sample));
        self.total -= u64::from(self.gains[self.next]);
        self.total += u64::from(self.gain);
        self.gains[self.next] = self.gain;
        self.delayed[self.next] = sample;

        self.next = (self.next + 1) % self.delayed.len();
        let full = self.delayed.len() as f64 * f64::from(Self::UNCHANGED);
        self.delayed[self.next] * (self.total as f64 / full) as f32
    }

    /// Turns down at once if this sample needs it, and otherwise slowly back up.
    ///
    /// The gain must stay low enough for each sample until that sample has come out. It can rise
    /// by `rise` in that time, so any sample that leaves less room than that restarts the wait.
    fn follow(&mut self, needed: u32) {
        let rise = self.recovery_step * self.gains.len() as u32;
        if needed < Self::UNCHANGED && needed < self.gain.saturating_add(rise) {
            self.gain = self.gain.min(needed);
            self.hold = self.gains.len();
        } else if self.hold > 0 {
            self.hold -= 1;
        } else {
            self.gain = (self.gain + self.recovery_step).min(Self::UNCHANGED);
        }
    }
}

/// The highest gain that keeps this sample below the ceiling.
fn gain_needed(sample: f32) -> u32 {
    let level = sample.abs();
    if level <= Limiter::CEILING {
        Limiter::UNCHANGED
    } else {
        (Limiter::CEILING / level * Limiter::UNCHANGED as f32) as u32
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Allows for the last digit of a 32-bit number.
    const HIGHEST: f32 = Limiter::CEILING * 1.000_001;

    fn limiter() -> Limiter {
        Limiter::new(SampleRate::new(48_000).unwrap())
    }

    /// Everything that comes out, without the silence at the start.
    fn limited(limiter: &mut Limiter, sound: &[f32]) -> Vec<f32> {
        let silence = vec![0.0; limiter.delay()];
        let mut out: Vec<f32> = sound
            .iter()
            .chain(&silence)
            .map(|&sample| limiter.process(sample))
            .collect();
        out.split_off(limiter.delay())
    }

    #[test]
    fn sound_below_the_ceiling_is_only_delayed() {
        let sound: Vec<f32> = (0..10_000).map(|n| (n as f32).sin() * 0.95).collect();
        assert_eq!(limited(&mut limiter(), &sound), sound);
    }

    #[test]
    fn nothing_gets_past_the_ceiling() {
        // Peaks of every size and distance, including just before the gain starts to rise.
        for distance in 1..=200 {
            for (first, second) in [(2.0, 1.9), (2.0, 1.99), (1.0, 40.0), (40.0, 1.0)] {
                let mut sound = vec![0.5; 1_000];
                for (index, sample) in sound.iter_mut().enumerate().step_by(distance) {
                    *sample = if index % (2 * distance) == 0 {
                        first
                    } else {
                        -second
                    };
                }
                let out = limited(&mut limiter(), &sound);
                assert!(
                    out.iter().all(|s| s.abs() <= HIGHEST),
                    "{first} and {second}, {distance} apart"
                );
            }
        }
    }

    #[test]
    fn the_gain_moves_smoothly_and_returns_to_exactly_one() {
        let mut sound = vec![0.5; 10_000];
        sound[2_000] = 5.0;
        let mut limiter = limiter();
        let gains: Vec<f32> = limited(&mut limiter, &sound)
            .iter()
            .zip(&sound)
            .map(|(out, sample)| out / sample)
            .collect();
        for pair in gains.windows(2) {
            assert!((pair[1] - pair[0]).abs() < 0.01);
        }
        assert!(gains[2_000] < 0.2);
        assert_eq!(gains[9_999], 1.0);
        assert_eq!(limiter.gain, Limiter::UNCHANGED);
    }
}
