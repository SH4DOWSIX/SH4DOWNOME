//! Sections and practice tools, as Dart and the Beat Window know them.

use std::num::{NonZeroU16, NonZeroU32};

use flutter_rust_bridge::frb;
use sh4downome_core::{
    Accents, BarPlan, BuiltInSubdivision, NoteLength, Pattern, PolyrhythmSpan, Rhythm, RhythmError,
    Tempo, TimeSignature, built_in_subdivisions,
};

/// How a note is played.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Stroke {
    /// The accented click.
    Accent,
    /// The normal click.
    Normal,
    /// Silent.
    Rest,
}

/// A written note, before any dot or tuplet.
#[allow(missing_docs, reason = "the names say it")]
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum NoteValue {
    Whole,
    Half,
    Quarter,
    Eighth,
    Sixteenth,
    ThirtySecond,
    SixtyFourth,
}

/// One note or rest, as it is written.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[frb(non_opaque)]
pub struct Note {
    /// The written note, without its dot or tuplet.
    pub value: NoteValue,
    /// Whether it has a dot. A note in a tuplet cannot.
    pub is_dotted: bool,
    /// The number over the tuplet, if it is in one.
    pub tuplet: Option<u8>,
    /// How it is played.
    pub stroke: Stroke,
}

/// Two sets of evenly spread clicks, such as 3:2.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[frb(non_opaque)]
pub struct Polyrhythm {
    /// The first number of the ratio. These clicks are accented.
    pub main: u8,
    /// The second number of the ratio.
    pub secondary: u8,
    /// Whether the ratio fits into every beat, rather than once into the bar.
    pub is_per_beat: bool,
}

/// A part of a piece, with everything the engine needs to play it.
#[derive(Clone, Debug, PartialEq, Eq)]
#[frb(non_opaque)]
pub struct Section {
    /// As the user named it.
    pub label: String,
    /// Its own tempo, which the speed trainer does not change.
    pub bpm: u16,
    /// The top number of the time signature.
    pub time_top: u8,
    /// The bottom number of the time signature.
    pub time_bottom: u8,
    /// Whether each beat is accented. Beats without a setting are not.
    pub accents: Vec<bool>,
    /// The subdivision of one beat, or the whole custom pattern.
    pub notes: Vec<Note>,
    /// Whether `notes` is a custom pattern, with its own length and accents.
    pub is_custom: bool,
    /// Played instead of `notes`.
    pub polyrhythm: Option<Polyrhythm>,
}

/// The practice tools to use from the moment playback starts.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
#[frb(non_opaque)]
pub struct Practice {
    /// Play one bar of beats first.
    pub has_count_in: bool,
    /// Stop after this many seconds. None or 0 is never.
    pub timer_seconds: Option<u32>,
    /// Raise the tempo while playing.
    pub speed_trainer: Option<SpeedTrainer>,
}

/// Raises the tempo every few bars.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[frb(non_opaque)]
pub struct SpeedTrainer {
    /// How many bars to play at each tempo.
    pub bars_per_step: u16,
    /// How much faster each step is.
    pub step_bpm: u16,
    /// The tempo to stop at.
    pub highest_bpm: u16,
}

/// Where everything in a section's bar is, for drawing it. Positions are in beats from the start.
#[derive(Clone, Debug, PartialEq)]
#[frb(non_opaque)]
pub struct Bar {
    /// How long until it repeats. A custom pattern has its own length, which may not be whole.
    pub length: f64,
    /// How many beats the time signature has, which is also the length of a count-in.
    pub beats_per_bar: u8,
    /// Every note and rest, in the order they are played.
    pub notes: Vec<BarNote>,
    /// The main clicks of a polyrhythm.
    pub main_pulses: Vec<f64>,
    /// The secondary clicks of a polyrhythm.
    pub secondary_pulses: Vec<f64>,
}

/// A note or rest at its place in the bar.
#[derive(Clone, Copy, Debug, PartialEq)]
#[frb(non_opaque)]
pub struct BarNote {
    /// Where it starts.
    pub position: f64,
    /// How it is played.
    pub stroke: Stroke,
}

/// Whether this time signature has beats of a dotted quarter, as 6/8 has.
#[frb(sync)]
pub fn is_compound(time_top: u8, time_bottom: u8) -> bool {
    TimeSignature::new(time_top, time_bottom).is_ok_and(TimeSignature::is_compound)
}

/// How many beats a bar of this time signature has: 6/8 has two. Fails if there is no such time
/// signature.
#[frb(sync)]
pub fn beats_in_bar(time_top: u8, time_bottom: u8) -> Result<u8, String> {
    TimeSignature::new(time_top, time_bottom)
        .map(TimeSignature::beats_per_bar)
        .map_err(|error| error.to_string())
}

