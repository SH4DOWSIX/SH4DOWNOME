//! Everything Dart can call.
//!
//! Only the main window has a player. The Beat Window is told what happens. Nothing here waits for
//! the sound card.

use std::io::stdin;
use std::sync::{LazyLock, Mutex, MutexGuard, PoisonError};
use std::thread;
use std::time::Instant;

use flutter_rust_bridge::frb;
use sh4downome_audio::Command;

use crate::beat_window::{self, BeatWindow};
use crate::frb_generated::StreamSink;
use crate::news::News;
use crate::playback::Playback;
use crate::section::{Practice, Section, Stroke};

/// Times are given to Dart as microseconds since this moment.
static CLOCK_START: LazyLock<Instant> = LazyLock::new(Instant::now);
static PLAYBACK: Mutex<Option<Playback>> = Mutex::new(None);
static BEAT_WINDOW: Mutex<Option<BeatWindow>> = Mutex::new(None);
/// What this window is told, whether it has the player or is the Beat Window.
static NEWS: LazyLock<News> = LazyLock::new(News::new);

/// A note or rest, reported shortly before it is heard.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Beat {
    /// When it leaves the sound card, on the clock of [`now_us`].
    pub heard_at_us: i64,
    /// The [`Status::bar_id`] of the bar it belongs to. For a count-in, of the bar that follows.
    pub bar_id: u32,
    /// Whether it belongs to the count-in. Then `note` is the beat and `bar` is 0.
    pub is_count_in: bool,
    /// Whole bars since playback started or the speed trainer last stepped up, from 0.
    pub bar: u32,
    /// Whole bars since this section or rhythm started playing, from 0. A speed trainer step does
    /// not start it again.
    pub rhythm_bar: u32,
    /// Its place in the bar, from 0.
    pub note: u32,
    /// How it is played.
    pub stroke: Stroke,
    /// The tempo from here on.
    pub bpm: u16,
}

/// What every window shows, whichever window changed it.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Status {
    /// Whether playback is going on, also when there is no device to hear it on.
    pub is_playing: bool,
    /// When the timer counts from, on the clock of [`now_us`]: the first click of this playback,
    /// or the moment the timer was last set while playing. Not known until shortly before.
    pub timer_from_us: Option<i64>,
    /// Whether the tempo heard is the speed trainer's rather than the section's. It stays so when
    /// the speed trainer is switched off, until playback stops or the tempo is changed.
    pub has_trainer_tempo: bool,
    /// The section that was chosen last. While playing, it takes over at the next bar.
    pub section: Option<Section>,
    /// Tells the beats of this section from those of the sections before it.
    pub bar_id: u32,
    /// The practice tools of this playback, or the last one.
    pub practice: Practice,
    /// Something the user should know, such as why there is no sound.
    pub message: Option<String>,
    /// Whether the Beat Window is there.
    pub is_beat_window_open: bool,
    /// Whether the Beat Window stays above all other windows, now or once it is opened.
    pub is_beat_window_on_top: bool,
    /// The accent colour the user chose, as `0xRRGGBB`. `None` for the usual one.
    pub accent_rgb: Option<u32>,
    /// How much later than the sound leaves the computer the beat is drawn.
    pub visual_sync_ms: u16,
    /// How the Beat Window draws a section without a polyrhythm.
    pub style: BeatStyle,
    /// How the Beat Window draws a section with a polyrhythm.
    pub polyrhythm_style: BeatStyle,
}

/// The ways the Beat Window can draw the beat. Only some of them can show a polyrhythm.
#[allow(missing_docs, reason = "the names say it all")]
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum BeatStyle {
    #[default]
    Dial,
    Score,
    Classic,
    Pulse,
    Sweep,
    Lcd,
    Stage,
    Polyrhythm,
}

/// The sounds a click can have. Each has a normal and an accented version.
#[allow(missing_docs, reason = "the names say it all")]
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum SoundSet {
    Default,
    Wooden,
    Wooden2,
    Wooden3,
    Bongo,
    Cowbell,
    Digital,
    Drum,
    Hihat,
    Metal,
}

impl From<SoundSet> for sh4downome_audio::SoundSet {
    fn from(set: SoundSet) -> Self {
        match set {
            SoundSet::Default => Self::Default,
            SoundSet::Wooden => Self::Wooden,
            SoundSet::Wooden2 => Self::Wooden2,
            SoundSet::Wooden3 => Self::Wooden3,
            SoundSet::Bongo => Self::Bongo,
            SoundSet::Cowbell => Self::Cowbell,
            SoundSet::Digital => Self::Digital,
            SoundSet::Drum => Self::Drum,
            SoundSet::Hihat => Self::Hihat,
            SoundSet::Metal => Self::Metal,
        }
    }
}

/// Gets ready to play this section. Does nothing if that was done already.
///
/// Fails if the section cannot be played.
#[frb(sync)]
pub fn open_player(section: Section, sound: SoundSet, volume_percent: u8) -> Result<(), String> {
    let mut playback = lock(&PLAYBACK);
    if playback.is_none() {
        let news = NEWS.clone();
        *playback = Some(Playback::open(section, sound.into(), volume_percent, news)?);
    }
    Ok(())
}

/// Closes the Beat Window, fades out and lets go of the sound card. Returns when that is done.
/// After that, there is no more news.
pub fn close_player() {
    close_beat_window();
    let closing = lock(&PLAYBACK).take();
    drop(closing);
    NEWS.end();
}

/// Starts from the first beat. Fails if the speed trainer's highest tempo is not from 1 to 300 BPM.
#[frb(sync)]
pub fn start(practice: Practice) -> Result<(), String> {
    match &*lock(&PLAYBACK) {
        Some(playback) => playback.start(practice),
        None => Ok(()),
    }
}

