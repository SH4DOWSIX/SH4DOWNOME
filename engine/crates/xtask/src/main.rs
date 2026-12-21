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

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args != ["check"] {
        eprintln!("usage: cargo xtask check");
        return ExitCode::FAILURE;
    }

    for check in ENGINE_CHECKS {
        if let Err(problem) = run_cargo(check) {
            eprintln!("\nCheck failed: {problem}");
            return ExitCode::FAILURE;
        }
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
