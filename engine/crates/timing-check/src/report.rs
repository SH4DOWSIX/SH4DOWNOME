//! Writes measurements down, as measured.

use std::fmt::Write as _;
use std::fs;
use std::io;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use crate::measure::{Measurement, Miss};

const NOT_TESTED: &str = "not tested";
const SECONDS_PER_DAY: u64 = 86_400;

/// How a measurement was made.
#[derive(Clone, Debug, Default)]
pub struct Circumstances {
    /// The program that played, and its version.
    pub app: String,
    /// Empty if no sound device was involved.
    pub device: String,
    pub settings: String,
    /// What else the computer was doing.
    pub load: String,
    /// How much faster the sound card runs than the computer's clock.
    pub sound_card_ppm: Option<f64>,
    /// Why the measurement ended before it should have.
    pub ended_early: Option<String>,
}

/// Everything that keeps this from being a pass.
pub fn problems(run: &Circumstances, found: &Measurement) -> Vec<String> {
    let mut problems = found.problems();
    problems.extend(run.ended_early.clone());
    problems
}

/// The whole report, as Markdown.
pub fn write(run: &Circumstances, found: &Measurement) -> String {
    let problems = problems(run, found);
    let result = if problems.is_empty() {
        "**Pass**".to_owned()
    } else {
        format!("**Fail**: {}", problems.join("; "))
    };
    let or_not_tested = |text: &str| {
        if text.is_empty() {
            NOT_TESTED.to_owned()
        } else {
            text.to_owned()
        }
    };
    let mut rows = vec![
        ("Result", result),
        ("Date", today()),
        ("App", run.app.clone()),
        ("Device", or_not_tested(&run.device)),
        ("Settings", run.settings.clone()),
        ("Computer load", or_not_tested(&run.load)),
        ("Length", length(found.seconds)),
    ];
    rows.extend(measured_rows(found));
    let clock = run.sound_card_ppm.map_or(NOT_TESTED.to_owned(), |ppm| {
        format!("{ppm:+.1} parts per million. Not an error: it moves every click by the same share")
    });
    rows.push(("Sound card compared with the computer's clock", clock));

    let mut report = "| | |\n|---|---|\n".to_owned();
    for (name, value) in rows {
        let _ = writeln!(report, "| {name} | {value} |");
    }
    report
}

fn measured_rows(found: &Measurement) -> Vec<(&'static str, String)> {
    if found.expected < 2 {
        return vec![("Timing", NOT_TESTED.to_owned())];
    }
    let miss = |miss: Miss| {
        format!(
            "{}, {} into the recording",
            offset(found, miss.ms),
            length(miss.at_seconds)
        )
    };
    vec![
        ("Clicks expected", found.expected.to_string()),
        ("Worst gap", miss(found.worst_gap)),
        (
            "Average gap",
            format!("off by {:.4} ms", found.average_gap_error_ms),
        ),
        ("Worst position", miss(found.worst_position)),
        (
            "Drift",
            format!(
                "{} at the last click, {:+.1} ms an hour",
                offset(found, found.drift_ms),
                found.drift_ms_per_hour()
            ),
        ),
        (
            "Normal clicks compared with accents",
            found
                .normal_after_accent_ms
                .map_or(NOT_TESTED.to_owned(), |ms| offset(found, ms)),
        ),
        ("Dropouts", found.dropouts.to_string()),
        ("Missing clicks", found.missing.to_string()),
        ("Extra clicks", found.extra.to_string()),
        ("Clicks with the wrong sound", found.wrong_sound.to_string()),
        (
            "Other loud sounds",
            found
                .strange_sounds
                .map_or(NOT_TESTED.to_owned(), |count| count.to_string()),
        ),
        (
            "Loudest sound besides the clicks",
            found
                .loudest_leftover
                .map_or(NOT_TESTED.to_owned(), |level| {
                    format!("{:.2}% of a click", level * 100.0)
                }),
        ),
        (
            "Interruptions of the recording",
            found.interruptions.to_string(),
        ),
    ]
}

/// Such as `+0.0104 ms (+0.5 samples)`.
pub fn offset(found: &Measurement, ms: f64) -> String {
    format!("{ms:+.4} ms ({:+.1} samples)", found.in_samples(ms))
}

fn length(seconds: f64) -> String {
    let whole = seconds as u64;
    let (hours, minutes) = (whole / 3_600, whole / 60 % 60);
    if hours > 0 {
        format!("{hours} h {minutes} min")
    } else if minutes > 0 {
        format!("{minutes} min {} s", whole % 60)
    } else {
        format!("{seconds:.1} s")
    }
}

/// Saves a report in docs/timing-reports, and gives its path.
pub fn save(name: &str, title: &str, report: &str) -> io::Result<PathBuf> {
    let folder = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../../docs/timing-reports");
    fs::create_dir_all(&folder)?;
    let path = folder.join(file_name(name));
    fs::write(&path, format!("# {title}\n\n{report}"))?;
    path.canonicalize()
}

/// The report's file name. A name may hold dots, as a version number does.
fn file_name(name: &str) -> String {
    format!("{name}.md")
}

pub fn today() -> String {
    let since_1970 = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default();
    date(since_1970.as_secs() / SECONDS_PER_DAY)
}

/// The date this many days after 1 January 1970.
fn date(mut days: u64) -> String {
    let is_leap = |year: u64| {
        year.is_multiple_of(4) && (!year.is_multiple_of(100) || year.is_multiple_of(400))
    };
    let mut year = 1970;
    while days >= 365 + u64::from(is_leap(year)) {
        days -= 365 + u64::from(is_leap(year));
        year += 1;
    }
    let february = 28 + u64::from(is_leap(year));
    let mut month = 1;
    for length in [31, february, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31] {
        if days < length {
            break;
        }
        days -= length;
        month += 1;
    }
    format!("{year}-{month:02}-{:02}", days + 1)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dates_are_right_around_leap_days() {
        assert_eq!(date(0), "1970-01-01");
        assert_eq!(date(11_016), "2000-02-29");
        assert_eq!(date(11_017), "2000-03-01");
        assert_eq!(date(20_818), "2026-12-31");
        assert_eq!(date(20_819), "2027-01-01");
    }

    #[test]
    fn a_name_with_a_version_keeps_all_of_it() {
        assert_eq!(file_name("windows-5.0-default"), "windows-5.0-default.md");
    }

    #[test]
    fn what_was_not_measured_is_written_as_not_tested() {
        let report = write(&Circumstances::default(), &Measurement::default());
        for row in ["Device", "Timing", "Computer load"] {
            assert!(report.contains(&format!("| {row} | not tested |")), "{row}");
        }
        assert!(report.contains("**Fail**"));
    }

    #[test]
    fn a_run_that_ended_early_does_not_pass() {
        let found = Measurement {
            hz: 48_000,
            expected: 100,
            ..Measurement::default()
        };
        let mut run = Circumstances::default();
        assert!(write(&run, &found).contains("**Pass**"));
        run.ended_early = Some("unplugged".to_owned());
        assert!(write(&run, &found).contains("**Fail**: unplugged"));
    }
}
