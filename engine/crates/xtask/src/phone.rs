//! Puts the app on the phone, and times the audio callback there.

use std::env;
use std::path::PathBuf;
use std::process::Command;

use crate::commands::{BUILD_ANDROID_APP, Outcome, cargo, flutter, project_dir, run};

pub const PACKAGE: &str = "io.github.sh4dowsix.sh4downome";

/// How cargo-ndk builds for the phone, for Android 8 as the engine is built for the app. It prints
/// one `export NAME="value"` line for each setting.
const PHONE_BUILD_SETTINGS: &[&str] = &["ndk-env", "--target", "arm64-v8a", "--platform", "26"];

/// Optimised, as in the finished app. cargo-ndk's runner copies the test onto the phone, runs it
/// there, deletes it again, and passes its result on.
const CALLBACK_SPEED_CHECK_ON_PHONE: &[&str] = &[
    "test",
    "--target",
    "aarch64-linux-android",
    "--release",
    "--locked",
    "--package",
    "sh4downome-audio",
    "--test",
    "callback_speed",
    "--",
    "--ignored",
    "--nocapture",
];

/// adb names emulators like this, and real phones in other ways.
pub const EMULATOR: &str = "emulator-";

/// Builds the app as it will be released, installs it on the phone, and opens it. The pieces and
/// settings on the phone are kept.
pub fn install() -> Outcome {
    run(&mut flutter(BUILD_ANDROID_APP))?;
    let phone = find_phone()?;
    let app = project_dir().join("app/build/app/outputs/flutter-apk/app-release.apk");
    run(adb(&phone).args(["install", "-r"]).arg(app))?;
    run(adb(&phone).args([
        "shell",
        "am",
        "start",
        "-n",
        &format!("{PACKAGE}/.MainActivity"),
    ]))
}

/// Runs the callback speed test on the phone, with the same limit as on this computer.
pub fn time_callback() -> Outcome {
    let phone = find_phone()?;
    let output = cargo(PHONE_BUILD_SETTINGS)
        .output()
        .map_err(|error| format!("could not start cargo-ndk: {error}"))?;
    if !output.status.success() {
        return Err(format!(
            "cargo-ndk could not say how to build for the phone: {}",
            String::from_utf8_lossy(&output.stderr)
        ));
    }
    let settings = settings_in(&String::from_utf8_lossy(&output.stdout));
    run(cargo(CALLBACK_SPEED_CHECK_ON_PHONE)
        .envs(settings)
        .env("CARGO_NDK_ADB_SERIAL", phone))
}

/// The settings in what `cargo ndk-env` prints. Its values are quoted as Rust strings are. Paths
/// and options need no escapes but `\\` and `\"`.
fn settings_in(printed: &str) -> Vec<(String, String)> {
    printed
        .lines()
        .filter_map(|line| line.strip_prefix("export "))
        .filter_map(|setting| setting.split_once('='))
        .filter_map(|(name, quoted)| {
            let value = quoted.strip_prefix('"')?.strip_suffix('"')?;
            Some((name.to_owned(), unescaped(value)))
        })
        .collect()
}

fn unescaped(value: &str) -> String {
    let mut chars = value.chars();
    let mut plain = String::with_capacity(value.len());
    while let Some(char) = chars.next() {
        let char = if char == '\\' {
            chars.next().unwrap_or(char)
        } else {
            char
        };
        plain.push(char);
    }
    plain
}

pub fn find_phone() -> Result<String, String> {
    if let Some(serial) = env::var_os("ANDROID_SERIAL") {
        return Ok(serial.to_string_lossy().into_owned());
    }
    let output = Command::new(adb_program())
        .arg("devices")
        .output()
        .map_err(|error| format!("could not start adb: {error}"))?;
    phone_in(&String::from_utf8_lossy(&output.stdout))
        .map(str::to_owned)
        .ok_or_else(|| {
            "no phone is connected. Connect it with adb, or name it in ANDROID_SERIAL".to_owned()
        })
}

/// The first phone in what `adb devices` says, that is ready and not an emulator. A phone
/// connected without a cable can be listed twice, under two names.
fn phone_in(devices: &str) -> Option<&str> {
    devices
        .lines()
        .skip(1)
        .filter_map(|line| line.split_once('\t'))
        .find(|(serial, state)| *state == "device" && !serial.starts_with(EMULATOR))
        .map(|(serial, _)| serial)
}

pub fn adb(serial: &str) -> Command {
    let mut command = Command::new(adb_program());
    command.args(["-s", serial]);
    command
}

/// `.cargo/config.toml` says where the Android SDK is.
pub fn adb_program() -> PathBuf {
    PathBuf::from(env::var_os("ANDROID_HOME").unwrap_or_default())
        .join("platform-tools/adb")
        .with_extension(env::consts::EXE_EXTENSION)
}

#[cfg(test)]
mod tests {
    use super::{phone_in, settings_in};

    #[test]
    fn reads_the_settings_for_building_for_the_phone() {
        let printed = "export CC_aarch64_linux_android=\"D:/Android/Sdk/ndk/28/bin/clang\"\n\
                       export CARGO_TARGET_AARCH64_LINUX_ANDROID_RUNNER=\"C:\\\\cargo\\\\cargo-ndk-runner\"\n\
                       export SAYS=\"a \\\"quoted\\\" word\"\n\
                       \n\
                       # To import with bash/zsh/etc:\n\
                       #     source <(cargo ndk-env)\n";
        let expected = [
            (
                "CC_aarch64_linux_android",
                "D:/Android/Sdk/ndk/28/bin/clang",
            ),
            (
                "CARGO_TARGET_AARCH64_LINUX_ANDROID_RUNNER",
                r"C:\cargo\cargo-ndk-runner",
            ),
            ("SAYS", r#"a "quoted" word"#),
        ]
        .map(|(name, value)| (name.to_owned(), value.to_owned()));
        assert_eq!(settings_in(printed), expected);
    }

    #[test]
    fn reads_no_settings_from_nothing() {
        assert!(settings_in("").is_empty());
    }

    #[test]
    fn finds_the_phone_and_not_the_emulator() {
        let devices = "List of devices attached\n\
                       emulator-5554\tdevice\n\
                       192.168.1.79:35183\tdevice\n\
                       adb-3B15B7005VN00000-ytrwpK._adb-tls-connect._tcp\tdevice\n\n";
        assert_eq!(phone_in(devices), Some("192.168.1.79:35183"));
    }

    #[test]
    fn skips_a_phone_that_is_not_ready() {
        let devices = "List of devices attached\n\
                       R5CT1234\tunauthorized\n\
                       192.168.1.79:35183\toffline\n";
        assert_eq!(phone_in(devices), None);
    }

    #[test]
    fn finds_nothing_without_a_phone() {
        assert_eq!(phone_in("List of devices attached\n\n"), None);
        assert_eq!(phone_in(""), None);
    }
}
