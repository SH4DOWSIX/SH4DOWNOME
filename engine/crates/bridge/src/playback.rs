use std::fmt::Write;
use std::sync::atomic::{AtomicU32, Ordering};
use std::sync::mpsc::{self, TryRecvError};
use std::sync::{Arc, OnceLock};
use std::thread::{self, JoinHandle};
use std::time::Duration;

use sh4downome_audio::{
    Checkup, CheckupReport, Command, HeardEvent, MOST_OF_CALLBACK_TIME, OutputError, Player,
    PlayerEvent, SoundSet, Volume,
};
use sh4downome_core::{BarPlan, Place, PlayedNote, RhythmError, Tempo, TransportEvent};

use crate::api::{Beat, Status, us_on_clock};
use crate::news::News;
use crate::section::{Practice, Section};

/// The player on a thread of its own, so that the interface never waits for it. Dropping it ends
/// the sound.
#[derive(Debug)]
pub struct Playback {
    /// Only empty while closing.
    orders: Option<mpsc::Sender<Order>>,
    thread: Option<JoinHandle<()>>,
    /// The [`Status::bar_id`] of the last section.
    bar_id: AtomicU32,
    /// Once the player is open.
    checkup: Arc<OnceLock<Checkup>>,
}

/// Something for the player to do, and what the status says from then on.
struct Order {
    command: Command,
    announce: Box<dyn FnOnce(&mut Status) + Send>,
}

impl Playback {
    /// Beats are only reported about one sound card buffer ahead, so this has to be short.
    const LOOK_EVERY: Duration = Duration::from_millis(2);
    const FIRST_BAR_ID: u32 = 1;

    /// Gets ready to play this section.
    pub fn open(
        section: Section,
        sound: SoundSet,
        volume_percent: u8,
        news: News,
    ) -> Result<Self, String> {
        let tempo = section.tempo().map_err(in_words)?;
        let bar = section
            .plan()
            .map_err(in_words)?
            .with_id(Self::FIRST_BAR_ID);
        let volume = Volume::from_percent(volume_percent);
        news.change_status(|status| {
            status.section = Some(section);
            status.bar_id = Self::FIRST_BAR_ID;
        });
        let (orders, received) = mpsc::channel();
        let checkup = Arc::new(OnceLock::new());
        let found = checkup.clone();
        let thread = thread::Builder::new()
            .name("playback".to_owned())
            .spawn(move || {
                // Loading the sounds takes a moment. Orders wait in the channel until then.
                match Player::open(sound, volume, bar, tempo) {
                    Ok(player) => {
                        let _ = found.set(player.checkup());
                        run(player, &received, &news);
                    }
                    Err(problem) => {
                        news.change_status(|status| status.message = Some(no_sound(&problem)));
                    }
                }
            })
            .map_err(|error| error.to_string())?;
        Ok(Self {
            orders: Some(orders),
            thread: Some(thread),
            bar_id: AtomicU32::new(Self::FIRST_BAR_ID),
            checkup,
        })
    }

    /// How well the sound card was kept supplied since the last time this was asked. Nothing
    /// until the player is open.
    pub fn take_checkup(&self) -> Option<CheckupReport> {
        self.checkup.get().map(Checkup::take)
    }

    /// Starts from the first beat.
    pub fn start(&self, practice: Practice) -> Result<(), String> {
        let command = Command::Start(practice.try_into().map_err(in_words)?);
        self.send(command, move |status| {
            status.is_playing = true;
            status.timer_from_us = None;
            status.has_trainer_tempo = practice.speed_trainer.is_some();
            status.practice = practice;
        });
        Ok(())
    }

    /// Changes the practice tools while playing. While stopped, the next start brings them.
    pub fn change_practice(&self, practice: Practice) -> Result<(), String> {
        let command = Command::ChangePractice(practice.try_into().map_err(in_words)?);
        self.send(command, move |status| {
            if !status.is_playing {
                return;
            }
            if practice.timer_seconds != status.practice.timer_seconds {
                // The player tells when the new one counts from.
                status.timer_from_us = None;
            }
            status.has_trainer_tempo |= practice.speed_trainer.is_some();
            status.practice = practice;
        });
        Ok(())
    }