/// Whether this note can be written: only some note values can be dotted, and each allows some
/// tuplets.
#[frb(sync)]
pub fn can_be_written(note: Note) -> bool {
    sh4downome_core::Note::try_from(note).is_ok()
}

/// The tabs that built-in subdivisions are grouped under.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum SubdivisionGroup {
    /// Equal notes.
    Standard,
    /// Mixed note values.
    Composite,
    /// Equal notes that do not divide the beat in the usual way.
    Tuplet,
}

/// A built-in rhythm that fills one beat.
#[derive(Clone, Debug, PartialEq, Eq)]
#[frb(non_opaque)]
pub struct Subdivision {
    /// Where it is listed.
    pub group: SubdivisionGroup,
    /// What it is called on the screen.
    pub name: String,
    /// Its notes. None are rests or accents.
    pub notes: Vec<Note>,
}

/// Every built-in subdivision that fits this time signature, in the order they are listed. The
/// first has one note. Fails if there is no such time signature.
#[frb(sync)]
pub fn subdivisions_in(time_top: u8, time_bottom: u8) -> Result<Vec<Subdivision>, String> {
    TimeSignature::new(time_top, time_bottom)
        .and_then(|time| built_in_subdivisions(time.beat_unit()))
        .map(|all| all.iter().map(Into::into).collect())
        .map_err(|error| error.to_string())
}

/// Works out a section's bar. Fails if the section cannot be played.
#[frb(sync)]
pub fn bar_of(section: &Section) -> Result<Bar, String> {
    describe(section).map_err(|error| error.to_string())
}

fn describe(section: &Section) -> Result<Bar, RhythmError> {
    let plan = section.plan()?;
    let beats_per_bar = plan.beats_per_bar();
    let (main_pulses, secondary_pulses) = match section.core_polyrhythm()? {
        Some(polyrhythm) => (
            in_beats(polyrhythm.main_pulses(beats_per_bar)),
            in_beats(polyrhythm.secondary_pulses(beats_per_bar)),
        ),
        None => Default::default(),
    };
    Ok(Bar {
        length: plan.length().to_f64(),
        beats_per_bar,
        notes: plan
            .notes()
            .map(|note| BarNote {
                position: note.position.to_f64(),
                stroke: note.stroke.into(),
            })
            .collect(),
        main_pulses,
        secondary_pulses,
    })
}

fn in_beats(positions: impl Iterator<Item = sh4downome_core::Beats>) -> Vec<f64> {
    positions.map(sh4downome_core::Beats::to_f64).collect()
}

impl Section {
    pub(crate) fn tempo(&self) -> Result<Tempo, RhythmError> {
        Tempo::new(self.bpm)
    }

    /// The bar as the engine plays it.
    pub(crate) fn plan(&self) -> Result<BarPlan, RhythmError> {
        let rhythm = match self.core_polyrhythm()? {
            Some(polyrhythm) => Rhythm::Polyrhythm(polyrhythm),
            None => {
                let notes = self.notes.iter().map(|&note| note.try_into());
                let pattern = Pattern::new(notes.collect::<Result<_, _>>()?)?;
                if self.is_custom {
                    Rhythm::Custom(pattern)
                } else {
                    Rhythm::Subdivision(pattern)
                }
            }
        };
        let accents: Accents = self.accents.iter().copied().collect();
        let time = TimeSignature::new(self.time_top, self.time_bottom)?;
        BarPlan::new(time, &rhythm, accents)
    }

    fn core_polyrhythm(&self) -> Result<Option<sh4downome_core::Polyrhythm>, RhythmError> {
        let to_core = |ratio: Polyrhythm| {
            let span = if ratio.is_per_beat {
                PolyrhythmSpan::Beat
            } else {
                PolyrhythmSpan::Bar
            };
            sh4downome_core::Polyrhythm::new(ratio.main, ratio.secondary, span)
        };
        self.polyrhythm.map(to_core).transpose()
    }
}

impl TryFrom<Practice> for sh4downome_core::Practice {
    type Error = RhythmError;

