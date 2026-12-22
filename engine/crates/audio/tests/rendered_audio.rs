//! Finds the clicks in the rendered sound itself, and checks where they are and how they sound.

mod common;

use common::{
    RATES, biggest_step, custom, delay, densest, exact_sample, find_attacks, mixer, peak, quarters,
    render, render_in_blocks, sixty_fourths, sounds,
};
use sh4downome_audio::{ClickSounds, SoundSet};
use sh4downome_core::{NoteValue, Practice, Stroke, TransportEvent};

/// The loudest sample the limiter lets through, with room for the last digit.
const CEILING: f32 = 0.950_001;
const STOP_FADE_MS: usize = 5;

#[test]
fn attacks_are_on_the_calculated_sample_for_every_sound_set() {
    const BPM: u16 = 97;
    for hz in RATES {
        for set in SoundSet::ALL {
            // At full volume the limiter is at work as well.
            for percent in [100, 30] {
                let mut mixer = mixer(hz, set, percent, quarters(&[0, 2]), BPM);
                mixer.start(Practice::default());
                let sound = render(&mut mixer, exact_sample(5, 1, BPM, hz));
                let expected: Vec<usize> = (0..5)
                    .map(|beat| exact_sample(beat, 1, BPM, hz) + delay(hz))
                    .collect();
                assert_eq!(find_attacks(&sound, hz), expected, "{set:?} at {hz} Hz");
            }
        }
    }
}

#[test]
fn accents_and_normal_clicks_line_up() {
    const LIMIT_SECONDS: f64 = 0.000_1;
    for hz in RATES {
        for set in SoundSet::ALL {
            let first_attack = |accented: &[u8]| {
                let mut mixer = mixer(hz, set, 90, quarters(accented), 60);
                mixer.start(Practice::default());
                find_attacks(&render(&mut mixer, hz as usize / 2), hz)[0]
            };
            let apart = first_attack(&[0]).abs_diff(first_attack(&[]));
            assert!(
                apart as f64 / f64::from(hz) <= LIMIT_SECONDS,
                "{set:?} at {hz} Hz: {apart} samples apart"
            );
        }
    }
}

#[test]
fn events_are_reported_for_the_sample_where_they_are_heard() {
    let hz = 48_000;
    let bar = custom(
        NoteValue::Half,
        &[Stroke::Normal, Stroke::Rest, Stroke::Accent],
    );
    let mut mixer = mixer(hz, SoundSet::Drum, 90, bar, 130);
    // Playback rarely starts at the first sample the mixer makes.
    render(&mut mixer, 12_345);
    mixer.start(Practice::default());
    let (sound, events) = render_in_blocks(&mut mixer, 400_000, std::iter::repeat(441));

    let heard: Vec<usize> = events
        .iter()
        .filter(|event| {
            matches!(event.event, TransportEvent::Note(note) if note.stroke != Stroke::Rest)
        })
        .map(|event| event.heard_at.0 as usize - 12_345)
        .collect();
    assert_eq!(find_attacks(&sound, hz), heard);
    assert!(events.len() > heard.len());
}

#[test]
fn the_block_size_changes_nothing() {
    const LENGTH: usize = 60_000;
    let play = |sizes: &mut dyn Iterator<Item = usize>| {
        let mut mixer = mixer(44_100, SoundSet::Metal, 100, densest(), 299);
        mixer.start(Practice {
            count_in: true,
            timer_seconds: std::num::NonZeroU32::new(1),
            speed_trainer: None,
        });
        render_in_blocks(&mut mixer, LENGTH, sizes)
    };

    let expected = play(&mut std::iter::once(LENGTH));
    assert!(peak(&expected.0) > 0.5);
    for size in [
        1, 2, 3, 7, 64, 127, 128, 441, 480, 512, 1_000, 1_024, 4_096, 8_191, 8_192,
    ] {
        assert!(play(&mut std::iter::repeat(size)) == expected, "{size}");
    }
    // Sizes that keep changing, from all over the range, and different ones each time.
    for first in 0..14 {
        let mut sizes = (0..8_192).map(|n| 1 + (first * 599 + n * 3_001) % 8_192);
        assert!(play(&mut sizes) == expected, "jumbled from {first}");
    }
}

/// Every click added together, without a limiter.
fn plain_sum(
    sounds: &ClickSounds,
    set: SoundSet,
    clicks: &[(usize, bool)],
    len: usize,
) -> Vec<f32> {
    let mut sum = vec![0.0; len];
    for &(start, accented) in clicks {
        let click = if accented {
            sounds.accent(set)
        } else {
            sounds.normal(set)
        };
        for (total, sample) in sum[start.min(len)..].iter_mut().zip(click) {
            *total += sample;
        }
    }
    sum
}

/// Clicks on every 64th note at 300 BPM.
fn sixty_fourth_clicks(hz: u32, len: usize) -> Vec<(usize, bool)> {
    (0..)
        .map(|note| (exact_sample(note, 16, 300, hz), note % 4 == 0))
        .take_while(|&(start, _)| start < len)
        .collect()
}

