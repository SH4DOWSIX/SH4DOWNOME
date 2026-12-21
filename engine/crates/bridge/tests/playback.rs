//! Commands in, beats and status out. Silent, and works with or without a sound card.

use std::sync::mpsc::{self, Receiver};
use std::time::{Duration, Instant};

use sh4downome_bridge::api::{Beat, Status, Stroke};
use sh4downome_bridge::{News, Playback};

const SILENT: u8 = 0;
/// Opening a sound card can take a while on a busy computer.
const PATIENCE: Duration = Duration::from_secs(10);

fn open(bpm: u16, beats_per_bar: u8) -> Result<(Playback, News), String> {
    let news = News::new();
    let playback = Playback::open(bpm, beats_per_bar, SILENT, news.clone())?;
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
    playback.start();

    let beats: Vec<Beat> = (0..5).map(|_| next(&main_window)).collect();
    let places: Vec<_> = beats.iter().map(|b| (b.bar, b.note, b.stroke)).collect();
    assert_eq!(
        places,
        [
            (0, 0, Stroke::Accent),
            (0, 1, Stroke::Normal),
            (0, 2, Stroke::Normal),
            (1, 0, Stroke::Accent),
            (1, 1, Stroke::Normal),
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
    playback.start();
    assert_eq!(next(&beats).note, 0);
    assert_eq!(next(&beats).note, 1);
}

#[test]
fn the_status_follows_every_command() {
    let (playback, news) = open(100, 4).unwrap();
    let status = status_of(&news);
    let first = wait_for(&status, |_| true);
    assert_eq!(
        (first.is_playing, first.bpm, first.beats_per_bar),
        (false, 100, 4)
    );

    playback.start();
    wait_for(&status, |status| status.is_playing);
    playback.change_tempo(240).unwrap();
    assert!(wait_for(&status, |status| status.bpm == 240).is_playing);
    playback.stop();
    wait_for(&status, |status| !status.is_playing);

    // A window that opens later starts with the same facts.
    let later = wait_for(&status_of(&news), |_| true);
    assert_eq!((later.is_playing, later.bpm), (false, 240));
}

#[test]
fn a_tempo_change_reaches_the_next_beats() {
    let (playback, news) = open(300, 4).unwrap();
    let beats = beats_of(&news);
    playback.start();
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
}

#[test]
fn closing_ends_everything_promptly() {
    let (playback, news) = open(300, 4).unwrap();
    let beats = beats_of(&news);
    playback.start();
    next(&beats);
    let closing = Instant::now();
    drop(playback);
    assert!(closing.elapsed() < Duration::from_secs(2));
    while beats.try_recv().is_ok() {}
    assert!(beats.recv_timeout(Duration::from_millis(300)).is_err());
}