/// Changes the practice tools while playing. A new timer value counts from now, and the speed
/// trainer starts or stops at the next bar. Fails as [`start`] does.
#[frb(sync)]
pub fn change_practice(practice: Practice) -> Result<(), String> {
    match &*lock(&PLAYBACK) {
        Some(playback) => playback.change_practice(practice),
        None => Ok(()),
    }
}

/// How well the sound card was kept supplied since the last time this was asked, in lines that
/// `cargo xtask phone proof` reads. For the app's Android code, not for Dart.
#[cfg(target_os = "android")]
pub(crate) fn take_checkup() -> String {
    let report = lock(&PLAYBACK).as_ref().and_then(Playback::take_checkup);
    crate::playback::checkup_in_lines(report)
}

/// Stops with a short fade.
#[frb(sync)]
pub fn stop() {
    if let Some(playback) = &*lock(&PLAYBACK) {
        playback.stop();
    }
}

/// Changes the tempo from the next note. Fails if it is not from 1 to 300 BPM.
#[frb(sync)]
pub fn change_tempo(bpm: u16) -> Result<(), String> {
    match &*lock(&PLAYBACK) {
        Some(playback) => playback.change_tempo(bpm),
        None => Ok(()),
    }
}

/// Plays this section from the next bar on. Fails if it cannot be played.
#[frb(sync)]
pub fn change_section(section: Section) -> Result<(), String> {
    match &*lock(&PLAYBACK) {
        Some(playback) => playback.change_section(section),
        None => Ok(()),
    }
}

/// Plays the rhythm of this section from the next bar on, at the tempo that is heard. Fails if it
/// cannot be played.
#[frb(sync)]
pub fn change_rhythm(section: Section) -> Result<(), String> {
    match &*lock(&PLAYBACK) {
        Some(playback) => playback.change_rhythm(section),
        None => Ok(()),
    }
}

/// Changes which beats are accented, from the next note. Beats without a setting are not.
#[frb(sync)]
pub fn change_accents(accents: Vec<bool>) {
    if let Some(playback) = &*lock(&PLAYBACK) {
        playback.change_accents(accents);
    }
}

/// From 0, which is silent, to 100.
#[frb(sync)]
pub fn change_volume(percent: u8) {
    if let Some(playback) = &*lock(&PLAYBACK) {
        playback.change_volume(percent);
    }
}

/// Changes the sound from the next click.
#[frb(sync)]
pub fn change_sound(sound: SoundSet) {
    if let Some(playback) = &*lock(&PLAYBACK) {
        playback.send_only(Command::ChangeSound(sound.into()));
    }
}

/// Changes the sound, and lets it be heard: while stopped, one accented click plays at once. While
/// playing, the next click has it.
#[frb(sync)]
pub fn try_sound(sound: SoundSet) {
    if let Some(playback) = &*lock(&PLAYBACK) {
        playback.send_only(Command::TrySound(sound.into()));
    }
}

/// Every note from now on.
#[frb(sync)]
pub fn watch_beats(sink: StreamSink<Beat>) {
    NEWS.watch_beats(move |beat| sink.add(beat).is_ok());
}

/// The status now, and again each time it changes. In the Beat Window, it ends when the window
/// should close.
#[frb(sync)]
pub fn watch_status(sink: StreamSink<Status>) {
    NEWS.watch_status(move |status| sink.add(status).is_ok());
}

/// Opens the Beat Window. It closes together with the main window.
#[frb(sync)]
pub fn open_beat_window() -> Result<(), String> {
    *lock(&BEAT_WINDOW) = Some(BeatWindow::open(&NEWS)?);
    Ok(())
}

/// Closes the Beat Window. The status tells when it is gone.
#[frb(sync)]
pub fn close_beat_window() {
    if let Some(window) = lock(&BEAT_WINDOW).take() {
        window.close();
    }
}

/// Whether the Beat Window stays above all other windows, now or once it is opened.
#[frb(sync)]
pub fn keep_beat_window_on_top(is_on_top: bool) {
    NEWS.change_status(|status| status.is_beat_window_on_top = is_on_top);
}

/// How every window draws the beat: the accent colour as `0xRRGGBB`, how much later than the
/// sound leaves the computer, and the Beat Window's styles without and with a polyrhythm.
#[frb(sync)]
pub fn change_look(
    accent_rgb: u32,
    visual_sync_ms: u16,
    style: BeatStyle,
    polyrhythm_style: BeatStyle,
) {
    NEWS.change_status(|status| {
        status.accent_rgb = Some(accent_rgb);
        status.visual_sync_ms = visual_sync_ms;
        status.style = style;
        status.polyrhythm_style = polyrhythm_style;
    });
}

/// For the Beat Window itself: has the main window tell it what happens.
#[frb(sync)]
pub fn follow_main_window() {
    thread::spawn(|| beat_window::follow_main_window(stdin().lock(), &NEWS));
}

/// The time now, on the clock that beats are reported with.
#[frb(sync)]
pub fn now_us() -> i64 {
    us_on_clock(Instant::now())
}

pub(crate) fn us_on_clock(time: Instant) -> i64 {
    let since = time.saturating_duration_since(*CLOCK_START);
    i64::try_from(since.as_micros()).unwrap_or(i64::MAX)
}

/// A panic elsewhere cannot leave these half changed, so they stay usable.
fn lock<T>(shared: &Mutex<T>) -> MutexGuard<'_, T> {
    shared.lock().unwrap_or_else(PoisonError::into_inner)
}
