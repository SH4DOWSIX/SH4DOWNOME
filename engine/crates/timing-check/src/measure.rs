//! Compares the clicks that were found with where they should be.

use sh4downome_core::{BarPlan, Tempo};

use crate::expected::{ExpectedClick, expected_clicks};
use crate::finder::{Findings, FoundClick};

/// From docs/TESTING.md. Never loosen these to make something pass.
pub const GAP_LIMIT_MS: f64 = 0.1;
pub const POSITION_LIMIT_SAMPLES: f64 = 1.0;
pub const ACCENT_LIMIT_MS: f64 = 0.1;
/// Room for the last digits of the calculation, not for the clicks.
const ROUNDING_SAMPLES: f64 = 0.000_1;

/// Sound lost on the way to the speakers makes everything after it late by at least this much.
/// Smaller errors are in the clicks themselves.
const DROPOUT_MS: f64 = 1.0;
/// The last clicks of a recording may be cut off, so they are left out.
const UNSURE_AT_END_SECONDS: f64 = 0.1;

/// With more than this share of a click left over, the rest of one can hide or pass for the next.
const TOO_DIFFERENT: f32 = 0.5;

const MS_PER_SECOND: f64 = 1_000.0;
const SECONDS_PER_HOUR: f64 = 3_600.0;

/// How far off something is, and when in the recording. Late is above zero, early is below.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Miss {
    pub ms: f64,
    /// Counted from the first click.
    pub at_seconds: f64,
}

impl Miss {
    fn keep_worst(&mut self, other: Self) {
        if other.ms.abs() > self.ms.abs() {
            *self = other;
        }
    }
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Measurement {
    pub hz: u32,
    /// How long the measured part lasts, from the first click on.
    pub seconds: f64,
    /// How many clicks there should be.
    pub expected: usize,
    pub missing: usize,
    pub extra: usize,
    /// Accents that sounded as normal clicks, or the other way around.
    pub wrong_sound: usize,
    /// Loud sounds that are not whole clicks. `None` if the exact shape of the clicks is not known.
    pub strange_sounds: Option<usize>,
    pub dropouts: usize,
    /// How many times the recording itself was interrupted.
    pub interruptions: usize,
    pub worst_gap: Miss,
    /// How far off gaps are on average, early or late.
    pub average_gap_error_ms: f64,
    /// Compared with its exact position, counted from the first click.
    pub worst_position: Miss,
    /// How much later normal clicks are than accents, if both were played.
    pub normal_after_accent_ms: Option<f64>,
    /// How much later the last click is than it should be, counted from the first click with the
    /// same sound. An accent and a normal click can be apart without any drift.
    pub drift_ms: f64,
    /// The time between those two clicks.
    pub drift_seconds: f64,
    /// Compared with a click. `None` if the exact shape of the clicks is not known.
    pub loudest_leftover: Option<f32>,
}

impl Measurement {
    /// `interruptions` are the samples where the recording was interrupted.
    pub fn new(
        findings: &Findings,
        interruptions: &[u64],
        bar: &BarPlan,
        tempo: Tempo,
        hz: u32,
    ) -> Self {
        let mut result = Self {
            hz,
            loudest_leftover: Some(findings.loudest_leftover),
            ..Self::default()
        };
        let Some(first) = findings.clicks.first() else {
            result.strange_sounds = Some(findings.strange_sounds.len());
            return result;
        };
        let end = findings.length as f64 - UNSURE_AT_END_SECONDS * f64::from(hz);
        let is_measured = |at: &&u64| **at >= first.at && (**at as f64) < end;
        result.seconds = ((end - first.at as f64) / f64::from(hz)).max(0.0);
        let strange_sounds = findings.strange_sounds.iter().filter(is_measured);
        result.strange_sounds = Some(strange_sounds.count());
        result.interruptions = interruptions.iter().filter(is_measured).count();
        Comparison {
            result,
            hz: f64::from(hz),
            first: first.at as f64,
            end,
            late: 0.0,
            late_by_sound: [None; 2],
            first_by_sound: [None; 2],
            matched: 0,
            total_gap_error_ms: 0.0,
        }
        .run(&findings.clicks, expected_clicks(bar, tempo))
    }

    /// For another app, which can convert the sound files in its own way. Its clicks are then
    /// recognised, but have a slightly different shape, so nothing can be said about what is left.
    ///
    /// `None` if they are so different that nothing can be trusted.
    pub fn with_unknown_shape(self) -> Option<Self> {
        let is_known = self
            .loudest_leftover
            .is_some_and(|left| left <= TOO_DIFFERENT);
        is_known.then_some(Self {
            strange_sounds: None,
            loudest_leftover: None,
            ..self
        })
    }

