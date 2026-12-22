//! Commands in, beats and status out. Silent, and works with or without a sound card.

use std::sync::mpsc::{self, Receiver};
use std::time::{Duration, Instant};

use sh4downome_audio::SoundSet;
use sh4downome_bridge::api::{Beat, Status};
use sh4downome_bridge::section::{Note, NoteValue, Practice, Section, SpeedTrainer, Stroke};
use sh4downome_bridge::{News, Playback};

const SILENT: u8 = 0;
/// Opening a sound card can take a while on a busy computer.
const PATIENCE: Duration = Duration::from_secs(10);

/// Quarter notes, with the first beat accented.
fn section(bpm: u16, beats_per_bar: u8) -> Section {
    Section {
        label: format!("{beats_per_bar} at {bpm}"),
        bpm,
        time_top: beats_per_bar,
        time_bottom: 4,
        accents: vec![true],
        notes: vec![Note {
            value: NoteValue::Quarter,
            is_dotted: false,
            tuplet: None,
            stroke: Stroke::Normal,
        }],
        is_custom: false,
        polyrhythm: None,
    }
}

fn open(bpm: u16, beats_per_bar: u8) -> Result<(Playback, News), String> {
    let news = News::new();
    let playback = Playback::open(
        section(bpm, beats_per_bar),
        SoundSet::Default,
        SILENT,
        news.clone(),
    )?;
    Ok((playback, news))
}

/// The status when it first is as wanted.
fn wait_for(status: &Receiver<Status>, wanted: impl Fn(&Status) -> bool) -> Status {
    loop {
        let status = status.recv_timeout(PATIENCE).expect("a status in time");
        if wanted(&status) {
            return status;
        }
    }
}

fn beats_of(news: &News) -> Receiver<Beat> {
    let (sender, beats) = mpsc::channel();
    news.watch_beats(move |beat| sender.send(beat).is_ok());
    beats
}

fn status_of(news: &News) -> Receiver<Status> {
    let (sender, status) = mpsc::channel();
    news.watch_status(move |news| sender.send(news).is_ok());
    status
}

fn next(beats: &Receiver<Beat>) -> Beat {
    beats.recv_timeout(PATIENCE).expect("a beat in time")
}

#[test]
fn every_watcher_gets_every_beat() {
    let (playback, news) = open(300, 3).unwrap();
    let main_window = beats_of(&news);
    let beat_window = beats_of(&news);
    playback.start(Practice::default()).unwrap();

    let beats: Vec<Beat> = (0..5).map(|_| next(&main_window)).collect();
    let places: Vec<_> = beats
        .iter()
        .map(|b| (b.bar, b.rhythm_bar, b.note, b.stroke))
        .collect();
    assert_eq!(
        places,
        [
            (0, 0, 0, Stroke::Accent),
            (0, 0, 1, Stroke::Normal),
            (0, 0, 2, Stroke::Normal),
            (1, 1, 0, Stroke::Accent),
            (1, 1, 1, Stroke::Normal),
        ]
    );
    assert!(beats.iter().all(|beat| beat.bpm == 300));
    for beat in beats {
        assert_eq!(next(&beat_window), beat);
    }
}

#[test]
fn a_watcher_that_is_gone_does_not_disturb_the_others() {
    let (playback, news) = open(300, 4).unwrap();
    drop(beats_of(&news));
    let beats = beats_of(&news);
    playback.start(Practice::default()).unwrap();
    assert_eq!(next(&beats).note, 0);
    assert_eq!(next(&beats).note, 1);
}

fn bpm_of(status: &Status) -> Option<u16> {
    status.section.as_ref().map(|section| section.bpm)
}

#[test]
fn the_status_follows_every_command() {
    let (playback, news) = open(100, 4).unwrap();
    let status = status_of(&news);
    let first = wait_for(&status, |_| true);
    assert!(!first.is_playing);
    assert_eq!(first.section, Some(section(100, 4)));

    playback.start(Practice::default()).unwrap();
    wait_for(&status, |status| status.is_playing);
    playback.change_tempo(240).unwrap();
    assert!(wait_for(&status, |status| bpm_of(status) == Some(240)).is_playing);
    playback.stop();
    wait_for(&status, |status| !status.is_playing);

    // A window that opens later starts with the same facts.
    let later = wait_for(&status_of(&news), |_| true);
    assert_eq!((later.is_playing, bpm_of(&later)), (false, Some(240)));
}

