//! The whole-app tests: the app with the real engine and files of its own, on Windows or on an
//! Android emulator.

use std::env;
use std::process::Command;

use crate::commands::{Outcome, flutter, run};
use crate::phone::{EMULATOR, adb_program};

const WHOLE_APP_TESTS: &[&str] = &["test", "integration_test", "--device-id"];

/// Where the Windows program keeps its window places during the tests, in place of `APPDATA`.
/// The test checks for it, so that it is never run against the user's own folder.
const WINDOWS_FOLDER: &str = "sh4downome whole app";

/// Opens a window of the app on this computer for a few seconds.
pub fn on_windows() -> Outcome {
    let folder = env::temp_dir().join(WINDOWS_FOLDER);
    std::fs::create_dir_all(&folder)
        .map_err(|error| format!("could not make {}: {error}", folder.display()))?;
    run(flutter(WHOLE_APP_TESTS)
        .arg("windows")
        .env("APPDATA", folder))
}

/// On an emulator that is already running. It is never started from here, and the phone is
/// never used.
pub fn on_emulator() -> Outcome {
    let output = Command::new(adb_program())
        .arg("devices")
        .output()
        .map_err(|error| format!("could not start adb: {error}"))?;
    let emulator = emulator_in(&String::from_utf8_lossy(&output.stdout))
        .ok_or("no emulator is running. Start one first")?
        .to_owned();
    run(flutter(WHOLE_APP_TESTS).arg(emulator))
}

/// The first emulator in what `adb devices` says, that is ready.
fn emulator_in(devices: &str) -> Option<&str> {
    devices
        .lines()
        .skip(1)
        .filter_map(|line| line.split_once('\t'))
        .find(|(serial, state)| *state == "device" && serial.starts_with(EMULATOR))
        .map(|(serial, _)| serial)
}

#[cfg(test)]
mod tests {
    use super::emulator_in;

    #[test]
    fn finds_the_emulator_and_not_the_phone() {
        let devices = "List of devices attached\n\
                       192.168.1.79:35183\tdevice\n\
                       emulator-5556\toffline\n\
                       emulator-5554\tdevice\n\n";
        assert_eq!(emulator_in(devices), Some("emulator-5554"));
    }

    #[test]
    fn finds_nothing_without_an_emulator() {
        assert_eq!(
            emulator_in("List of devices attached\n192.168.1.79:35183\tdevice\n"),
            None
        );
        assert_eq!(emulator_in(""), None);
    }
}
