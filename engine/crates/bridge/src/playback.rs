use std::sync::mpsc::{self, TryRecvError};
use std::thread::{self, JoinHandle};
use std::time::Duration;

use sh4downome_audio::{Command, HeardEvent, OutputError, Player, PlayerEvent, SoundSet, Volume};
use sh4downome_core::{
    Accents, BarPlan, BeatUnit, Place, PlayedNote, Practice, Rhythm, RhythmError, Tempo,
    TimeSignature, TransportEvent, built_in_subdivisions,
};

use crate::api::{Beat, Stroke, us_on_clock};
use crate::news::News;

/// The player on a thread of its own, so that the interface never waits for it. Dropping it ends
/// the sound.
#[derive(Debug)]
pub struct Playback {
    /// Only empty while closing.
    commands: Option<mpsc::Sender<Command>>,
    thread: Option<JoinHandle<()>>,
}

impl Playback {
    /// Beats are only reported about one sound card buffer ahead, so this has to be short.
    const LOOK_EVERY: Duration = Duration::from_millis(2);

    /// Gets ready to play quarter notes, with the first beat accented.
    pub fn open(
        bpm: u16,
        beats_per_bar: u8,
        volume_percent: u8,
        news: News,
    ) -> Result<Self, String> {
        let tempo = Tempo::new(bpm).map_err(|error| error.to_string())?;
        let bar = quarter_notes(beats_per_bar).map_err(|error| error.to_string())?;
        let volume = Volume::from_percent(volume_percent);
        news.change_status(|status| {
            status.bpm = bpm;
            status.beats_per_bar = beats_per_bar;
        });
        let (commands, received) = mpsc::channel();
        let thread = thread::Builder::new()
            .name("playback".to_owned())
            .spawn(move || {
                // Loading the sounds takes a moment. Commands wait in the channel until then.
                match Player::open(SoundSet::Default, volume, bar, tempo) {
                    Ok(player) => run(player, &received, &news),
                    Err(problem) => {
                        news.change_status(|status| status.message = Some(no_sound(&problem)));
                    }
                }
            })
            .map_err(|error| error.to_string())?;
        Ok(Self {
            commands: Some(commands),
            thread: Some(thread),
        })
    }

    /// Starts from the first beat.
    pub fn start(&self) {
        self.send(Command::Start(Practice::default()));
    }

    /// Stops with a short fade.
    pub fn stop(&self) {
        self.send(Command::Stop);
    }

    /// Changes the tempo from the next note.
    pub fn change_tempo(&self, bpm: u16) -> Result<(), String> {
        let tempo = Tempo::new(bpm).map_err(|error| error.to_string())?;
        self.send(Command::ChangeTempo(tempo));
        Ok(())
    }

    fn send(&self, command: Command) {
        if let Some(commands) = &self.commands {
            // Fails only without a player, and the status says why there is none.
            let _ = commands.send(command);
        }
    }
}

impl Drop for Playback {
    fn drop(&mut self) {
        self.commands = None;
        if let Some(thread) = self.thread.take() {
            // Fails only if the thread panicked, and the sound has ended either way.
            let _ = thread.join();
        }
    }
}

/// Passes commands on to the player and its events on to the news, until the [`Playback`] is
/// dropped.
fn run(mut player: Player, received: &mpsc::Receiver<Command>, news: &News) {
    loop {
        match received.try_recv() {
            Ok(command) => {
                let sent = command.clone();
                player.send(command);
                announce_command(&sent, news);
            }
            Err(TryRecvError::Empty) => {
                while let Some(event) = player.next_event() {
                    announce_event(event, news);
                }
                thread::sleep(Playback::LOOK_EVERY);
            }
            Err(TryRecvError::Disconnected) => break,
        }
    }
    drop(player);
    news.change_status(|status| status.is_playing = false);
}

fn announce_command(command: &Command, news: &News) {
    match command {
        Command::Start(_) => news.change_status(|status| status.is_playing = true),
        Command::Stop => news.change_status(|status| status.is_playing = false),
        Command::ChangeTempo(tempo) => news.change_status(|status| status.bpm = tempo.bpm()),
        _ => {}
    }
}

fn announce_event(event: PlayerEvent, news: &News) {
    match event {
        PlayerEvent::Heard(HeardEvent { event, heard_at }) => match event {
            TransportEvent::Note(note) => news.report(&beat(note, us_on_clock(heard_at))),
            TransportEvent::TimerEnded(_) => {
                news.change_status(|status| status.is_playing = false);
            }
        },
        PlayerEvent::StoppedBySleep => news.change_status(|status| {
            status.is_playing = false;
            status.message = Some("Stopped, because the computer was asleep".to_owned());
        }),
        PlayerEvent::PlayingOn { .. } => news.change_status(|status| status.message = None),
        PlayerEvent::NoSound(problem) => {
            news.change_status(|status| status.message = Some(no_sound(&problem)));
        }
    }
}

fn no_sound(problem: &OutputError) -> String {
    format!("No sound: {problem}")
}

fn quarter_notes(beats_per_bar: u8) -> Result<BarPlan, RhythmError> {
    let quarters = built_in_subdivisions(BeatUnit::Quarter)?.remove(0).pattern;
    BarPlan::new(
        TimeSignature::new(beats_per_bar, 4)?,
        &Rhythm::Subdivision(quarters),
        Accents::NONE.with(0, true),
    )
}

fn beat(note: PlayedNote, heard_at_us: i64) -> Beat {
    let (is_count_in, bar, place) = match note.place {
        Place::CountIn { beat } => (true, 0, usize::from(beat)),
        Place::Bar { bar, note } => (false, bar, note),
    };
    Beat {
        heard_at_us,
        is_count_in,
        // Four thousand million bars take far longer than anyone plays.
        bar: u32::try_from(bar).unwrap_or(u32::MAX),
        note: u32::try_from(place).unwrap_or(u32::MAX),
        stroke: match note.stroke {
            sh4downome_core::Stroke::Accent => Stroke::Accent,
            sh4downome_core::Stroke::Normal => Stroke::Normal,
            sh4downome_core::Stroke::Rest => Stroke::Rest,
        },
        bpm: note.tempo.bpm(),
    }
}