#[test]
fn beats_tell_when_another_section_takes_over() {
    let (playback, news) = open(300, 2).unwrap();
    let status = status_of(&news);
    let beats = beats_of(&news);
    let first_id = wait_for(&status, |_| true).bar_id;
    playback.start(Practice::default()).unwrap();
    assert_eq!(next(&beats).bar_id, first_id);

    playback.change_section(section(280, 3)).unwrap();
    let changed = wait_for(&status, |status| status.bar_id != first_id);
    assert_eq!(changed.section, Some(section(280, 3)));
    let first_new = (0..20)
        .map(|_| next(&beats))
        .find(|beat| beat.bar_id != first_id)
        .unwrap();
    assert_eq!(first_new.bar_id, changed.bar_id);
    assert_eq!((first_new.note, first_new.bpm), (0, 280));
}

#[test]
fn the_status_says_when_the_first_click_is_heard() {
    let (playback, news) = open(300, 2).unwrap();
    let status = status_of(&news);
    let beats = beats_of(&news);
    let practice = Practice {
        has_count_in: true,
        timer_seconds: Some(600),
        speed_trainer: None,
    };
    playback.start(practice).unwrap();
    let first = next(&beats);
    assert!(first.is_count_in);
    let started = wait_for(&status, |status| status.timer_from_us.is_some());
    assert_eq!(started.timer_from_us, Some(first.heard_at_us));
    assert_eq!(started.practice, practice);
    playback.stop();
    let stopped = wait_for(&status, |status| !status.is_playing);
    assert_eq!(stopped.timer_from_us, None);
}

#[test]
fn a_timer_set_while_playing_counts_from_then() {
    let (playback, news) = open(300, 2).unwrap();
    let status = status_of(&news);
    let beats = beats_of(&news);
    playback.start(Practice::default()).unwrap();
    let first = next(&beats);
    wait_for(&status, |status| {
        status.timer_from_us == Some(first.heard_at_us)
    });
    let practice = Practice {
        timer_seconds: Some(600),
        ..Practice::default()
    };
    playback.change_practice(practice).unwrap();
    let set = wait_for(&status, |status| {
        status
            .timer_from_us
            .is_some_and(|from| from > first.heard_at_us)
    });
    assert_eq!(set.practice, practice);
    assert!(set.is_playing);
}

#[test]
fn the_tempo_of_a_speed_trainer_switched_off_is_kept_until_it_is_changed() {
    let (playback, news) = open(200, 1).unwrap();
    let beats = beats_of(&news);
    let status = status_of(&news);
    let practice = Practice {
        speed_trainer: Some(SpeedTrainer {
            bars_per_step: 1,
            step_bpm: 50,
            highest_bpm: 250,
        }),
        ..Practice::default()
    };
    playback.start(practice).unwrap();
    assert!((0..5).any(|_| next(&beats).bpm == 250));
    playback.change_practice(Practice::default()).unwrap();
    let off = wait_for(&status, |status| {
        status.is_playing && status.practice.speed_trainer.is_none()
    });
    assert!(off.has_trainer_tempo);
    assert!((0..5).all(|_| next(&beats).bpm == 250));

    playback.change_tempo(220).unwrap();
    let changed = wait_for(&status, |status| !status.has_trainer_tempo);
    assert_eq!(bpm_of(&changed), Some(220));
}

#[test]
fn the_timer_ends_playback() {
    let (playback, news) = open(300, 2).unwrap();
    let status = status_of(&news);
    let practice = Practice {
        timer_seconds: Some(1),
        ..Practice::default()
    };
    playback.start(practice).unwrap();
    wait_for(&status, |status| status.is_playing);
    wait_for(&status, |status| !status.is_playing);
}

