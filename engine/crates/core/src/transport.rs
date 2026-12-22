use std::num::NonZeroU32;

use crate::bar::{BarPlan, PlannedNote};
use crate::bar_queue::{BarQueue, Waiting};
use crate::beats::Beats;
use crate::meter::Accents;
use crate::pattern::Stroke;
use crate::practice::{BarCounter, Practice, SpeedTrainer, counted_bar};
use crate::timeline::{SamplePosition, SampleRate, Tempo, Timeline};

/// Plays bars one after another, and hands out each note with the sample where it starts.
///
/// Runs on the audio thread. Nothing here allocates or frees memory once it is built.
///
/// Changes made while playing never move a note that has already been handed out. While stopped,
/// they apply at once.
///
/// ```
/// use sh4downome_core::{
///     Accents, BarPlan, BeatUnit, Practice, Rhythm, SamplePosition, SampleRate, Tempo,
///     TimeSignature, Transport, TransportEvent, built_in_subdivisions,
/// };
///
/// let quarters = built_in_subdivisions(BeatUnit::Quarter)?.remove(0).pattern;
/// let bar = BarPlan::new(
///     TimeSignature::new(4, 4)?,
///     &Rhythm::Subdivision(quarters),
///     Accents::NONE.with(0, true),
/// )?;
/// let mut transport = Transport::new(SampleRate::new(48_000)?, bar, Tempo::new(120)?);
///
/// transport.start(Practice::default());
/// let mut starts = Vec::new();
/// while let Some(event) = transport.next_event(SamplePosition(48_001)) {
///     if let TransportEvent::Note(note) = event {
///         starts.push(note.sample.0);
///     }
/// }
/// assert_eq!(starts, [0, 24_000, 48_000]);
/// # Ok::<(), sh4downome_core::RhythmError>(())
/// ```
#[derive(Debug)]
pub struct Transport {
    sample_rate: SampleRate,
    bars: BarQueue,
    /// The section's own tempo. The speed trainer does not change it.
    tempo: Tempo,
    run: Option<Run>,
}

/// Something that happens during playback.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TransportEvent {
    /// A note or rest starts.
    Note(PlayedNote),
    /// The practice timer was set while playing, and counts from here.
    TimerSet(SamplePosition),
    /// The practice timer reached zero, and playback stopped.
    TimerEnded(SamplePosition),
}

/// A note or rest, and when it starts.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct PlayedNote {
    /// When it starts.
    pub sample: SamplePosition,
    /// How it is played.
    pub stroke: Stroke,
    /// The tempo from here on.
    pub tempo: Tempo,
    /// The [`BarPlan::id`] of the bar it belongs to. For a count-in, of the bar that follows.
    pub plan: u32,
    /// Which note it is.
    pub place: Place,
}

/// Where a note belongs. Everything counts from 0.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Place {
    /// A beat of the count-in.
    CountIn {
        /// Which beat.
        beat: u8,
    },
    /// A note or rest in the [`BarPlan`].
    Bar {
        /// Whole bars since playback started or the speed trainer last stepped up. A custom
        /// pattern that fits the bar evenly can start in the middle of one, or cover several.
        /// One that does not counts each play as a bar.
        bar: u64,
        /// Whole bars since this rhythm started playing: since playback started, or another
        /// section or rhythm took over. Counted as `bar` is, but a speed trainer step does not
        /// start it again.
        rhythm_bar: u64,
        /// Its place in the plan's order.
        note: usize,
    },
}

/// One stretch of playback, from start to stop.
#[derive(Debug)]
struct Run {
    practice: Practice,
    timeline: Timeline,
    /// When the timer reaches zero.
    ends_at: Option<SamplePosition>,
    /// Where a timer set while playing counts from, until that is handed out.
    timer_set_at: Option<SamplePosition>,
    /// Takes over at the next bar. `Some(None)` switches the speed trainer off.
    next_speed_trainer: Option<Option<SpeedTrainer>>,
    /// Where the current bar or count-in began.
    began: Beats,
    /// The bars finished since the last speed trainer step.
    bar_count: BarCounter,
    /// The bars finished since the playing rhythm took over.
    rhythm_bar_count: BarCounter,
    /// Takes over at the next note or rest.
    next_tempo: Option<Tempo>,
    next: Next,
}

/// The next thing to hand out. Past the last beat or note, it is whatever starts the next bar.
#[derive(Clone, Copy, Debug)]
enum Next {
    Start,
    CountIn { beat: u8 },
    Bar { note: usize },
}

impl Transport {
    /// A stopped transport.
    pub const fn new(sample_rate: SampleRate, bar: BarPlan, tempo: Tempo) -> Self {
        Self {
            sample_rate,
            bars: BarQueue::new(bar),
            tempo,
            run: None,
        }
    }

