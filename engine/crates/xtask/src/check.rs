//! Every check.

use std::env;
use std::thread;

use crate::commands::{
    BUILD_ANDROID_APP, BUILD_APP, Outcome, cargo, dart, flutter, gradle, run, run_quietly,
};

const ENGINE_CHECKS: [&[&str]; 4] = [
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
    // For the phone as well, because part of the engine is only built there.
    &[
        "ndk",
        "--target",
        "arm64-v8a",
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

/// The app's tests use the real engine, from the library this makes.
const BUILD_ENGINE_FOR_APP_TESTS: &[&str] =
    &["build", "--locked", "--package", "sh4downome-bridge"];

const GET_PACKAGES: &[&str] = &["pub", "get", "--enforce-lockfile"];
const DART_FORMAT: &[&str] = &["format", "--output=none", "--set-exit-if-changed", "."];
const ANALYZE: &[&str] = &["analyze", "--no-pub"];
const APP_TESTS: &[&str] = &["test", "--no-pub"];
/// The app's own Android code, such as what stops playback for a phone call.
const ANDROID_TESTS: &[&str] = &[":app:testDebugUnitTest", "--console=plain"];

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

pub fn run_all() -> Outcome {
    // Side by side, because neither needs the other.
    let (engine, app) = thread::scope(|scope| {
        let app = scope.spawn(check_app);
        (check_engine(), app.join())
    });
    engine?;
    app.map_err(|_| "the app checks ended unexpectedly")??;

    if env::var_os("GITHUB_ACTIONS").is_some() {
        println!("\nNot tested here: the speed of the audio callback.");
    } else {
        // Alone, so that nothing else slows it down.
        run(&mut cargo(CALLBACK_SPEED_CHECK))?;
    }
    println!("\nAll checks passed.");
    Ok(())
}

fn check_engine() -> Outcome {
    ENGINE_CHECKS
        .into_iter()
        .try_for_each(|check| run_quietly(&mut cargo(check)))
}

fn check_app() -> Outcome {
    run_quietly(&mut flutter(GET_PACKAGES))?;
    run_quietly(&mut dart(DART_FORMAT))?;
    run_quietly(&mut flutter(ANALYZE))?;
    run_quietly(&mut cargo(BUILD_ENGINE_FOR_APP_TESTS))?;
    run_quietly(&mut flutter(APP_TESTS))?;
    run_quietly(&mut flutter(BUILD_APP))?;
    run_quietly(&mut flutter(BUILD_ANDROID_APP))?;
    run_quietly(&mut gradle(ANDROID_TESTS))
}
