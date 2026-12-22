//! The proof on the phone, until there is a cable to record it. The app checks itself while it
//! plays with the screen off, for 10 minutes with battery saver off and 10 with it on.

use std::fs;
use std::thread;
use std::time::{Duration, Instant};

use crate::commands::{Outcome, project_dir};
use crate::phone::{PACKAGE, adb, find_phone};

/// How long each part of the check lasts, with the screen off.
const ROUND: Duration = Duration::from_secs(10 * 60);
const START_WAIT: Duration = Duration::from_secs(5 * 60);
const LOOK_EVERY: Duration = Duration::from_secs(2);
/// Over Wi-Fi, a phone with its screen off can be slow to answer.
const ANSWER_WAIT: Duration = Duration::from_secs(60);
/// The phone's sound card and this computer have clocks of their own, which differ by far less
/// than this in 10 minutes. The app or its sound stopping would be far longer.
const SOUND_SHORTFALL_ALLOWED: Duration = Duration::from_millis(100);

const REPORT: &str = "docs/timing-reports/phone-screen-off.md";

/// The playback service answers this while playing, and is not there otherwise.
fn service() -> String {
    format!("{PACKAGE}/.PlaybackService")
}

/// What the app says about its sound since it was last asked.
#[derive(Clone, Copy, Debug, PartialEq)]
struct Checkup {
    callbacks: u64,
    sound: Duration,
    worst_share: f64,
    /// The share of its time a callback may take.
    limit: f64,
    slow_callbacks: u64,
    dropouts: u64,
}

/// Ten minutes with the screen off.
#[derive(Clone, Copy, Debug, PartialEq)]
struct Round {
    battery_saver: bool,
    /// Measured on this computer, from asking the app once to asking it again.
    time: Duration,
    /// Nothing if playback had stopped.
    checkup: Option<Checkup>,
}

impl Round {
    fn passes(&self) -> bool {
        self.checkup.is_some_and(|checkup| {
            checkup.dropouts == 0
                && checkup.slow_callbacks == 0
                && checkup.sound + SOUND_SHORTFALL_ALLOWED >= self.time
        })
    }
}

/// Waits for Start on the phone, turns the screen off, and checks. Leaves battery saver as it was.
pub fn prove() -> Outcome {
    let phone = find_phone()?;
    let saver_was_on = battery_saver_is_on(&phone)?;
    println!(
        "\nThis switches battery saver off and on, and has the phone act as if it were not charging.\n\
         It puts both back when it ends. If it is stopped early, run\n\
         \x20   adb shell cmd battery reset\n\
         and set battery saver as it was."
    );
    let rounds = check(&phone);
    let restored = restore(&phone, saver_was_on);
    let rounds = rounds?;
    restored?;

    let words = report(&about_phone(&phone)?, &about_app(&phone)?, &rounds);
    let path = project_dir().join(REPORT);
    fs::write(&path, &words).map_err(|error| format!("could not write {REPORT}: {error}"))?;
    println!("\n{words}\nSaved in {REPORT}. Stop playback on the phone when you like.");
    if rounds.iter().all(Round::passes) {
        Ok(())
    } else {
        Err("the phone did not keep the sound going".to_owned())
    }
}

fn check(phone: &str) -> Result<Vec<Round>, String> {
    wait_until_playing(phone)?;
    shell(phone, &["cmd", "battery", "unplug"])?;
    shell(phone, &["input", "keyevent", "KEYCODE_SLEEP"])?;
    let mut rounds = Vec::new();
    for battery_saver in [false, true] {
        let round = play_round(phone, battery_saver)?;
        println!("{}", round_line(&round));
        let stopped = round.checkup.is_none();
        rounds.push(round);
        if stopped {
            break;
        }
    }
    Ok(rounds)
}

fn wait_until_playing(phone: &str) -> Outcome {
    println!("\nPress Start in SH4DOWNOME on the phone. The check begins when it plays.");
    let began = Instant::now();
    while began.elapsed() < START_WAIT {
        if ask_app(phone)?.is_some() {
            println!("Playing. The screen goes off now.");
            return Ok(());
        }
        thread::sleep(LOOK_EVERY);
    }
    Err("the app did not start playing".to_owned())
}

fn play_round(phone: &str, battery_saver: bool) -> Result<Round, String> {
    set_battery_saver(phone, battery_saver)?;
    let minutes = ROUND.as_secs() / 60;
    let saver = if battery_saver { "on" } else { "off" };
    println!("\n{minutes} minutes with the screen off, battery saver {saver}.");
    // Asking starts the count again, so the round has only what happens from here on.
    let mut round = Round {
        battery_saver,
        time: Duration::ZERO,
        checkup: ask_app(phone)?,
    };
    if round.checkup.is_some() {
        let began = Instant::now();
        // The phone is left alone meanwhile, so that adb does not keep it awake.
        thread::sleep(ROUND);
        round.time = began.elapsed();
        round.checkup = ask_app(phone)?;
    }
    Ok(round)
}