    /// Stops with a short fade.
    pub fn stop(&self) {
        self.send(Command::Stop, announce_stop);
    }

    /// Changes the tempo from the next note.
    pub fn change_tempo(&self, bpm: u16) -> Result<(), String> {
        let tempo = Tempo::new(bpm).map_err(in_words)?;
        self.send(Command::ChangeTempo(tempo), move |status| {
            // While the speed trainer runs, the section keeps its own tempo.
            let has_speed_trainer = status.is_playing && status.practice.speed_trainer.is_some();
            if has_speed_trainer {
                return;
            }
            status.has_trainer_tempo = false;
            if let Some(section) = &mut status.section {
                section.bpm = bpm;
            }
        });
        Ok(())
    }

    /// Carries on with this section from the next bar.
    pub fn change_section(&self, section: Section) -> Result<(), String> {
        let tempo = section.tempo().map_err(in_words)?;
        let (plan, bar_id) = self.next_plan(&section)?;
        let take_over = take_over(section, bar_id);
        self.send(Command::ChangeSection(plan, tempo), move |status| {
            // The speed trainer carries on from the section's tempo, if it is on.
            status.has_trainer_tempo = status.is_playing && status.practice.speed_trainer.is_some();
            take_over(status);
        });
        Ok(())
    }

    /// Plays the rhythm of this section from the next bar. The tempo goes on as it is, also when the
    /// speed trainer has raised it.
    pub fn change_rhythm(&self, section: Section) -> Result<(), String> {
        let (plan, bar_id) = self.next_plan(&section)?;
        self.send(Command::ChangeBar(plan), take_over(section, bar_id));
        Ok(())
    }

    /// Changes which beats are accented, from the next note.
    pub fn change_accents(&self, accents: Vec<bool>) {
        let command = Command::ChangeAccents(accents.iter().copied().collect());
        self.send(command, move |status| {
            if let Some(section) = &mut status.section {
                section.accents = accents;
            }
        });
    }

    /// Changes the volume at once, from 0 to 100.
    pub fn change_volume(&self, percent: u8) {
        self.send_only(Command::ChangeVolume(Volume::from_percent(percent)));
    }

    /// For commands that the status does not tell about.
    pub fn send_only(&self, command: Command) {
        self.send(command, |_| {});
    }

    /// The bar of this section, with a number of its own.
    fn next_plan(&self, section: &Section) -> Result<(BarPlan, u32), String> {
        let plan = section.plan().map_err(in_words)?;
        let bar_id = self.bar_id.fetch_add(1, Ordering::Relaxed).wrapping_add(1);
        Ok((plan.with_id(bar_id), bar_id))
    }

    fn send(&self, command: Command, announce: impl FnOnce(&mut Status) + Send + 'static) {
        if let Some(orders) = &self.orders {
            let announce = Box::new(announce);
            // Fails only without a player, and the status says why there is none.
            let _ = orders.send(Order { command, announce });
        }
    }
}

impl Drop for Playback {
    fn drop(&mut self) {
        self.orders = None;
        if let Some(thread) = self.thread.take() {
            // Fails only if the thread panicked, and the sound has ended either way.
            let _ = thread.join();
        }
    }
}

