use std::num::{NonZeroU16, NonZeroU32};

use crate::beats::Beats;
use crate::timeline::Tempo;

/// The practice tools to use from the moment playback starts.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Practice {
    /// Play one bar of beats before starting, and before every speed trainer step.
    pub count_in: bool,
    /// Raise the tempo while playing.
    pub speed_trainer: Option<SpeedTrainer>,
    /// Stop after this many seconds, counted from the first click of any count-in.
    pub timer_seconds: Option<NonZeroU32>,
}

/// Raises the tempo by a fixed amount every few bars.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct SpeedTrainer {
    /// How many bars to play at each tempo.
    pub bars_per_step: NonZeroU16,
    /// How much faster each step is, in beats per minute.
    pub step_bpm: NonZeroU16,
    /// The tempo to stop at.
    pub highest: Tempo,
}

impl SpeedTrainer {
    /// The tempo after this one, or `None` once the highest is reached.
    pub(crate) fn next_tempo(self, tempo: Tempo) -> Option<Tempo> {
        if tempo >= self.highest {
            return None;
        }
        let raised = tempo.bpm().saturating_add(self.step_bpm.get());
        Some(Tempo::new(raised).map_or(self.highest, |raised| raised.min(self.highest)))
    }
}

/// How long one counted bar is, for a rhythm of this length.
///
/// A custom pattern counts real bars if it fits them evenly: whole plays fill a bar, or one play
/// is a whole number of bars. Otherwise one play counts as one bar, so the count changes only
/// when the pattern starts again, as the dial starts a new turn.
pub(crate) fn counted_bar(length: Beats, beats_per_bar: u8) -> Beats {
    let bar = Beats::whole(u32::from(beats_per_bar));
    let (short, long) = if length < bar {
        (length, bar)
    } else {
        (bar, length)
    };
    let fits = long.ticks().checked_rem(short.ticks()) == Some(0);
    if fits { bar } else { length }
}

/// Counts bars by how long has been played, because a custom pattern can be longer or shorter
/// than a bar.
#[derive(Clone, Copy, Debug, Default)]
pub(crate) struct BarCounter {
    whole_bars: u64,
    /// What has been played of the bar after those. Always shorter than a bar.
    part: Beats,
}

impl BarCounter {
    /// Whole bars finished so far.
    pub(crate) const fn whole_bars(self) -> u64 {
        self.whole_bars
    }

    /// Forgets an unfinished bar, because a different one starts here.
    pub(crate) fn drop_part(&mut self) {
        self.part = Beats::ZERO;
    }

    /// The count after playing for this much longer.
    #[must_use]
    pub(crate) fn after(self, played: Beats, bar: Beats) -> Self {
        let bar = bar.ticks();
        let ticks = (self.part + played).ticks();
        Self {
            whole_bars: self
                .whole_bars
                .saturating_add(ticks.checked_div(bar).unwrap_or(0)),
            part: Beats::from_ticks(ticks.checked_rem(bar).unwrap_or(0)),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn trainer(step_bpm: u16, highest: u16) -> SpeedTrainer {
        SpeedTrainer {
            bars_per_step: NonZeroU16::MIN,
            step_bpm: NonZeroU16::new(step_bpm).unwrap(),
            highest: Tempo::new(highest).unwrap(),
        }
    }

    #[test]
    fn the_last_step_stops_at_the_highest_tempo() {
        for (step, highest, from, expected) in [
            (2, 180, 120, Some(122)),
            (7, 180, 175, Some(180)),
            (2, 180, 180, None),
            (2, 180, 200, None),
            (u16::MAX, 300, 1, Some(300)),
        ] {
            let next = trainer(step, highest).next_tempo(Tempo::new(from).unwrap());
            assert_eq!(next.map(Tempo::bpm), expected, "{from} + {step}");
        }
    }

    #[test]
    fn bars_are_counted_by_length() {
        let mut counter = BarCounter::default();
        let mut counts = Vec::new();
        for _ in 0..8 {
            counter = counter.after(Beats::whole(3), Beats::whole(4));
            counts.push(counter.whole_bars());
        }
        assert_eq!(counts, [0, 1, 2, 3, 3, 4, 5, 6]);
        assert_eq!(
            counter
                .after(Beats::whole(40), Beats::whole(4))
                .whole_bars(),
            16
        );
    }

    #[test]
    fn a_rhythm_that_fits_the_bar_counts_real_bars_and_one_that_does_not_counts_plays() {
        let eighths = |count: u32| Beats::whole(count).divided_by(2).unwrap();
        // Lengths in eighth notes, in 4/4 and in 32/4.
        for (length, beats_per_bar, fits) in [
            (8, 4, true),
            (1, 4, true),
            (2, 4, true),
            (4, 4, true),
            (16, 4, true),
            (40, 4, true),
            (3, 4, false),
            (6, 4, false),
            (12, 4, false),
            (20, 4, false),
            (10, 32, false),
            (16, 32, true),
            (128, 32, true),
            (96, 32, false),
        ] {
            let expected = if fits {
                Beats::whole(u32::from(beats_per_bar))
            } else {
                eighths(length)
            };
            assert_eq!(
                counted_bar(eighths(length), beats_per_bar),
                expected,
                "{length} eighths in {beats_per_bar}/4"
            );
        }
        let triplet = Beats::whole(1).divided_by(3).unwrap();
        assert_eq!(counted_bar(triplet, 4), Beats::whole(4));
        assert_eq!(
            counted_bar(Beats::whole(4) + triplet, 4),
            Beats::whole(4) + triplet
        );
    }
}