/// Nothing if the app is not playing.
fn ask_app(phone: &str) -> Result<Option<Checkup>, String> {
    let service = service();
    let began = Instant::now();
    loop {
        match shell(phone, &["dumpsys", "activity", "service", &service]) {
            Ok(dump) => return checkup_in(&dump),
            Err(problem) if began.elapsed() > ANSWER_WAIT => return Err(problem),
            Err(_) => thread::sleep(LOOK_EVERY),
        }
    }
}

/// The app's answer, among what dumpsys adds around it.
fn checkup_in(dump: &str) -> Result<Option<Checkup>, String> {
    let value = |name: &str| {
        dump.lines()
            .filter_map(|line| line.trim().split_once('='))
            .find(|(found, _)| *found == name)
            .map(|(_, value)| value)
    };
    if value("player") != Some("open") {
        return Ok(None);
    }
    let number = |name: &str| {
        value(name)
            .and_then(|value| value.parse::<f64>().ok())
            .ok_or_else(|| format!("the app did not say what its {name} was:\n{dump}"))
    };
    let count = |name: &str| number(name).map(|value| value as u64);
    Ok(Some(Checkup {
        callbacks: count("callbacks")?,
        sound: Duration::from_millis(count("sound_ms")?),
        worst_share: number("worst_share")?,
        limit: number("limit")?,
        slow_callbacks: count("slow_callbacks")?,
        dropouts: count("dropouts")?,
    }))
}

fn battery_saver_is_on(phone: &str) -> Result<bool, String> {
    Ok(shell(phone, &["settings", "get", "global", "low_power"])?.trim() == "1")
}

/// Android switches battery saver off while charging, which is why the phone acts as if it was not.
fn set_battery_saver(phone: &str, on: bool) -> Outcome {
    shell(
        phone,
        &["cmd", "power", "set-mode", if on { "1" } else { "0" }],
    )?;
    if battery_saver_is_on(phone)? == on {
        Ok(())
    } else {
        Err(format!(
            "battery saver could not be switched {}",
            if on { "on" } else { "off" }
        ))
    }
}

/// Both, even if one fails.
fn restore(phone: &str, saver_was_on: bool) -> Outcome {
    let charging = shell(phone, &["cmd", "battery", "reset"]).map(drop);
    let saver = set_battery_saver(phone, saver_was_on);
    charging.and(saver)
}

fn about_phone(phone: &str) -> Result<String, String> {
    let said = shell(
        phone,
        &[
            "getprop ro.product.manufacturer; getprop ro.product.model; \
             getprop ro.build.version.release",
        ],
    )?;
    let [maker, model, android] = [0, 1, 2].map(|line| said.lines().nth(line).unwrap_or("?"));
    Ok(format!("{maker} {model}, Android {android}"))
}

/// The version installed, and when, since the phone may have an older build than this computer.
fn about_app(phone: &str) -> Result<String, String> {
    let said = shell(phone, &["dumpsys", "package", PACKAGE])?;
    let value = |name: &str| {
        said.lines()
            .find_map(|line| line.trim().strip_prefix(name))
            .unwrap_or("?")
            .to_owned()
    };
    Ok(format!(
        "SH4DOWNOME app {}, installed {}",
        value("versionName="),
        value("lastUpdateTime=")
    ))
}

/// Runs a command on the phone, and gives what it printed.
fn shell(phone: &str, args: &[&str]) -> Result<String, String> {
    let output = adb(phone)
        .arg("shell")
        .args(args)
        .output()
        .map_err(|error| format!("could not start adb: {error}"))?;
    if output.status.success() {
        Ok(String::from_utf8_lossy(&output.stdout).into_owned())
    } else {
        Err(format!(
            "the phone did not do `{}`: {}{}",
            args.join(" "),
            String::from_utf8_lossy(&output.stdout),
            String::from_utf8_lossy(&output.stderr)
        ))
    }
}

fn round_line(round: &Round) -> String {
    let saver = if round.battery_saver { "on" } else { "off" };
    let result = if round.passes() { "pass" } else { "FAIL" };
    match round.checkup {
        Some(checkup) => format!(
            "Battery saver {saver}: {result}. {} of sound in {}, {} dropouts, slowest callback {:.1}%",
            seconds(checkup.sound),
            seconds(round.time),
            checkup.dropouts,
            checkup.worst_share * 100.0
        ),
        None => format!("Battery saver {saver}: {result}. Playback stopped"),
    }
}

