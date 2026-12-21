//! How long the audio callback takes. Run by `cargo xtask check` on a real computer, optimised.

mod common;

use std::time::{Duration, Instant};

use common::{densest, mixer};
use sh4downome_audio::{Command, Controls, SoundSet, Volume};
use sh4downome_core::{Accents, Practice, Tempo};

/// The share of the available time the callback may use.
const MOST_OF_TIME: f64 = 0.25;

#[test]
#[ignore = "only means something when optimised and on a real computer: cargo xtask check runs it"]
fn the_callback_is_quick_enough_in_the_worst_case() {
    const SECONDS: usize = 20;
    for hz in [44_100, 48_000, 96_000, 192_000] {
        // 10 ms is what Windows usually asks for, and 2 ms is as little as phones do.
        for block_ms in [2, 10] {
            let frames = hz as usize * block_ms / 1_000;
            let available = Duration::from_secs(1) * frames as u32 / hz;
            // The longest sound with the most clicks, so the most that can overlap.
            let mixer = mixer(hz, SoundSet::Wooden3, 100, densest(), 300);
            let (mut controls, mut renderer) = Controls::connect(mixer);
            controls.send(Command::Start(Practice::default()));
            let mut buffer = vec![0.0; 2 * frames];
            let mut worst = Duration::ZERO;
            for block in 0..SECONDS * 1_000 / block_ms {
                // As many commands as one block will take.
                for turn in 0..16 {
                    controls.send(Command::ChangeSection(densest(), Tempo::MAX));
                    controls.send(Command::ChangeTempo(Tempo::MAX));
                    controls.send(Command::ChangeAccents(Accents::NONE.with(turn, true)));
                    let percent = 90 + (block % 11) as u8;
                    controls.send(Command::ChangeVolume(Volume::from_percent(percent)));
                }
                while controls.next_event().is_some() {}
                let begins = Instant::now();
                renderer.fill(&mut buffer, 2, begins);
                worst = worst.max(begins.elapsed());
            }
            let share = worst.as_secs_f64() / available.as_secs_f64();
            println!(
                "{hz} Hz, {block_ms} ms blocks: at most {worst:?}, {:.1}% of the time",
                share * 100.0
            );
            assert!(share < MOST_OF_TIME);
        }
    }
}
