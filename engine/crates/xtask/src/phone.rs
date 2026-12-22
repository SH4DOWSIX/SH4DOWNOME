//! Puts the app on the phone.

use std::env;
use std::path::PathBuf;
use std::process::Command;

use crate::commands::{BUILD_ANDROID_APP, Outcome, flutter, project_dir, run};

const PACKAGE: &str = "io.github.sh4dowsix.sh4downome";

/// adb names emulators like this, and real phones in other ways.
const EMULATOR: &str = "emulator-";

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

fn find_phone() -> Result<String, String> {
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

fn adb(serial: &str) -> Command {
    let mut command = Command::new(adb_program());
    command.args(["-s", serial]);
    command
}

/// `.cargo/config.toml` says where the Android SDK is.
fn adb_program() -> PathBuf {
    PathBuf::from(env::var_os("ANDROID_HOME").unwrap_or_default())
        .join("platform-tools/adb")
        .with_extension(env::consts::EXE_EXTENSION)
}

#[cfg(test)]
mod tests {
    use super::phone_in;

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
