//! Changes made while the mixer plays: volume, sound, tempo, restarting and the timer.

mod common;

use std::num::NonZeroU32;

use common::{
    biggest_step, custom, delay, exact_sample, find_attacks, mixer, peak, quarters, render,
    render_in_blocks, sounds, tempo,
};
use sh4downome_audio::{Mixer, SoundSet, Volume};
use sh4downome_core::{NoteValue, Practice, Stroke, TransportEvent};

const HZ: u32 = 48_000;
const STOP_FADE: usize = 240;
const VOLUME_GLIDE: usize = 960;

#[test]
fn volume_changes_a_click_that_is_already_playing() {
    let playing = || {
        let mut mixer = mixer(HZ, SoundSet::Metal, 60, quarters(&[]), 60);
        mixer.start(Practice::default());
        render(&mut mixer, 1_000);
        mixer
    };
    let unchanged = render(&mut playing(), 4_000);
    for percent in [0, 30] {
        let mut mixer = playing();
        mixer.change_volume(Volume::from_percent(percent));
        let changed = render(&mut mixer, 4_000);
        let share = f32::from(percent) / 60.0;
        for (after, before) in changed
            .iter()
            .zip(&unchanged)
            .skip(delay(HZ) + VOLUME_GLIDE)
        {
            assert!((after - before * share).abs() < 0.000_01);
        }
        let glide_step = 1.0 / VOLUME_GLIDE as f32;
        assert!(biggest_step(&changed) <= biggest_step(&unchanged) + glide_step);
    }
}

#[test]
fn volume_changes_do_not_move_clicks() {
    let mut mixer = mixer(HZ, SoundSet::Digital, 100, quarters(&[0]), 130);
    mixer.start(Practice::default());
    let mut sound = Vec::new();
    for turn in 0..400_u32 {
        mixer.change_volume(Volume::from_percent(40 + (turn * 37 % 61) as u8));
        sound.extend(render(&mut mixer, 480));
    }
    let expected: Vec<usize> = (0..)
        .map(|beat| exact_sample(beat, 1, 130, HZ) + delay(HZ))
        .take_while(|&start| start < sound.len())
        .collect();
    // A volume that rises during a click moves its peak, so listen for where each one begins.
    let begins: Vec<usize> = expected
        .iter()
        .filter(|&&start| sound[start] != 0.0 && sound[start - 1] == 0.0)
        .copied()
        .collect();
    assert_eq!(begins, expected);
    assert_eq!(find_attacks(&sound, HZ).len(), expected.len());
}

#[test]
fn a_new_sound_starts_with_the_next_click() {
    let mut mixer = mixer(HZ, SoundSet::Metal, 50, quarters(&[]), 120);
    mixer.start(Practice::default());
    let mut sound = render(&mut mixer, 1_000);
    mixer.change_sound(SoundSet::Cowbell);
    sound.extend(render(&mut mixer, 47_000));

    let metal = sounds(HZ).normal(SoundSet::Metal);
    let cowbell = sounds(HZ).normal(SoundSet::Cowbell);
    for (start, click) in [(0, metal), (24_000, cowbell)] {
        for (out, sample) in sound[start + delay(HZ)..].iter().zip(click) {
            assert!((out - sample * 0.5).abs() < 0.000_001);
        }
    }
}

#[test]
fn trying_a_sound_while_stopped_plays_one_accented_click_of_it_at_once() {
    let mut mixer = mixer(HZ, SoundSet::Metal, 50, quarters(&[]), 120);
    mixer.try_sound(SoundSet::Cowbell);
    let sound = render(&mut mixer, 48_000);

    let accent = sounds(HZ).accent(SoundSet::Cowbell);
    assert_eq!(find_attacks(&sound, HZ), [delay(HZ)]);
    for (out, sample) in sound[delay(HZ)..].iter().zip(accent) {
        assert!((out - sample * 0.5).abs() < 0.000_001);
    }
    // And the next playback uses it.
    mixer.start(Practice::default());
    let played = render(&mut mixer, 1_000);
    let normal = sounds(HZ).normal(SoundSet::Cowbell);
    for (out, sample) in played[delay(HZ)..].iter().zip(normal) {
        assert!((out - sample * 0.5).abs() < 0.000_001);
    }
}

#[test]
fn trying_a_sound_while_playing_adds_no_click() {
    let play = |change: fn(&mut Mixer)| {
        let mut mixer = mixer(HZ, SoundSet::Metal, 50, quarters(&[]), 120);
        mixer.start(Practice::default());
        let mut sound = render(&mut mixer, 1_000);
        change(&mut mixer);
        sound.extend(render(&mut mixer, 47_000));
        sound
    };
    let tried = play(|mixer| mixer.try_sound(SoundSet::Cowbell));
    assert_eq!(tried, play(|mixer| mixer.change_sound(SoundSet::Cowbell)));
}