/// Passes orders on to the player and its events on to the news, until the [`Playback`] is
/// dropped.
fn run(mut player: Player, received: &mpsc::Receiver<Order>, news: &News) {
    loop {
        match received.try_recv() {
            Ok(Order { command, announce }) => {
                player.send(command);
                news.change_status(announce);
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
    news.change_status(announce_stop);
}

fn take_over(section: Section, bar_id: u32) -> impl FnOnce(&mut Status) {
    move |status| {
        status.section = Some(section);
        status.bar_id = bar_id;
    }
}

fn announce_stop(status: &mut Status) {
    status.is_playing = false;
    status.timer_from_us = None;
    status.has_trainer_tempo = false;
}

fn announce_event(event: PlayerEvent, news: &News) {
    match event {
        PlayerEvent::Heard(HeardEvent { event, heard_at }) => match event {
            TransportEvent::Note(note) => {
                let beat = beat(note, us_on_clock(heard_at));
                if beat.bar == 0 && beat.note == 0 {
                    news.change_status(|status| announce_first(&beat, status));
                }
                news.report(&beat);
            }
            TransportEvent::TimerSet(_) => news.change_status(|status| {
                status.timer_from_us = Some(us_on_clock(heard_at));
            }),
            TransportEvent::TimerEnded(_) => news.change_status(announce_stop),
        },
        PlayerEvent::StoppedBySleep => news.change_status(|status| {
            announce_stop(status);
            status.message = Some("Stopped, because the computer was asleep".to_owned());
        }),
        PlayerEvent::PlayingOn { .. } => news.change_status(|status| status.message = None),
        PlayerEvent::NoSound(problem) => {
            news.change_status(|status| status.message = Some(no_sound(&problem)));
        }
    }
}

fn announce_first(beat: &Beat, status: &mut Status) {
    // The count-in comes before the first bar. Later speed trainer steps count from 0 again.
    if status.is_playing && status.timer_from_us.is_none() {
        status.timer_from_us = Some(beat.heard_at_us);
    }
}

fn no_sound(problem: &OutputError) -> String {
    format!("No sound: {problem}")
}

fn in_words(error: RhythmError) -> String {
    error.to_string()
}

fn beat(note: PlayedNote, heard_at_us: i64) -> Beat {
    let (is_count_in, bar, rhythm_bar, place) = match note.place {
        Place::CountIn { beat } => (true, 0, 0, usize::from(beat)),
        Place::Bar {
            bar,
            rhythm_bar,
            note,
        } => (false, bar, rhythm_bar, note),
    };
    Beat {
        heard_at_us,
        bar_id: note.plan,
        is_count_in,
        // Four thousand million bars take far longer than anyone plays.
        bar: u32::try_from(bar).unwrap_or(u32::MAX),
        rhythm_bar: u32::try_from(rhythm_bar).unwrap_or(u32::MAX),
        note: u32::try_from(place).unwrap_or(u32::MAX),
        stroke: note.stroke.into(),
        bpm: note.tempo.bpm(),
    }
}

/// A checkup as `cargo xtask phone proof` reads it, one `name=value` on each line.
#[cfg_attr(
    not(target_os = "android"),
    allow(dead_code, reason = "only the Android app asks for it")
)]
pub fn checkup_in_lines(report: Option<CheckupReport>) -> String {
    let Some(report) = report else {
        return "player=none\n".to_owned();
    };
    let mut lines = String::new();
    // Writing to a string cannot fail.
    let _ = write!(
        lines,
        "player=open\n\
         callbacks={}\n\
         sound_ms={}\n\
         worst_share={:.4}\n\
         limit={}\n\
         slow_callbacks={}\n\
         dropouts={}\n",
        report.callbacks,
        report.sound.as_millis(),
        report.worst_share,
        MOST_OF_CALLBACK_TIME,
        report.slow_callbacks,
        report.dropouts,
    );
    lines
}

#[cfg(test)]
mod tests {
    use std::time::Duration;

    use super::*;

    #[test]
    fn writes_a_checkup_in_lines() {
        let report = CheckupReport {
            callbacks: 300_000,
            sound: Duration::from_micros(600_012_345),
            worst_share: 0.063_12,
            slow_callbacks: 0,
            dropouts: 2,
        };
        assert_eq!(
            checkup_in_lines(Some(report)),
            "player=open\ncallbacks=300000\nsound_ms=600012\nworst_share=0.0631\nlimit=0.25\n\
             slow_callbacks=0\ndropouts=2\n"
        );
    }

    #[test]
    fn says_when_there_is_no_player() {
        assert_eq!(checkup_in_lines(None), "player=none\n");
    }
}
