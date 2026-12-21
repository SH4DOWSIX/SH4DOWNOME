//! Writes the code that connects Dart to the engine.

use std::env;
use std::ffi::OsString;
use std::path::PathBuf;
use std::process::Command;

use crate::commands::{Outcome, cargo, flutter_bin, project_dir, run};

/// The generator is always the same version as in the bridge's `Cargo.toml` and in
/// `app/pubspec.yaml`. It reads the bridge with `cargo expand`, and would install that for all
/// projects if it were not there.
const TOOLS: [&str; 2] = ["flutter_rust_bridge_codegen@2.13.0", "cargo-expand@1.0.130"];

pub fn generate() -> Outcome {
    // Kept with the build output, so that nothing is installed outside the project.
    let tools = project_dir().join("engine/target/tools");
    run(cargo(&["install", "--locked", "--root"])
        .arg(&tools)
        .args(TOOLS))?;

    let programs = tools.join("bin");
    run(Command::new(programs.join("flutter_rust_bridge_codegen"))
        .arg("generate")
        .current_dir(project_dir().join("engine/crates/bridge"))
        .env("CARGO_INSTALL_ROOT", &tools)
        .env("PATH", path_with([programs, flutter_bin()])?))
}

fn path_with(first: [PathBuf; 2]) -> Result<OsString, String> {
    let path = env::var_os("PATH").unwrap_or_default();
    let folders = first.into_iter().chain(env::split_paths(&path));
    env::join_paths(folders).map_err(|error| error.to_string())
}
