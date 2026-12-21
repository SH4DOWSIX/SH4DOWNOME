//! What is measured, and what else the computer has to do meanwhile.

use std::hint;
use std::process::Command;
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread;

/// Such as `engine 0.1.0 (11d3078)`.
pub fn this_version() -> String {
    let git = |args: &[&str]| {
        let output = Command::new("git")
            .args(args)
            .current_dir(env!("CARGO_MANIFEST_DIR"))
            .output()
            .ok()?;
        Some(String::from_utf8_lossy(&output.stdout).trim().to_owned())
    };
    let commit = git(&["rev-parse", "--short", "HEAD"]).unwrap_or_default();
    let is_changed = git(&["status", "--porcelain", "--", ".."]).is_none_or(|out| !out.is_empty());
    let changes = if is_changed { " with changes" } else { "" };
    format!("engine {} ({commit}{changes})", env!("CARGO_PKG_VERSION"))
}

/// Keeps every processor core busy until it is dropped.
pub struct BusyComputer {
    stop: Arc<AtomicBool>,
}

impl BusyComputer {
    pub fn start() -> Self {
        let stop = Arc::new(AtomicBool::new(false));
        for _ in 0..thread::available_parallelism().map_or(1, usize::from) {
            let stop = stop.clone();
            thread::spawn(move || {
                while !stop.load(Ordering::Relaxed) {
                    hint::spin_loop();
                }
            });
        }
        Self { stop }
    }
}

impl Drop for BusyComputer {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::Relaxed);
    }
}
