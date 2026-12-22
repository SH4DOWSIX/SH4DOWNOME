//! Starting other programs, and where to find them.

use std::env;
use std::path::PathBuf;
use std::process::Command;

pub type Outcome = Result<(), String>;

/// The app as it will be released.
pub const BUILD_APP: &[&str] = &["build", "windows", "--release"];

/// The same for Android. Gradle builds the engine for it.
pub const BUILD_ANDROID_APP: &[&str] = &["build", "apk", "--release"];

/// While it is open, press `r` to see a change.
pub const RUN_GALLERY: &[&str] = &[
    "run",
    "--device-id",
    "windows",
    "--target",
    "lib/gallery.dart",
];

pub fn project_dir() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .ancestors()
        .nth(3)
        .map_or_else(PathBuf::new, PathBuf::from)
}

pub fn cargo(args: &[&str]) -> Command {
    let mut command = Command::new("cargo");
    command.args(args).current_dir(project_dir().join("engine"));
    command
}

pub fn flutter(args: &[&str]) -> Command {
    let mut command = Command::new(in_flutter("flutter"));
    command.args(args).current_dir(project_dir().join("app"));
    command
}

/// Gradle, for the Android program around the app.
pub fn gradle(args: &[&str]) -> Command {
    let wrapper = if cfg!(windows) {
        "gradlew.bat"
    } else {
        "gradlew"
    };
    let android = project_dir().join("app/android");
    let mut command = Command::new(android.join(wrapper));
    command.args(args).current_dir(android);
    command
}

pub fn dart(args: &[&str]) -> Command {
    let mut command = Command::new(in_flutter("dart"));
    command.args(args).current_dir(project_dir().join("app"));
    command
}

/// The folder with the `flutter` and `dart` commands. `.cargo/config.toml` says where Flutter is.
pub fn flutter_bin() -> PathBuf {
    PathBuf::from(env::var_os("FLUTTER_ROOT").unwrap_or_default()).join("bin")
}

fn in_flutter(program: &str) -> PathBuf {
    let extension = if cfg!(windows) { "bat" } else { "" };
    flutter_bin().join(program).with_extension(extension)
}

/// Runs it, showing its output as it happens.
pub fn run(command: &mut Command) -> Outcome {
    let line = command_line(command);
    println!("\n> {line}");
    let status = command
        .status()
        .map_err(|error| format!("could not start `{line}`: {error}"))?;
    if status.success() {
        Ok(())
    } else {
        Err(format!("`{line}`"))
    }
}

/// Runs it, and shows its output in one piece when it is done. For commands that run side by side.
pub fn run_quietly(command: &mut Command) -> Outcome {
    let line = command_line(command);
    let output = command
        .output()
        .map_err(|error| format!("could not start `{line}`: {error}"))?;
    println!(
        "\n> {line}\n{}{}",
        String::from_utf8_lossy(&output.stdout),
        String::from_utf8_lossy(&output.stderr)
    );
    if output.status.success() {
        Ok(())
    } else {
        Err(format!("`{line}`"))
    }
}

fn command_line(command: &Command) -> String {
    let program = PathBuf::from(command.get_program());
    let name = program.file_stem().unwrap_or_default();
    std::iter::once(name)
        .chain(command.get_args())
        .map(|word| word.to_string_lossy())
        .collect::<Vec<_>>()
        .join(" ")
}
