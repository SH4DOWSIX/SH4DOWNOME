use std::num::NonZeroU32;

use crate::bar::{BarPlan, PlannedNote};
use crate::beats::Beats;
use crate::pattern::Stroke;
use crate::practice::{BarCounter, Practice};
use crate::timeline::{SamplePosition, SampleRate, Tempo, Timeline};

/// Plays bars one after another, and hands out each note with the sample where it starts.
///
/// Runs on the audio thread. Nothing here allocates or frees memory once it is built.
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
    bar: BarPlan,
    /// The section's own tempo. The speed trainer does not change it.
    tempo: Tempo,
    run: Option<Run>,
}

/// Something that happens during playback.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TransportEvent {
    /// A note or rest starts.
    Note(PlayedNote),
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
        /// pattern can start in the middle of one, or cover several.
        bar: u64,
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
    /// Where the current bar or count-in began.
    began: Beats,
    /// The bars finished since the last speed trainer step.
    bars: BarCounter,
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
            bar,
            tempo,
            run: None,
        }
    }

    /// Starts from the first beat, at the section's own tempo. Samples count from 0 again.
    pub fn start(&mut self, practice: Practice) {
        self.run = Some(Run {
            practice,
            timeline: Timeline::new(self.sample_rate, self.tempo),
            ends_at: practice
                .timer_seconds
                .map(|seconds| samples_in(seconds, self.sample_rate)),
            began: Beats::ZERO,
            bars: BarCounter::default(),
            next: Next::Start,
        });
    }

    /// Stops playback. Nothing more is handed out.
    pub fn stop(&mut self) {
        self.run = None;
    }

    /// Whether playback has started and not stopped.
    pub const fn is_playing(&self) -> bool {
        self.run.is_some()
    }

    /// The next event before this sample, or `None` if there are no more.
    ///
    /// Call it until it returns `None`, with the end of the audio block being filled.
    pub fn next_event(&mut self, before: SamplePosition) -> Option<TransportEvent> {
        let run = self.run.as_mut()?;
        let sample = run.next_sample(&self.bar);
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
        run.take_note(&self.bar)
            .map(|(place, stroke)| PlayedNote {
                sample,
                stroke,
                tempo: run.timeline.tempo(),
                place,
            })
            .map(TransportEvent::Note)
    }
}

impl Run {
    /// When the next note starts.
    fn next_sample(&self, bar: &BarPlan) -> SamplePosition {
        let offset = match self.next {
            Next::Start => Beats::ZERO,
            // One past the last beat is the end of the count-in.
            Next::CountIn { beat } => Beats::whole(u32::from(beat)),
            Next::Bar { note } => bar.note(note).map_or(bar.length(), |note| note.position),
        };
        self.timeline.sample_at(self.began + offset)
    }

    /// Moves past the next note, going into a new bar if that is where it is.
    fn take_note(&mut self, bar: &BarPlan) -> Option<(Place, Stroke)> {
        self.enter_next_bar_if_due(bar);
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
                let bars = self.bars.after(position, bar.beats_per_bar());
                let bar = bars.whole_bars();
                Some((Place::Bar { bar, note }, stroke))
            }
        }
    }

    fn enter_next_bar_if_due(&mut self, bar: &BarPlan) {
        let first_note = Next::Bar { note: 0 };
        let count_in = Next::CountIn { beat: 0 };
        match self.next {
            Next::Start if self.practice.count_in => self.next = count_in,
            Next::Start => self.next = first_note,
            Next::CountIn { beat } if beat >= bar.beats_per_bar() => {
                self.began = self.began + Beats::whole(u32::from(beat));
                self.next = first_note;
            }
            Next::Bar { note } if bar.note(note).is_none() => {
                self.began = self.began + bar.length();
                self.bars = self.bars.after(bar.length(), bar.beats_per_bar());
                let stepped_up = self.step_up_if_due();
                self.next = if stepped_up && self.practice.count_in {
                    count_in
                } else {
                    first_note
                };
            }
            Next::CountIn { .. } | Next::Bar { .. } => {}
        }
    }

    /// Raises the tempo from here on if enough bars have been played.
    fn step_up_if_due(&mut self) -> bool {
        let next_tempo = self
            .practice
            .speed_trainer
            .filter(|trainer| self.bars.whole_bars() >= u64::from(trainer.bars_per_step.get()))
            .and_then(|trainer| trainer.next_tempo(self.timeline.tempo()));
        let Some(tempo) = next_tempo else {
            return false;
        };
        self.timeline.change_tempo(self.began, tempo);
        self.bars = BarCounter::default();
        true
    }
}

fn samples_in(seconds: NonZeroU32, sample_rate: SampleRate) -> SamplePosition {
    SamplePosition(u64::from(seconds.get()) * u64::from(sample_rate.hz()))
}
