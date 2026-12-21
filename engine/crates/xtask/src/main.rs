//! Project tasks. `cargo xtask check` runs every check, here and on GitHub.

use std::path::Path;
use std::process::{Command, ExitCode};

/// The cargo commands that make up the checks, in the order they run.
const ENGINE_CHECKS: [&[&str]; 3] = [
    &["fmt", "--all", "--check"],
    &[
        "clippy",
        "--workspace",
        "--all-targets",
        "--locked",
        "--",
        "--deny",
        "warnings",
    ],
    &["test", "--workspace", "--locked"],
];

/// Timed on a real computer only, because GitHub's shared machines are too uneven. Optimised, as in
/// the finished app.
const CALLBACK_SPEED_CHECK: &[&str] = &[
    "test",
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

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args != ["check"] {
        eprintln!("usage: cargo xtask check");
        return ExitCode::FAILURE;
    }

    let on_github = std::env::var_os("GITHUB_ACTIONS").is_some();
    let timed_check = (!on_github).then_some(CALLBACK_SPEED_CHECK);
    for check in ENGINE_CHECKS.into_iter().chain(timed_check) {
        if let Err(problem) = run_cargo(check) {
            eprintln!("\nCheck failed: {problem}");
            return ExitCode::FAILURE;
        }
    }
    if on_github {
        println!("\nNot tested here: the speed of the audio callback.");
    }
    println!("\nAll checks passed.");
    ExitCode::SUCCESS
}

/// Runs cargo in the engine workspace, showing its output as it happens.
fn run_cargo(args: &[&str]) -> Result<(), String> {
    let command_line = format!("cargo {}", args.join(" "));
    println!("\n> {command_line}");

    let engine_dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
    let status = Command::new("cargo")
        .args(args)
        .current_dir(engine_dir)
        .status()
        .map_err(|error| format!("could not start `{command_line}`: {error}"))?;

    if status.success() {
        Ok(())
    } else {
        Err(format!("`{command_line}`"))
    }
}