    /// A speed trainer that never steps up is left out.
    fn try_from(practice: Practice) -> Result<Self, RhythmError> {
        let speed_trainer = match practice.speed_trainer {
            Some(trainer) => {
                let highest = Tempo::new(trainer.highest_bpm)?;
                NonZeroU16::new(trainer.bars_per_step)
                    .zip(NonZeroU16::new(trainer.step_bpm))
                    .map(|(bars_per_step, step_bpm)| sh4downome_core::SpeedTrainer {
                        bars_per_step,
                        step_bpm,
                        highest,
                    })
            }
            None => None,
        };
        Ok(Self {
            count_in: practice.has_count_in,
            speed_trainer,
            timer_seconds: practice.timer_seconds.and_then(NonZeroU32::new),
        })
    }
}

impl TryFrom<Note> for sh4downome_core::Note {
    type Error = RhythmError;

    fn try_from(note: Note) -> Result<Self, RhythmError> {
        let value = note.value.into();
        let length = match note.tuplet {
            Some(number) => NoteLength::tuplet(value, number)?,
            None if note.is_dotted => NoteLength::dotted(value)?,
            None => NoteLength::plain(value),
        };
        let stroke = match note.stroke {
            Stroke::Accent => sh4downome_core::Stroke::Accent,
            Stroke::Normal => sh4downome_core::Stroke::Normal,
            Stroke::Rest => sh4downome_core::Stroke::Rest,
        };
        Ok(Self { length, stroke })
    }
}

impl From<&BuiltInSubdivision> for Subdivision {
    fn from(subdivision: &BuiltInSubdivision) -> Self {
        Self {
            group: match subdivision.group {
                sh4downome_core::SubdivisionGroup::Standard => SubdivisionGroup::Standard,
                sh4downome_core::SubdivisionGroup::Composite => SubdivisionGroup::Composite,
                sh4downome_core::SubdivisionGroup::Tuplet => SubdivisionGroup::Tuplet,
            },
            name: subdivision.name.to_owned(),
            notes: subdivision
                .pattern
                .notes()
                .iter()
                .map(|&note| note.into())
                .collect(),
        }
    }
}

impl From<sh4downome_core::Note> for Note {
    fn from(note: sh4downome_core::Note) -> Self {
        Self {
            value: note.length.value().into(),
            is_dotted: note.length.is_dotted(),
            tuplet: note.length.tuplet_number(),
            stroke: note.stroke.into(),
        }
    }
}

impl From<sh4downome_core::Stroke> for Stroke {
    fn from(stroke: sh4downome_core::Stroke) -> Self {
        match stroke {
            sh4downome_core::Stroke::Accent => Self::Accent,
            sh4downome_core::Stroke::Normal => Self::Normal,
            sh4downome_core::Stroke::Rest => Self::Rest,
        }
    }
}

impl From<NoteValue> for sh4downome_core::NoteValue {
    fn from(value: NoteValue) -> Self {
        match value {
            NoteValue::Whole => Self::Whole,
            NoteValue::Half => Self::Half,
            NoteValue::Quarter => Self::Quarter,
            NoteValue::Eighth => Self::Eighth,
            NoteValue::Sixteenth => Self::Sixteenth,
            NoteValue::ThirtySecond => Self::ThirtySecond,
            NoteValue::SixtyFourth => Self::SixtyFourth,
        }
    }
}

