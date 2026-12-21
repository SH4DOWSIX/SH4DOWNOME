use std::sync::mpsc::{self, TryRecvError};
use std::thread::{self, JoinHandle};
use std::time::Duration;

use sh4downome_audio::{Command, HeardEvent, OutputError, Player, PlayerEvent, SoundSet, Volume};
use sh4downome_core::{
    Accents, BarPlan, BeatUnit, Place, PlayedNote, Practice, Rhythm, RhythmError, Tempo,
    TimeSignature, TransportEvent, built_in_subdivisions,
};

use crate::api::{Beat, Status, Stroke, us_on_clock};

/// The player on a thread of its own, so that the interface never waits for it. Dropping it ends
/// the sound.
#[derive(Debug)]
pub struct Playback {
    /// Only empty while closing.
    requests: Option<mpsc::Sender<Request>>,
    thread: Option<JoinHandle<()>>,
}

/// Is told something, and gives whether it still wants to know.
type Watcher<T> = Box<dyn FnMut(T) -> bool + Send>;

enum Request {
    Start,
    Stop,
    ChangeTempo(Tempo),
    WatchBeats(Watcher<Beat>),
    WatchStatus(Watcher<Status>),
}

impl Playback {
    /// Gets ready to play quarter notes, with the first beat accented.
    pub fn open(bpm: u16, beats_per_bar: u8, volume_percent: u8) -> Result<Self, String> {
        let tempo = Tempo::new(bpm).map_err(|error| error.to_string())?;
        let bar = quarter_notes(beats_per_bar).map_err(|error| error.to_string())?;
        let volume = Volume::from_percent(volume_percent);
        let status = Status {
            is_playing: false,
            bpm,
            beats_per_bar,
            message: None,
        };
        let (requests, received) = mpsc::channel();
        let thread = thread::Builder::new()
            .name("playback".to_owned())
            .spawn(move || {
                let mut room = ControlRoom::new(status);
                // Loading the sounds takes a moment. Requests wait in the channel until then.
                match Player::open(SoundSet::Default, volume, bar, tempo) {
                    Ok(player) => room.run(player, &received),
                    Err(problem) => room.explain(&problem, &received),
                }
            })
            .map_err(|error| error.to_string())?;
        Ok(Self {
            requests: Some(requests),
            thread: Some(thread),
        })
    }

    /// Starts from the first beat.
    pub fn start(&self) {
        self.request(Request::Start);
    }

    /// Stops with a short fade.
    pub fn stop(&self) {
        self.request(Request::Stop);
    }

    /// Changes the tempo from the next note.
    pub fn change_tempo(&self, bpm: u16) -> Result<(), String> {
        let tempo = Tempo::new(bpm).map_err(|error| error.to_string())?;
        self.request(Request::ChangeTempo(tempo));
        Ok(())
    }

    /// Tells the watcher about every note from now on, until it returns false.
    pub fn watch_beats(&self, watcher: impl FnMut(Beat) -> bool + Send + 'static) {
        self.request(Request::WatchBeats(Box::new(watcher)));
    }

    /// Tells the watcher the status now and after each change, until it returns false.
    pub fn watch_status(&self, watcher: impl FnMut(Status) -> bool + Send + 'static) {
        self.request(Request::WatchStatus(Box::new(watcher)));
    }

    fn request(&self, request: Request) {
        if let Some(requests) = &self.requests {
            // Fails only if the thread panicked, and then there is nothing left to control.
            let _ = requests.send(request);
        }
    }
}

impl Drop for Playback {
    fn drop(&mut self) {
        self.requests = None;
        if let Some(thread) = self.thread.take() {
            // Fails only if the thread panicked, and the sound has ended either way.
            let _ = thread.join();
        }
    }
}

/// Passes requests on to the player, and news from the player on to everyone watching.
struct ControlRoom {
    status: Status,
    status_watchers: Vec<Watcher<Status>>,
    beat_watchers: Vec<Watcher<Beat>>,
}

impl ControlRoom {
    /// Beats are only reported about one sound card buffer ahead, so this has to be short.
    const LOOK_EVERY: Duration = Duration::from_millis(2);

    const fn new(status: Status) -> Self {
        Self {
            status,
            status_watchers: Vec::new(),
            beat_watchers: Vec::new(),
        }
    }

    /// Runs until the [`Playback`] is dropped.
    fn run(&mut self, mut player: Player, received: &mpsc::Receiver<Request>) {
        loop {
            match received.try_recv() {
                Ok(request) => self.follow(request, &mut player),
                Err(TryRecvError::Empty) => {
                    while let Some(event) = player.next_event() {
                        self.report(event);
                    }
                    thread::sleep(Self::LOOK_EVERY);
                }
                Err(TryRecvError::Disconnected) => return,
            }
        }
    }

    /// For when there is no player at all. Everyone who asks is told why.
    fn explain(&mut self, problem: &OutputError, received: &mpsc::Receiver<Request>) {
        self.status.message = Some(no_sound(problem));
        for request in received {
            if let Request::WatchStatus(watcher) = request {
                self.add_status_watcher(watcher);
            }
        }
    }

    fn follow(&mut self, request: Request, player: &mut Player) {
        match request {
            Request::Start => {
                player.send(Command::Start(Practice::default()));
                self.change_status(|status| status.is_playing = true);
            }
            Request::Stop => {
                player.send(Command::Stop);
                self.change_status(|status| status.is_playing = false);
            }
            Request::ChangeTempo(tempo) => {
                player.send(Command::ChangeTempo(tempo));
                self.change_status(|status| status.bpm = tempo.bpm());
            }
            Request::WatchBeats(watcher) => self.beat_watchers.push(watcher),
            Request::WatchStatus(watcher) => self.add_status_watcher(watcher),
        }
    }

    fn report(&mut self, event: PlayerEvent) {
        match event {
            PlayerEvent::Heard(HeardEvent { event, heard_at }) => match event {
                TransportEvent::Note(note) => {
                    let beat = beat(note, us_on_clock(heard_at));
                    self.beat_watchers.retain_mut(|watch| watch(beat.clone()));
                }
                TransportEvent::TimerEnded(_) => {
                    self.change_status(|status| status.is_playing = false);
                }
            },
            PlayerEvent::StoppedBySleep => self.change_status(|status| {
                status.is_playing = false;
                status.message = Some("Stopped, because the computer was asleep".to_owned());
            }),
            PlayerEvent::PlayingOn { .. } => self.change_status(|status| status.message = None),
            PlayerEvent::NoSound(problem) => {
                self.change_status(|status| status.message = Some(no_sound(&problem)));
            }
        }
    }

    fn change_status(&mut self, change: impl FnOnce(&mut Status)) {
        let before = self.status.clone();
        change(&mut self.status);
        if self.status != before {
            let status = &self.status;
            self.status_watchers
                .retain_mut(|watch| watch(status.clone()));
        }
    }

    fn add_status_watcher(&mut self, mut watcher: Watcher<Status>) {
        if watcher(self.status.clone()) {
            self.status_watchers.push(watcher);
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