#[test]
fn the_section_keeps_its_tempo_while_the_speed_trainer_runs() {
    let (playback, news) = open(200, 1).unwrap();
    let beats = beats_of(&news);
    let practice = Practice {
        speed_trainer: Some(SpeedTrainer {
            bars_per_step: 1,
            step_bpm: 50,
            highest_bpm: 250,
        }),
        ..Practice::default()
    };
    playback.start(practice).unwrap();
    let tempos: Vec<_> = (0..4).map(|_| next(&beats).bpm).collect();
    assert_eq!(tempos, [200, 250, 250, 250]);
    playback.change_tempo(280).unwrap();
    assert!((0..5).any(|_| next(&beats).bpm == 280));
    assert_eq!(bpm_of(&wait_for(&status_of(&news), |_| true)), Some(200));
}

#[test]
fn another_rhythm_leaves_the_tempo_of_the_speed_trainer_alone() {
    let (playback, news) = open(200, 1).unwrap();
    let beats = beats_of(&news);
    let practice = Practice {
        speed_trainer: Some(SpeedTrainer {
            bars_per_step: 1,
            step_bpm: 50,
            highest_bpm: 250,
        }),
        ..Practice::default()
    };
    playback.start(practice).unwrap();
    assert!((0..5).any(|_| next(&beats).bpm == 250));

    playback.change_rhythm(section(200, 3)).unwrap();
    let mut new = (0..20)
        .map(|_| next(&beats))
        .skip_while(|beat| beat.note != 1);
    assert_eq!(new.next().unwrap().bpm, 250);
    let status = wait_for(&status_of(&news), |_| true);
    assert_eq!(status.section, Some(section(200, 3)));
}

#[test]
fn accents_change_without_another_bar() {
    let (playback, news) = open(300, 1).unwrap();
    let beats = beats_of(&news);
    let status = status_of(&news);
    let bar_id = wait_for(&status, |_| true).bar_id;
    playback.start(Practice::default()).unwrap();
    assert_eq!(next(&beats).stroke, Stroke::Accent);

    playback.change_accents(vec![false]);
    let changed = (0..5)
        .map(|_| next(&beats))
        .find(|beat| beat.stroke == Stroke::Normal);
    assert_eq!(changed.map(|beat| beat.bar_id), Some(bar_id));
    let accents = |status: &Status| status.section.as_ref().map(|s| s.accents.clone());
    wait_for(&status, |status| accents(status) == Some(vec![false]));
}

#[test]
fn a_tempo_change_reaches_the_next_beats() {
    let (playback, news) = open(300, 4).unwrap();
    let beats = beats_of(&news);
    playback.start(Practice::default()).unwrap();
    next(&beats);
    playback.change_tempo(200).unwrap();
    // Beats already on their way to the sound card keep the old tempo.
    let changed = (0..5).map(|_| next(&beats)).find(|beat| beat.bpm == 200);
    assert!(changed.is_some());
}

#[test]
fn impossible_values_are_refused() {
    assert!(open(0, 4).is_err());
    assert!(open(301, 4).is_err());
    assert!(open(120, 0).is_err());
    let (playback, _news) = open(120, 4).unwrap();
    assert!(playback.change_tempo(301).is_err());
    assert!(playback.change_section(section(301, 4)).is_err());
    assert!(playback.change_section(section(120, 33)).is_err());
    assert!(playback.change_rhythm(section(120, 33)).is_err());
    let too_fast = Practice {
        speed_trainer: Some(SpeedTrainer {
            bars_per_step: 1,
            step_bpm: 1,
            highest_bpm: 301,
        }),
        ..Practice::default()
    };
    assert!(playback.change_practice(too_fast).is_err());
}

#[test]
fn closing_ends_everything_promptly() {
    let (playback, news) = open(300, 4).unwrap();
    let beats = beats_of(&news);
    playback.start(Practice::default()).unwrap();
    next(&beats);
    let closing = Instant::now();
    drop(playback);
    assert!(closing.elapsed() < Duration::from_secs(2));
    while beats.try_recv().is_ok() {}
    assert!(beats.recv_timeout(Duration::from_millis(300)).is_err());
}