/// Clicks of a 16:15 polyrhythm on every beat at 300 BPM.
fn densest_clicks(hz: u32, len: usize) -> Vec<(usize, bool)> {
    let main = (0..).map(|n| (exact_sample(n, 16, 300, hz), true));
    let secondary = (0..)
        .filter(|n| n % 15 != 0)
        .map(|n| (exact_sample(n, 15, 300, hz), false));
    main.take_while(|&(start, _)| start < len)
        .chain(secondary.take_while(|&(start, _)| start < len))
        .collect()
}

#[test]
fn overlapping_clicks_are_all_heard_in_full() {
    let hz = 48_000;
    let len = hz as usize;
    for set in SoundSet::ALL {
        for (bar, clicks) in [
            (sixty_fourths(), sixty_fourth_clicks(hz, len)),
            (densest(), densest_clicks(hz, len)),
        ] {
            // Quiet enough to leave the limiter out of it.
            let mut mixer = mixer(hz, set, 5, bar, 300);
            mixer.start(Practice::default());
            let sound = render(&mut mixer, len);
            let expected = plain_sum(sounds(hz), set, &clicks, len);
            for (out, sum) in sound[delay(hz)..].iter().zip(&expected) {
                assert!((out - sum * 0.05).abs() < 0.000_01, "{set:?}");
            }
        }
    }
}

#[test]
fn overlapping_clicks_do_not_distort() {
    let hz = 48_000;
    let len = hz as usize;
    // Turning down over 2 ms or longer cannot be heard as distortion.
    let fastest_change = 1.0 / (delay(hz) + 1) as f32;
    let mut limited = 0;
    for set in SoundSet::ALL {
        for (bar, clicks) in [
            (sixty_fourths(), sixty_fourth_clicks(hz, len)),
            (densest(), densest_clicks(hz, len)),
        ] {
            let mut mixer = mixer(hz, set, 100, bar, 300);
            mixer.start(Practice::default());
            let sound = render(&mut mixer, len);
            let unlimited = plain_sum(sounds(hz), set, &clicks, len);
            assert!(peak(&sound) <= CEILING, "{set:?}");
            if peak(&unlimited) <= CEILING {
                // The sounds are levelled, so some sets never need the limiter. Those pass as
                // they are.
                for (out, sum) in sound[delay(hz)..].iter().zip(&unlimited) {
                    assert!((out - sum).abs() < 0.000_01, "{set:?}");
                }
                continue;
            }
            if peak(&unlimited) > 1.0 {
                limited += 1;
            }

            // The sound keeps its shape: it is the plain sum, turned down smoothly.
            let mut last: Option<(usize, f32)> = None;
            for (at, (out, sum)) in sound[delay(hz)..].iter().zip(&unlimited).enumerate() {
                if sum.abs() < 0.01 {
                    continue;
                }
                let gain = out / sum;
                assert!((0.0..=1.000_1).contains(&gain), "{set:?}: gain {gain}");
                if let Some((before, last_gain)) = last {
                    let most = fastest_change * (at - before) as f32 + 0.000_1;
                    assert!((gain - last_gain).abs() <= most, "{set:?} at {at}");
                }
                last = Some((at, gain));
            }
        }
    }
    assert!(
        limited > 0,
        "no sound set goes over full scale, so the limiter is not tested"
    );
}

/// Stops 64th notes at 300 BPM after this many samples, and gives what comes out after that.
fn stopped(hz: u32, set: SoundSet, percent: u8, stop_at: usize) -> Vec<f32> {
    let mut mixer = mixer(hz, set, percent, sixty_fourths(), 300);
    mixer.start(Practice::default());
    render(&mut mixer, stop_at);
    mixer.stop();
    assert!(!mixer.is_playing());
    render(&mut mixer, 2_000)
}

#[test]
fn stopping_fades_evenly_to_silence_without_a_pop() {
    const LENGTH: usize = 12_000;
    let hz = 48_000;
    let fade = hz as usize * STOP_FADE_MS / 1_000;
    for set in SoundSet::ALL {
        for stop_at in (5_000..8_000).step_by(379) {
            let clicks = sixty_fourth_clicks(hz, stop_at);
            let plain = plain_sum(sounds(hz), set, &clicks, LENGTH);
            let faded: Vec<f32> = plain[stop_at..stop_at + fade]
                .iter()
                .enumerate()
                .map(|(at, sample)| sample * (fade - 1 - at) as f32 / fade as f32)
                .collect();

            // Quiet enough to leave the limiter out of it, so the fade itself can be compared.
            let quiet = stopped(hz, set, 5, stop_at);
            for (out, sample) in quiet[delay(hz)..].iter().zip(&faded) {
                assert!((out - sample * 0.05).abs() < 0.000_01, "{set:?}");
            }

            // At full volume, no jump is bigger than the clicks and a smooth limiter can make.
            let loud = stopped(hz, set, 100, stop_at);
            let still_heard = &plain[stop_at - delay(hz)..stop_at + fade];
            let smooth_change = 1.0 / fade as f32 + 1.0 / (delay(hz) + 1) as f32;
            let most = biggest_step(still_heard) + peak(still_heard) * smooth_change;
            assert!(biggest_step(&loud) <= most, "{set:?} at {stop_at}");

            for sound in [quiet, loud] {
                assert_eq!(peak(&sound[delay(hz) + fade - 1..]), 0.0, "{set:?}");
            }
        }
    }
}