impl From<sh4downome_core::NoteValue> for NoteValue {
    fn from(value: sh4downome_core::NoteValue) -> Self {
        match value {
            sh4downome_core::NoteValue::Whole => Self::Whole,
            sh4downome_core::NoteValue::Half => Self::Half,
            sh4downome_core::NoteValue::Quarter => Self::Quarter,
            sh4downome_core::NoteValue::Eighth => Self::Eighth,
            sh4downome_core::NoteValue::Sixteenth => Self::Sixteenth,
            sh4downome_core::NoteValue::ThirtySecond => Self::ThirtySecond,
            sh4downome_core::NoteValue::SixtyFourth => Self::SixtyFourth,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn note(value: NoteValue, stroke: Stroke) -> Note {
        Note {
            value,
            is_dotted: false,
            tuplet: None,
            stroke,
        }
    }

    fn section(notes: Vec<Note>) -> Section {
        Section {
            label: "Section 1".to_owned(),
            bpm: 120,
            time_top: 2,
            time_bottom: 4,
            accents: vec![true],
            notes,
            is_custom: false,
            polyrhythm: None,
        }
    }

    fn positions(bar: &Bar) -> Vec<f64> {
        bar.notes.iter().map(|note| note.position).collect()
    }

    fn strokes(bar: &Bar) -> Vec<Stroke> {
        bar.notes.iter().map(|note| note.stroke).collect()
    }

    #[test]
    fn a_subdivision_fills_the_bar() {
        use Stroke::{Accent, Normal};
        let bar = bar_of(&section(vec![note(NoteValue::Eighth, Normal); 2])).unwrap();
        assert_eq!(positions(&bar), [0.0, 0.5, 1.0, 1.5]);
        assert_eq!(strokes(&bar), [Accent, Normal, Normal, Normal]);
        assert_eq!(bar.length, 2.0);
    }

    #[test]
    fn a_custom_pattern_has_its_own_length_and_accents() {
        use Stroke::{Accent, Rest};
        let dotted = Note {
            is_dotted: true,
            ..note(NoteValue::Eighth, Rest)
        };
        let custom = Section {
            is_custom: true,
            ..section(vec![dotted, note(NoteValue::Eighth, Accent)])
        };
        let bar = bar_of(&custom).unwrap();
        assert_eq!(positions(&bar), [0.0, 0.75]);
        assert_eq!(strokes(&bar), [Rest, Accent]);
        assert_eq!(bar.length, 1.25);
    }

    #[test]
    fn a_polyrhythm_shows_both_sides() {
        let ratio = |is_per_beat| Section {
            polyrhythm: Some(Polyrhythm {
                main: 4,
                secondary: 2,
                is_per_beat,
            }),
            ..section(Vec::new())
        };
        let bar = bar_of(&ratio(false)).unwrap();
        assert_eq!(bar.main_pulses, [0.0, 0.5, 1.0, 1.5]);
        assert_eq!(bar.secondary_pulses, [0.0, 1.0]);
        assert_eq!(bar.length, 2.0);
        assert_eq!(bar_of(&ratio(true)).unwrap().main_pulses.len(), 8);
    }

    #[test]
    fn every_listed_subdivision_can_be_played() {
        for (time_top, time_bottom) in [(4, 4), (6, 8)] {
            let listed = subdivisions_in(time_top, time_bottom).unwrap();
            assert_eq!(listed[0].notes.len(), 1);
            for subdivision in listed {
                let playing = Section {
                    time_top,
                    time_bottom,
                    ..section(subdivision.notes)
                };
                assert!(bar_of(&playing).is_ok(), "{}", subdivision.name);
            }
        }
        assert!(subdivisions_in(4, 3).is_err());
    }

    #[test]
    fn compound_time_is_told_apart() {
        assert!(is_compound(6, 8));
        assert!(!is_compound(3, 8));
        assert!(!is_compound(6, 4));
        assert!(!is_compound(0, 8));
        assert_eq!(beats_in_bar(6, 8), Ok(2));
        assert_eq!(beats_in_bar(3, 8), Ok(3));
        assert_eq!(beats_in_bar(5, 4), Ok(5));
        assert!(beats_in_bar(4, 3).is_err());
    }

    #[test]
    fn only_notes_that_exist_can_be_written() {
        let quarter = note(NoteValue::Quarter, Stroke::Normal);
        let tuplet = |value, number| Note {
            tuplet: Some(number),
            ..note(value, Stroke::Normal)
        };
        assert!(can_be_written(quarter));
        assert!(can_be_written(Note {
            is_dotted: true,
            ..quarter
        }));
        assert!(!can_be_written(Note {
            is_dotted: true,
            ..note(NoteValue::ThirtySecond, Stroke::Normal)
        }));
        assert!(can_be_written(tuplet(NoteValue::Quarter, 7)));
        assert!(!can_be_written(tuplet(NoteValue::Quarter, 8)));
        assert!(can_be_written(tuplet(NoteValue::ThirtySecond, 3)));
        assert!(!can_be_written(tuplet(NoteValue::ThirtySecond, 5)));
        assert!(!can_be_written(tuplet(NoteValue::Whole, 3)));
    }

    #[test]
    fn what_cannot_be_played_is_refused() {
        assert!(bar_of(&section(Vec::new())).is_err());
        let half_a_beat = section(vec![note(NoteValue::Eighth, Stroke::Normal)]);
        assert!(bar_of(&half_a_beat).is_err());
        let no_such_time = Section {
            time_bottom: 3,
            ..section(vec![note(NoteValue::Quarter, Stroke::Normal)])
        };
        assert!(bar_of(&no_such_time).is_err());
    }

    #[test]
    fn practice_tools_that_do_nothing_are_left_out() {
        let practice = Practice {
            has_count_in: true,
            timer_seconds: Some(0),
            speed_trainer: Some(SpeedTrainer {
                bars_per_step: 0,
                step_bpm: 2,
                highest_bpm: 180,
            }),
        };
        let expected = sh4downome_core::Practice {
            count_in: true,
            ..Default::default()
        };
        assert_eq!(practice.try_into(), Ok(expected));
    }
}