    /// Every way in which this falls short of docs/TESTING.md.
    pub fn problems(&self) -> Vec<String> {
        let mut problems = Vec::new();
        if self.expected < 2 {
            problems.push("not enough clicks were found to measure".to_owned());
        }
        for (count, what) in [
            (self.dropouts, "dropouts"),
            (self.missing, "missing clicks"),
            (self.extra, "extra clicks"),
            (self.wrong_sound, "clicks with the wrong sound"),
            (
                self.strange_sounds.unwrap_or(0),
                "sounds that are not whole clicks",
            ),
            (self.interruptions, "interruptions of the recording"),
        ] {
            if count > 0 {
                problems.push(format!("{what}: {count}"));
            }
        }
        if self.worst_gap.ms.abs() > GAP_LIMIT_MS {
            problems.push(format!("a gap is off by more than {GAP_LIMIT_MS} ms"));
        }
        let apart = self.normal_after_accent_ms.unwrap_or(0.0).abs();
        if apart > ACCENT_LIMIT_MS {
            problems.push(format!(
                "accents and normal clicks are more than {ACCENT_LIMIT_MS} ms apart"
            ));
        }
        let furthest = self.in_samples(self.worst_position.ms).abs();
        if furthest > POSITION_LIMIT_SAMPLES + ROUNDING_SAMPLES {
            problems.push("a click is more than 1 sample from its exact position".to_owned());
        }
        problems
    }

    pub fn in_samples(&self, ms: f64) -> f64 {
        ms / MS_PER_SECOND * f64::from(self.hz)
    }

    pub fn drift_ms_per_hour(&self) -> f64 {
        if self.drift_seconds > 0.0 {
            self.drift_ms / self.drift_seconds * SECONDS_PER_HOUR
        } else {
            0.0
        }
    }
}

struct Comparison {
    result: Measurement,
    hz: f64,
    /// The sample of the first click. Everything is measured from there.
    first: f64,
    /// Nothing from this sample on is measured.
    end: f64,
    /// How many samples late the last click was.
    late: f64,
    /// The same for normal clicks and accents separately, because one can always be later.
    late_by_sound: [Option<f64>; 2],
    first_by_sound: [Option<Miss>; 2],
    matched: usize,
    total_gap_error_ms: f64,
}

impl Comparison {
    fn run(
        mut self,
        mut found: &[FoundClick],
        expected: impl Iterator<Item = ExpectedClick>,
    ) -> Measurement {
        let mut expected = expected.peekable();
        let first_seconds = expected.peek().map_or(0.0, |first| first.seconds);
        let mut gap_before = f64::INFINITY;
        while let Some(click) = expected.next() {
            let exact = self.first + (click.seconds - first_seconds) * self.hz;
            if exact.max(exact + self.late) >= self.end {
                break;
            }
            let gap_after = expected.peek().map_or(f64::INFINITY, |next| {
                (next.seconds - click.seconds) * self.hz
            });
            found = self.match_click(click, exact, [gap_before, gap_after], found);
            gap_before = gap_after;
        }
        self.result.extra += found
            .iter()
            .filter(|found| (found.at as f64) < self.end)
            .count();
        let gaps = self.matched.saturating_sub(1).max(1);
        if let [Some(normal), Some(accent)] = self.first_by_sound {
            self.result.normal_after_accent_ms = Some(normal.ms - accent.ms);
        }
        self.result.average_gap_error_ms = self.total_gap_error_ms / gaps as f64;
        self.result
    }

    /// Finds the click that was meant, and gives what was found after it.
    fn match_click<'a>(
        &mut self,
        click: ExpectedClick,
        exact: f64,
        [gap_before, gap_after]: [f64; 2],
        found: &'a [FoundClick],
    ) -> &'a [FoundClick] {
        self.result.expected += 1;
        // After a dropout everything is late, so look from there.
        let likely = exact + self.late;
        let before = |sample: f64| found.partition_point(|found| (found.at as f64) < sample);
        let (from, to) = (
            before(likely - gap_before / 2.0),
            before(likely + gap_after / 2.0),
        );
        let distance = |index: usize| (found[index].at as f64 - likely).abs();
        let nearest = (from..to).min_by(|&a, &b| distance(a).total_cmp(&distance(b)));
        if let Some(nearest) = nearest {
            self.compare(found[nearest], click, exact);
            self.result.extra += to - 1;
        } else {
            self.result.missing += 1;
            self.result.extra += to;
        }
        &found[to..]
    }

    fn compare(&mut self, found: FoundClick, expected: ExpectedClick, exact: f64) {
        let late = found.at as f64 - exact;
        let miss = |samples: f64| Miss {
            ms: samples / self.hz * MS_PER_SECOND,
            at_seconds: (found.at as f64 - self.first) / self.hz,
        };
        let gap = miss(late - self.late);
        let position = miss(late);
        self.result.worst_gap.keep_worst(gap);
        self.result.worst_position.keep_worst(position);
        self.total_gap_error_ms += gap.ms.abs();
        self.matched += 1;
        if found.accented != expected.accented {
            self.result.wrong_sound += 1;
        }
        let sound = usize::from(found.accented);
        let first = self.first_by_sound[sound].get_or_insert(position);
        self.result.drift_ms = position.ms - first.ms;
        self.result.drift_seconds = position.at_seconds - first.at_seconds;
        self.count_dropout(late, sound);
        self.late = late;
    }

    fn count_dropout(&mut self, late: f64, sound: usize) {
        let jump = late - self.late_by_sound[sound].unwrap_or(late);
        if jump.abs() / self.hz * MS_PER_SECOND >= DROPOUT_MS {
            if jump > 0.0 {
                self.result.dropouts += 1;
            }
            // Both sounds moved, and this must not be counted again for the other one.
            for late in self.late_by_sound.iter_mut().flatten() {
                *late += jump;
            }
        }
        self.late_by_sound[sound] = Some(late);
    }
}
