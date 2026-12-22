//! How well the sound card is kept supplied. On the phone, where there is no cable yet to record
//! the sound, the app checks itself with this.

use std::sync::Arc;
use std::sync::atomic::{AtomicU32, AtomicU64, Ordering};
use std::time::Duration;

/// The share of its time that one audio callback may take. The rest is for the system, and for
/// whatever holds the audio thread up.
pub const MOST_OF_CALLBACK_TIME: f64 = 0.25;

const MILLIONTHS: f64 = 1_000_000.0;

/// Counts kept on the audio thread, without waiting. Clones share the same counts.
#[derive(Clone, Debug, Default)]
pub struct Checkup(Arc<Counts>);

#[derive(Debug, Default)]
struct Counts {
    callbacks: AtomicU64,
    sound_ns: AtomicU64,
    worst_share_millionths: AtomicU32,
    slow_callbacks: AtomicU64,
    dropouts: AtomicU64,
}

/// What happened since the last checkup.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CheckupReport {
    /// How often the sound card asked for sound.
    pub callbacks: u64,
    /// How long the sound it was given lasts.
    pub sound: Duration,
    /// The longest a callback took, as a share of how long the sound it made lasts.
    pub worst_share: f64,
    /// Callbacks that took more than [`MOST_OF_CALLBACK_TIME`].
    pub slow_callbacks: u64,
    /// Times the sound card reported that it ran out of sound.
    pub dropouts: u64,
}

impl Checkup {
    /// One callback took this long, to make sound that lasts `sound`.
    pub(crate) fn count_callback(&self, took: Duration, sound: Duration) {
        let counts = &self.0;
        counts.callbacks.fetch_add(1, Ordering::Relaxed);
        // Nanoseconds overflow after 584 years.
        let sound_ns = u64::try_from(sound.as_nanos()).unwrap_or(u64::MAX);
        counts.sound_ns.fetch_add(sound_ns, Ordering::Relaxed);
        if sound.is_zero() {
            return;
        }
        let share = took.as_secs_f64() / sound.as_secs_f64();
        // Saturates, so a callback that took far too long still counts as the worst.
        let millionths = (share * MILLIONTHS) as u32;
        counts
            .worst_share_millionths
            .fetch_max(millionths, Ordering::Relaxed);
        if share > MOST_OF_CALLBACK_TIME {
            counts.slow_callbacks.fetch_add(1, Ordering::Relaxed);
        }
    }

    /// The sound card ran out of sound before a callback.
    pub(crate) fn count_dropout(&self) {
        self.0.dropouts.fetch_add(1, Ordering::Relaxed);
    }

    /// What happened since the last time this was asked, and starts counting again.
    pub fn take(&self) -> CheckupReport {
        let counts = &self.0;
        let worst = counts.worst_share_millionths.swap(0, Ordering::Relaxed);
        CheckupReport {
            callbacks: counts.callbacks.swap(0, Ordering::Relaxed),
            sound: Duration::from_nanos(counts.sound_ns.swap(0, Ordering::Relaxed)),
            worst_share: f64::from(worst) / MILLIONTHS,
            slow_callbacks: counts.slow_callbacks.swap(0, Ordering::Relaxed),
            dropouts: counts.dropouts.swap(0, Ordering::Relaxed),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const MS: Duration = Duration::from_millis(1);

    #[test]
    fn counts_callbacks_and_their_sound() {
        let checkup = Checkup::default();
        checkup.count_callback(MS / 10, 2 * MS);
        checkup.count_callback(MS / 10, 3 * MS);
        let report = checkup.take();
        assert_eq!(report.callbacks, 2);
        assert_eq!(report.sound, 5 * MS);
    }

    #[test]
    fn keeps_the_worst_share() {
        let checkup = Checkup::default();
        checkup.count_callback(MS / 10, 2 * MS);
        checkup.count_callback(MS / 4, 2 * MS);
        checkup.count_callback(MS / 5, 2 * MS);
        assert!((checkup.take().worst_share - 0.125).abs() < 1e-6);
    }

    #[test]
    fn counts_callbacks_over_the_limit() {
        let checkup = Checkup::default();
        checkup.count_callback(MS / 2, 2 * MS);
        checkup.count_callback(MS, 2 * MS);
        checkup.count_callback(3 * MS, 2 * MS);
        let report = checkup.take();
        assert_eq!(report.slow_callbacks, 2);
        assert!((report.worst_share - 1.5).abs() < 1e-6);
    }

    #[test]
    fn counts_dropouts() {
        let checkup = Checkup::default();
        checkup.count_dropout();
        checkup.count_dropout();
        assert_eq!(checkup.take().dropouts, 2);
    }

    #[test]
    fn starts_again_after_each_checkup() {
        let checkup = Checkup::default();
        checkup.count_callback(MS, 2 * MS);
        checkup.count_dropout();
        checkup.take();
        assert_eq!(checkup.take(), CheckupReport::default());
    }

    #[test]
    fn clones_share_the_counts() {
        let checkup = Checkup::default();
        checkup.clone().count_dropout();
        assert_eq!(checkup.take().dropouts, 1);
    }

    #[test]
    fn an_empty_callback_is_never_slow() {
        let checkup = Checkup::default();
        checkup.count_callback(MS, Duration::ZERO);
        let report = checkup.take();
        assert_eq!(report.callbacks, 1);
        assert_eq!(report.slow_callbacks, 0);
    }
}
