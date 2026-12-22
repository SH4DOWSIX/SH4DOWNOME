//! Controlling playback from another thread, through the queues, without a sound card.

mod common;

use std::num::NonZeroU32;
use std::thread;
use std::time::{Duration, Instant};

use common::{delay, densest, find_attacks, mixer, quarters, render, sixty_fourths, sounds, tempo};
use sh4downome_audio::{Command, Controls, HeardEvent, PlayerEvent, Renderer, SoundSet, Volume};
use sh4downome_core::{Accents, Practice, TransportEvent};

const HZ: u32 = 48_000;

fn quiet_quarters() -> (Controls, Renderer) {
    Controls::connect(mixer(HZ, SoundSet::Digital, 80, quarters(&[0]), 120))
}

/// What the sound card gets in one channel, when it asks for this many samples at a time.
fn fill_mono(renderer: &mut Renderer, length: usize, block: usize) -> Vec<f32> {
    let mut sound = vec![0.0; length];
    for part in sound.chunks_mut(block) {
        renderer.fill(part, 1, Instant::now());
    }
    sound
}

fn events(controls: &mut Controls) -> Vec<HeardEvent> {
    std::iter::from_fn(|| controls.next_event())
        .map(|event| match event {
            PlayerEvent::Heard(heard) => heard,
            other => panic!("unexpected {other:?}"),
        })
        .collect()
}

#[test]
fn the_sound_card_gets_the_mixers_sound_on_the_front_speakers() {
    let mut alone = mixer(HZ, SoundSet::Digital, 80, quarters(&[0]), 120);
    alone.start(Practice::default());
    let expected = render(&mut alone, 60_000);

    for channels in [1, 2, 6] {
        for frames in [1, 479, 480, 512, 513, 8_192] {
            let (mut controls, mut renderer) = quiet_quarters();
            controls.send(Command::Start(Practice::default()));
            // Anything left in the buffer must be replaced.
            let mut buffer = vec![9.0; expected.len() * channels];
            for block in buffer.chunks_mut(frames * channels) {
                renderer.fill(block, channels, Instant::now());
            }
            for (frame, sample) in buffer.chunks(channels).zip(&expected) {
                let front = channels.min(2);
                assert!(frame[..front].iter().all(|out| out == sample));
                assert!(frame[front..].iter().all(|&out| out == 0.0));
            }
        }
    }
}

#[test]
fn events_say_when_they_can_be_heard() {
    let (mut controls, mut renderer) = quiet_quarters();
    controls.send(Command::Start(Practice::default()));
    let begins = Instant::now() + Duration::from_millis(30);
    let mut buffer = [0.0; 2 * 700];
    for block in 0..200_u32 {
        let heard_at = begins + Duration::from_secs(1) * (block * 700) / HZ;
        renderer.fill(&mut buffer, 2, heard_at);
    }
    let events = events(&mut controls);
    assert_eq!(events.len(), 6);
    for (beat, event) in events.iter().enumerate() {
        let sample = (beat * 24_000 + delay(HZ)) as u32;
        let expected = begins + Duration::from_secs(1) * sample / HZ;
        let error = event.heard_at.max(expected) - event.heard_at.min(expected);
        assert!(error < Duration::from_micros(1), "{error:?}");
    }
}

#[test]
fn every_command_reaches_the_mixer() {
    let (mut controls, mut renderer) = quiet_quarters();
    let mut direct = mixer(HZ, SoundSet::Digital, 80, quarters(&[0]), 120);
    let start = Practice {
        count_in: true,
        ..Practice::default()
    };
    let mut compare = |command: Command, change: &mut dyn FnMut(&mut sh4downome_audio::Mixer)| {
        controls.send(command);
        change(&mut direct);
        let expected = render(&mut direct, 48_000);
        assert_eq!(fill_mono(&mut renderer, 48_000, 480), expected);
        assert_eq!(events(&mut controls).is_empty(), !direct.is_playing());
    };
    compare(Command::Start(start), &mut |m| m.start(start));
    compare(Command::ChangeVolume(Volume::from_percent(35)), &mut |m| {
        m.change_volume(Volume::from_percent(35));
    });
    compare(Command::ChangeSound(SoundSet::Cowbell), &mut |m| {
        m.change_sound(SoundSet::Cowbell);
    });
    compare(Command::TrySound(SoundSet::Bongo), &mut |m| {
        m.try_sound(SoundSet::Bongo);
    });
    compare(Command::ChangeTempo(tempo(190)), &mut |m| {
        m.change_tempo(tempo(190));
    });
    let accents = Accents::NONE.with(1, true);
    compare(Command::ChangeAccents(accents), &mut |m| {
        m.change_accents(accents);
    });
    compare(Command::ChangeBar(sixty_fourths()), &mut |m| {
        drop(m.change_bar(sixty_fourths()));
    });
    compare(
        Command::ChangeSection(quarters(&[2]), tempo(77)),
        &mut |m| drop(m.change_section(quarters(&[2]), tempo(77))),
    );
    let practice = Practice {
        timer_seconds: NonZeroU32::new(3),
        ..start
    };
    compare(Command::ChangePractice(practice), &mut |m| {
        m.change_practice(practice);
    });
    compare(Command::Stop, &mut |m| m.stop());
}