fn report(phone: &str, app: &str, rounds: &[Round]) -> String {
    let result = if rounds.iter().all(Round::passes) {
        "**Pass**"
    } else {
        "**Fail**"
    };
    let mut words = format!(
        "# Phone, screen off\n\
         \n\
         Checked by the app itself with `cargo xtask phone proof`, until there is a cable to record the phone.\n\
         \n\
         | | |\n\
         |---|---|\n\
         | Result | {result} |\n\
         | Phone | {phone}, acting as if not charging |\n\
         | App | {app} |\n\
         | Played | whatever was started on the phone: not recorded |\n\
         | Sound compared with the recording | not tested |\n\
         \n\
         | Battery saver | Time | Sound made | Callbacks | Slowest callback | Over the limit | Dropouts | Result |\n\
         |---|---|---|---|---|---|---|---|\n"
    );
    for round in rounds {
        words.push_str(&report_row(round));
    }
    words
}

fn report_row(round: &Round) -> String {
    let saver = if round.battery_saver { "On" } else { "Off" };
    let result = if round.passes() { "Pass" } else { "Fail" };
    match round.checkup {
        Some(checkup) => format!(
            "| {saver} | {} | {} | {} | {:.1}% | {} of more than {:.0}% | {} | {result} |\n",
            seconds(round.time),
            seconds(checkup.sound),
            checkup.callbacks,
            checkup.worst_share * 100.0,
            checkup.slow_callbacks,
            checkup.limit * 100.0,
            checkup.dropouts,
        ),
        None => format!("| {saver} | playback stopped | | | | | | {result} |\n"),
    }
}

fn seconds(time: Duration) -> String {
    format!("{:.1} s", time.as_secs_f64())
}

#[cfg(test)]
mod tests {
    use super::*;

    const DUMP: &str = "\
SERVICE io.github.sh4dowsix.sh4downome/.PlaybackService 5a1c2d8 pid=12345 user=0
  Client:
    player=open
    callbacks=300000
    sound_ms=600012
    worst_share=0.0631
    limit=0.25
    slow_callbacks=0
    dropouts=0
";

    fn good() -> Checkup {
        Checkup {
            callbacks: 300_000,
            sound: Duration::from_millis(600_012),
            worst_share: 0.0631,
            limit: 0.25,
            slow_callbacks: 0,
            dropouts: 0,
        }
    }

    fn round(checkup: Option<Checkup>) -> Round {
        Round {
            battery_saver: false,
            time: Duration::from_secs(600),
            checkup,
        }
    }

    #[test]
    fn reads_the_apps_answer_among_what_dumpsys_adds() {
        assert_eq!(checkup_in(DUMP), Ok(Some(good())));
    }

    #[test]
    fn reads_that_the_app_is_not_playing() {
        assert_eq!(
            checkup_in("No services match: io.github.sh4dowsix.sh4downome\n"),
            Ok(None)
        );
        assert_eq!(checkup_in("  Client:\n    player=none\n"), Ok(None));
    }

    #[test]
    fn an_answer_with_something_missing_is_an_error() {
        let missing = DUMP.replace("    dropouts=0\n", "");
        assert!(checkup_in(&missing).is_err());
    }

    #[test]
    fn passes_with_all_the_sound_and_nothing_wrong() {
        assert!(round(Some(good())).passes());
    }

    #[test]
    fn fails_with_a_dropout_or_a_slow_callback() {
        let dropout = Checkup {
            dropouts: 1,
            ..good()
        };
        let slow = Checkup {
            slow_callbacks: 1,
            ..good()
        };
        assert!(!round(Some(dropout)).passes());
        assert!(!round(Some(slow)).passes());
    }

    #[test]
    fn fails_when_sound_is_missing() {
        let short = Checkup {
            sound: Duration::from_millis(599_800),
            ..good()
        };
        let close = Checkup {
            sound: Duration::from_millis(599_950),
            ..good()
        };
        assert!(!round(Some(short)).passes());
        assert!(round(Some(close)).passes());
    }

    #[test]
    fn fails_when_playback_stopped() {
        assert!(!round(None).passes());
    }

    #[test]
    fn reports_each_round() {
        let rounds = [
            round(Some(good())),
            Round {
                battery_saver: true,
                ..round(None)
            },
        ];
        let words = report(
            "OnePlus CPH2747, Android 17",
            "SH4DOWNOME app 0.1.0",
            &rounds,
        );
        assert!(words.contains("| Result | **Fail** |"));
        assert!(words.contains(
            "| Off | 600.0 s | 600.0 s | 300000 | 6.3% | 0 of more than 25% | 0 | Pass |"
        ));
        assert!(words.contains("| On | playback stopped | | | | | | Fail |"));
    }
}