    /// Starts from the first beat, at the section's own tempo. Samples count from 0 again.
    pub fn start(&mut self, practice: Practice) {
        self.stop();
        self.run = Some(Run {
            practice,
            timeline: Timeline::new(self.sample_rate, self.tempo),
            ends_at: practice
                .timer_seconds
                .map(|seconds| samples_in(seconds, self.sample_rate)),
            timer_set_at: None,
            next_speed_trainer: None,
            began: Beats::ZERO,
            bar_count: BarCounter::default(),
            rhythm_bar_count: BarCounter::default(),
            next_tempo: None,
            next: Next::Start,
        });
    }

    /// Stops playback. Nothing more is handed out.
    pub fn stop(&mut self) {
        self.run = None;
        self.bars.advance();
    }

    /// Whether playback has started and not stopped.
    pub const fn is_playing(&self) -> bool {
        self.run.is_some()
    }

    /// Changes the tempo from the next note or rest.
    ///
    /// The speed trainer carries on from the new tempo, and the section keeps its own. If another
    /// section is waiting to start, the new tempo is for that section.
    pub fn change_tempo(&mut self, tempo: Tempo) {
        let for_waiting_section = self.bars.change_waiting_tempo(tempo);
        let mut speed_trainer_is_on = false;
        if let Some(run) = &mut self.run {
            speed_trainer_is_on = run.chosen_speed_trainer().is_some();
            if !for_waiting_section {
                run.next_tempo = Some(tempo);
            }
        }
        if for_waiting_section || !speed_trainer_is_on {
            self.tempo = tempo;
        }
    }

    /// Changes the practice tools while playing. While stopped, it does nothing, because each start
    /// brings its own.
    ///
    /// `now` is the first sample that has not been played. A new timer value counts from there, and
    /// a [`TransportEvent::TimerSet`] says so. The speed trainer starts, stops or changes at the next
    /// bar, and counts bars from there. Once it stops, the tempo stays where it is. The count-in is
    /// used at the next speed trainer step.
    pub fn change_practice(&mut self, practice: Practice, now: SamplePosition) {
        let Some(run) = &mut self.run else {
            return;
        };
        if practice.timer_seconds != run.practice.timer_seconds {
            run.practice.timer_seconds = practice.timer_seconds;
            run.ends_at = practice.timer_seconds.map(|seconds| {
                SamplePosition(
                    now.0
                        .saturating_add(samples_in(seconds, self.sample_rate).0),
                )
            });
            run.timer_set_at = practice.timer_seconds.map(|_| now);
        }
        if practice.speed_trainer != run.chosen_speed_trainer() {
            run.next_speed_trainer = Some(practice.speed_trainer);
        }
        run.practice.count_in = practice.count_in;
    }

    /// Changes which beats are accented, from the next note.
    ///
    /// If another section or time signature is waiting to start, the accents are for that one.
    pub fn change_accents(&mut self, accents: Accents) {
        self.bars.change_accents(accents);
    }

    /// Changes the time signature or rhythm from the start of the next bar. For a custom pattern,
    /// that is the next time it starts.
    ///
    /// Gives back a bar that is no longer needed. Free it on another thread.
    #[must_use = "dropping a bar frees memory, which the audio thread must not do"]
    pub fn change_bar(&mut self, bar: BarPlan) -> Option<BarPlan> {
        let unneeded = self.bars.change_bar(bar);
        self.apply_if_stopped();
        unneeded
    }

    /// Carries on with another section from the start of the next bar.
    ///
    /// Gives back a bar that is no longer needed. Free it on another thread.
    #[must_use = "dropping a bar frees memory, which the audio thread must not do"]
    pub fn change_section(&mut self, bar: BarPlan, tempo: Tempo) -> Option<BarPlan> {
        let unneeded = self.bars.change_section(bar, tempo);
        self.tempo = tempo;
        self.apply_if_stopped();
        unneeded
    }

    /// Carries on at the same moment, on a sound card with another sample rate.
    ///
    /// Samples since the start are counted at the new rate from here on.
    pub fn change_sample_rate(&mut self, sample_rate: SampleRate) {
        if let Some(run) = &mut self.run {
            run.timeline.change_sample_rate(sample_rate);
            run.ends_at = run
                .ends_at
                .map(|end| end.at_other_rate(self.sample_rate, sample_rate));
            run.timer_set_at = run
                .timer_set_at
                .map(|set| set.at_other_rate(self.sample_rate, sample_rate));
        }
        self.sample_rate = sample_rate;
    }

    fn apply_if_stopped(&mut self) {
        if self.run.is_none() {
            self.bars.advance();
        }
    }