#[test]
fn commands_that_do_not_fit_wait_their_turn() {
    let (mut controls, mut renderer) = quiet_quarters();
    // Far more than the queue holds, while the audio thread is not running at all.
    for index in 0..5_000_u16 {
        controls.send(Command::ChangeSection(
            quarters(&[]),
            tempo(1 + index % 300),
        ));
    }
    controls.send(Command::ChangeSection(quarters(&[]), tempo(240)));
    controls.send(Command::Start(Practice::default()));

    let mut started = false;
    for _ in 0..200 {
        fill_mono(&mut renderer, 512, 512);
        for event in events(&mut controls) {
            assert!(matches!(event.event, TransportEvent::Note(note) if note.tempo == tempo(240)));
            started = true;
        }
    }
    assert!(started, "the last command never arrived");
}

#[test]
fn a_flood_of_commands_from_another_thread_does_not_move_a_click() {
    const COMMANDS: u32 = 50_000;
    let (mut controls, mut renderer) = quiet_quarters();
    controls.send(Command::Start(Practice::default()));
    let flood = thread::spawn(move || {
        for index in 0..COMMANDS {
            // Every change is to what is already set, so the sound must not change at all.
            controls.send(match index % 4 {
                0 => Command::ChangeTempo(tempo(120)),
                1 => Command::ChangeAccents(Accents::NONE.with(0, true)),
                2 => Command::ChangeSound(SoundSet::Digital),
                _ => Command::ChangeVolume(Volume::from_percent(80)),
            });
        }
        // Last, to show that nothing before it is still waiting.
        controls.send(Command::Stop);
        controls
    });

    let mut sound = Vec::new();
    while !flood.is_finished() {
        sound.extend(fill_mono(&mut renderer, 480, 480));
        thread::yield_now();
    }
    let mut controls = flood.join().unwrap();
    while !events(&mut controls).is_empty() {
        sound.extend(fill_mono(&mut renderer, 24_000, 480));
    }

    let attacks = find_attacks(&sound, HZ);
    assert!(!attacks.is_empty());
    for (beat, attack) in attacks.iter().enumerate() {
        // Playing starts with the first block after the start command.
        assert_eq!((attack - attacks[0]), beat * 24_000);
    }
    let click = sounds(HZ).accent(SoundSet::Digital);
    for (out, sample) in sound[attacks[0]..].iter().zip(click) {
        assert!((out - sample * 0.8).abs() < 0.000_001);
    }
}

#[test]
fn the_end_of_the_timer_is_reported_even_if_nobody_was_listening() {
    let (mut controls, mut renderer) =
        Controls::connect(mixer(HZ, SoundSet::Digital, 80, densest(), 300));
    controls.send(Command::Start(Practice {
        timer_seconds: NonZeroU32::new(60),
        ..Practice::default()
    }));
    // Nearly 9,000 notes, which is more than there is room for.
    fill_mono(&mut renderer, 61 * HZ as usize, 8_192);
    assert!(events(&mut controls).len() > 4_000);

    fill_mono(&mut renderer, 512, 512);
    let late = events(&mut controls);
    assert_eq!(late.len(), 1);
    assert!(matches!(late[0].event, TransportEvent::TimerEnded(_)));
}

#[test]
fn the_checkup_counts_every_callback_and_the_sound_it_made() {
    let (mut controls, mut renderer) = quiet_quarters();
    let checkup = renderer.checkup();
    controls.send(Command::Start(Practice::default()));
    let mut buffer = vec![0.0; 2 * 96];
    for _ in 0..1_000 {
        renderer.fill(&mut buffer, 2, Instant::now());
    }
    let report = checkup.take();
    assert_eq!(report.callbacks, 1_000);
    // 96 samples at 48 kHz last 2 ms.
    assert_eq!(report.sound, Duration::from_secs(2));
    assert!(report.worst_share > 0.0);
    assert_eq!(report.dropouts, 0);
}

#[test]
fn the_checkup_starts_again_once_read() {
    let (_controls, mut renderer) = quiet_quarters();
    let checkup = renderer.checkup();
    fill_mono(&mut renderer, 4_800, 480);
    assert_eq!(checkup.take().callbacks, 10);
    fill_mono(&mut renderer, 960, 480);
    let report = checkup.take();
    assert_eq!(report.callbacks, 2);
    assert_eq!(report.sound, Duration::from_millis(20));
}
