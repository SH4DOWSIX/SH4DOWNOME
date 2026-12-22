//! Project tasks. `cargo xtask check` runs every check, here and on GitHub.

mod bridge;
mod check;
mod commands;
mod phone;
mod proof;
mod release;
mod whole_app;

use std::process::{Command, ExitCode};

use commands::{Outcome, project_dir, run};

const HELP: &str = "\
usage:
  cargo xtask check     run every check
  cargo xtask app       build the app and open it
  cargo xtask phone     build the app for Android, install it on the phone and open it
  cargo xtask phone speed
                        time the audio callback on the phone, as check does on this computer
  cargo xtask phone proof
                        have the app check its sound while it plays with the screen off, for 10
                        minutes with battery saver off and 10 with it on
  cargo xtask whole-app
                        the whole-app tests on this computer. They open a window for a few seconds
  cargo xtask whole-app emulator
                        the same on an Android emulator that is already running
  cargo xtask gallery   show the app's shared parts on their own
  cargo xtask release   build a release: the Windows zip and the APK signed with the release key,
                        in build/release
  cargo xtask release <tag>
                        the same, after making sure that the tag, such as v5.0.0, is this version's
  cargo xtask bridge    write the generated code again, after changing api.rs or section.rs in engine/crates/bridge/src";

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let outcome = match args[..] {
        ["check"] => check::run_all(),
        ["app"] => open_app(),
        ["phone"] => phone::install(),
        ["phone", "speed"] => phone::time_callback(),
        ["phone", "proof"] => proof::prove(),
        ["whole-app"] => whole_app::on_windows(),
        ["whole-app", "emulator"] => whole_app::on_emulator(),
        ["gallery"] => run(&mut commands::flutter(commands::RUN_GALLERY)),
        ["release"] => release::build(None),
        ["release", tag] => release::build(Some(tag)),
        ["bridge"] => bridge::generate(),
        _ => {
            eprintln!("{HELP}");
            return ExitCode::FAILURE;
        }
    };
    match outcome {
        Ok(()) => ExitCode::SUCCESS,
        Err(problem) => {
            eprintln!("\nFailed: {problem}");
            ExitCode::FAILURE
        }
    }
}

/// Opens the finished app, and leaves it open.
fn open_app() -> Outcome {
    run(&mut commands::flutter(commands::BUILD_APP))?;
    let app = project_dir().join("app/build/windows/x64/runner/Release/sh4downome.exe");
    println!("\nOpening {}", app.display());
    Command::new(&app)
        .spawn()
        .map(drop)
        .map_err(|error| format!("could not open {}: {error}", app.display()))
}