    /// The next event before this sample, or `None` if there are no more.
    ///
    /// Call it until it returns `None`, with the end of the audio block being filled.
    pub fn next_event(&mut self, before: SamplePosition) -> Option<TransportEvent> {
        let run = self.run.as_mut()?;
        if let Some(set) = run.timer_set_at {
            if set >= before {
                return None;
            }
            run.timer_set_at = None;
            return Some(TransportEvent::TimerSet(set));
        }
        let position = run.next_position(self.bars.playing());
        let sample = run.timeline.sample_at(position);
        if let Some(end) = run.ends_at.filter(|&end| end <= sample) {
            if end >= before {
                return None;
            }
            self.stop();
            return Some(TransportEvent::TimerEnded(end));
        }
        if sample >= before {
            return None;
        }
        if run.is_bar_over(self.bars.playing()) {
            run.enter_next_bar(position, &mut self.bars);
        } else {
            run.apply_next_tempo(position);
        }
        let (place, stroke) = run.take_note(self.bars.playing())?;
        Some(TransportEvent::Note(PlayedNote {
            sample,
            stroke,
            tempo: run.timeline.tempo(),
            plan: self.bars.playing().id(),
            place,
        }))
    }
}

impl Run {
    /// The speed trainer as it was chosen last, also when that waits for the next bar.
    fn chosen_speed_trainer(&self) -> Option<SpeedTrainer> {
        self.next_speed_trainer
            .unwrap_or(self.practice.speed_trainer)
    }

    /// Where the next note starts.
    fn next_position(&self, bar: &BarPlan) -> Beats {
        self.began
            + match self.next {
                Next::Start => Beats::ZERO,
                // One past the last beat is the end of the count-in.
                Next::CountIn { beat } => Beats::whole(u32::from(beat)),
                Next::Bar { note } => bar.note(note).map_or(bar.length(), |note| note.position),
            }
    }

    fn is_bar_over(&self, bar: &BarPlan) -> bool {
        match self.next {
            Next::Start => true,
            Next::CountIn { beat } => beat >= bar.beats_per_bar(),
            Next::Bar { note } => bar.note(note).is_none(),
        }
    }

    fn enter_next_bar(&mut self, position: Beats, bars: &mut BarQueue) {
        if let Next::Bar { .. } = self.next {
            let bar = bars.playing();
            let counted = counted_bar(bar.length(), bar.beats_per_bar());
            self.bar_count = self.bar_count.after(bar.length(), counted);
            self.rhythm_bar_count = self.rhythm_bar_count.after(bar.length(), counted);
        }
        match bars.advance() {
            Waiting::Nothing => {}
            Waiting::Bar => {
                self.bar_count.drop_part();
                self.rhythm_bar_count = BarCounter::default();
            }
            Waiting::Section(tempo) => {
                self.bar_count.drop_part();
                self.rhythm_bar_count = BarCounter::default();
                self.next_tempo = Some(tempo);
            }
        }
        self.apply_next_tempo(position);
        if let Some(speed_trainer) = self.next_speed_trainer.take() {
            self.practice.speed_trainer = speed_trainer;
            self.bar_count = BarCounter::default();
        }

        let count_in_is_due = match self.next {
            Next::Start => true,
            Next::CountIn { .. } => false,
            Next::Bar { .. } => self.step_up_if_due(position),
        };
        self.began = position;
        self.next = if self.practice.count_in && count_in_is_due {
            Next::CountIn { beat: 0 }
        } else {
            Next::Bar { note: 0 }
        };
    }

    fn apply_next_tempo(&mut self, position: Beats) {
        if let Some(tempo) = self.next_tempo.take() {
            self.timeline.change_tempo(position, tempo);
        }
    }

    /// Raises the tempo from here on if enough bars have been played.
    fn step_up_if_due(&mut self, position: Beats) -> bool {
        let next_tempo = self
            .practice
            .speed_trainer
            .filter(|trainer| self.bar_count.whole_bars() >= u64::from(trainer.bars_per_step.get()))
            .and_then(|trainer| trainer.next_tempo(self.timeline.tempo()));
        let Some(tempo) = next_tempo else {
            return false;
        };
        self.timeline.change_tempo(position, tempo);
        self.bar_count = BarCounter::default();
        true
    }

    /// Moves past the next note.
    fn take_note(&mut self, bar: &BarPlan) -> Option<(Place, Stroke)> {
        match self.next {
            Next::Start => None,
            Next::CountIn { beat } => {
                self.next = Next::CountIn { beat: beat + 1 };
                let stroke = if beat == 0 {
                    Stroke::Accent
                } else {
                    Stroke::Normal
                };
                Some((Place::CountIn { beat }, stroke))
            }
            Next::Bar { note } => {
                self.next = Next::Bar { note: note + 1 };
                let PlannedNote { position, stroke } = bar.note(note)?;
                let counted = counted_bar(bar.length(), bar.beats_per_bar());
                let place = Place::Bar {
                    bar: self.bar_count.after(position, counted).whole_bars(),
                    rhythm_bar: self.rhythm_bar_count.after(position, counted).whole_bars(),
                    note,
                };
                Some((place, stroke))
            }
        }
    }
}

fn samples_in(seconds: NonZeroU32, sample_rate: SampleRate) -> SamplePosition {
    SamplePosition(u64::from(seconds.get()) * u64::from(sample_rate.hz()))
}