#[test]
fn a_new_tempo_applies_from_the_next_click_without_a_gap() {
    let mut mixer = mixer(HZ, SoundSet::Default, 90, quarters(&[]), 120);
    mixer.start(Practice::default());
    let mut sound = render(&mut mixer, 30_000);
    mixer.change_tempo(tempo(240));
    sound.extend(render(&mut mixer, 40_000));
    let expected = [0, 24_000, 48_000, 60_000].map(|start| start + delay(HZ));
    assert_eq!(find_attacks(&sound, HZ), expected);
}

#[test]
fn starting_again_waits_for_the_fade() {
    let mut mixer = mixer(HZ, SoundSet::Metal, 50, quarters(&[]), 60);
    mixer.start(Practice::default());
    render(&mut mixer, 1_000);
    mixer.start(Practice::default());
    assert!(mixer.is_playing());
    let (sound, events) = render_in_blocks(&mut mixer, 40_000, std::iter::repeat(100));

    let restart = delay(HZ) + STOP_FADE;
    assert_eq!(events[0].heard_at.0 as usize, 1_000 + restart);
    assert_eq!(sound[restart - 1], 0.0);
    let click = sounds(HZ).normal(SoundSet::Metal);
    for (out, sample) in sound[restart..].iter().zip(click) {
        assert!((out - sample * 0.5).abs() < 0.000_01);
    }
}

#[test]
fn stopping_cancels_a_start_that_is_waiting() {
    let mut mixer = mixer(HZ, SoundSet::Metal, 90, quarters(&[]), 60);
    mixer.start(Practice::default());
    render(&mut mixer, 1_000);
    mixer.start(Practice::default());
    mixer.stop();
    assert!(!mixer.is_playing());
    let after = render(&mut mixer, 20_000);
    assert_eq!(peak(&after[delay(HZ) + STOP_FADE..]), 0.0);
}

#[test]
fn a_timer_set_while_playing_fades_out_from_the_exact_sample() {
    for block in [1, 480, 4_096] {
        let mut mixer = mixer(HZ, SoundSet::Metal, 90, quarters(&[0]), 120);
        mixer.start(Practice::default());
        render(&mut mixer, 10_007);
        mixer.change_practice(Practice {
            timer_seconds: NonZeroU32::new(1),
            ..Practice::default()
        });
        let (_, events) = render_in_blocks(&mut mixer, 60_000, std::iter::repeat(block));
        let set = events.first().unwrap();
        assert!(matches!(set.event, TransportEvent::TimerSet(_)));
        assert_eq!(set.heard_at.0 as usize, 10_007 + delay(HZ));
        let end = events.last().unwrap();
        assert!(matches!(end.event, TransportEvent::TimerEnded(_)));
        assert_eq!(
            end.heard_at.0 - set.heard_at.0,
            u64::from(HZ),
            "blocks of {block}"
        );
        assert!(!mixer.is_playing());
    }
}

#[test]
fn practice_tools_changed_before_playback_begins_are_used_from_its_start() {
    let mut mixer = mixer(HZ, SoundSet::Metal, 90, quarters(&[0]), 120);
    mixer.start(Practice::default());
    render(&mut mixer, 10_000);
    // Playback begins with the next block, or after the fade if a click can still be heard.
    mixer.start(Practice::default());
    mixer.change_practice(Practice {
        timer_seconds: NonZeroU32::new(1),
        ..Practice::default()
    });
    let (_, events) = render_in_blocks(&mut mixer, 60_000, std::iter::repeat(512));
    assert!(
        !events
            .iter()
            .any(|e| matches!(e.event, TransportEvent::TimerSet(_)))
    );
    assert!(matches!(
        events.last().unwrap().event,
        TransportEvent::TimerEnded(_)
    ));
}

#[test]
fn the_timer_fades_out_from_the_exact_sample() {
    // The last click starts 20 ms before the timer ends.
    let mut mixer = mixer(
        HZ,
        SoundSet::Metal,
        90,
        custom(NoteValue::Quarter, &[Stroke::Normal]),
        245,
    );
    let practice = Practice {
        timer_seconds: NonZeroU32::new(1),
        ..Practice::default()
    };
    mixer.start(practice);
    let (sound, events) = render_in_blocks(&mut mixer, 60_000, std::iter::repeat(512));

    let end = HZ as usize + delay(HZ);
    let last = events.last().unwrap();
    assert!(matches!(last.event, TransportEvent::TimerEnded(_)));
    assert_eq!(last.heard_at.0 as usize, end);
    assert!(!mixer.is_playing());
    assert!(peak(&sound[end - 100..end]) > 0.01);
    assert!(peak(&sound[end..end + STOP_FADE / 2]) > 0.0);
    assert_eq!(peak(&sound[end + STOP_FADE..]), 0.0);
}
