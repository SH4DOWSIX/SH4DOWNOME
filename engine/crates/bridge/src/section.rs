//! Sections and practice tools, as Dart and the Beat Window know them.

use std::num::{NonZeroU16, NonZeroU32};

use flutter_rust_bridge::frb;
use sh4downome_core::{
    Accents, BarPlan, BuiltInSubdivision, NoteLength, Pattern, PolyrhythmSpan, Rhythm, RhythmError,
    Tempo, TimeSignature, built_in_subdivisions, convert_old_beats,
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

/// Whether this time signature is compound: a top number of 6, 9, 12 or more threes, over any
/// bottom number, with beats of a dotted note. 6/8 has two dotted-quarter beats, 6/4 two
/// dotted-half beats.
#[frb(sync)]
pub fn is_compound(time_top: u8, time_bottom: u8) -> bool {
    TimeSignature::new(time_top, time_bottom).is_ok_and(TimeSignature::is_compound)
}

/// How many beats a bar of this time signature has: 6/8 and 6/4 have two. Fails if there is no
/// such time signature.
#[frb(sync)]
pub fn beats_in_bar(time_top: u8, time_bottom: u8) -> Result<u8, String> {
    TimeSignature::new(time_top, time_bottom)
        .map(TimeSignature::beats_per_bar)
        .map_err(|error| error.to_string())
}

/// Whether this note is written this way in this time signature. Any note can be plain, any but
/// a 64th dotted, and any but a whole note a triplet. Every other tuplet fills one beat, so it is
/// written in the one note that does so: five 16ths with a quarter-note beat, five eighths with a
/// half-note beat, two eighths with a dotted-quarter beat.
#[frb(sync)]
pub fn can_be_written(note: Note, time_top: u8, time_bottom: u8) -> bool {
    let Ok(time) = TimeSignature::new(time_top, time_bottom) else {
        return false;
    };
    sh4downome_core::Note::try_from(note).is_ok_and(|note| note.length.fits(time.beat_unit()))
}

/// A section from a file written before 5.0.1, as it is played now.
#[derive(Clone, Debug, PartialEq, Eq)]
#[frb(non_opaque)]
pub struct OldSection {
    /// Written for the beat of its time signature.
    pub section: Section,
    /// Whether it plays exactly as before. If not, its tempo was rounded to whole BPM, or its
    /// rhythm could not be written and is now one note on each beat.
    pub is_exact: bool,
}

/// Reads a section saved before 5.0.1, or by the Qt app, which counted a quarter-note beat in
/// every simple time signature and only time signatures over 8 as compound. Each note is written
/// again as the note that lasts as long with the beat its time signature has now, so it sounds
/// the same: eighths on a quarter-note beat of 2/2 become quarters on a half-note beat. 6/4 and
/// others that have become compound have a third of the tempo. Fails only if the section could
/// not be played before either.
#[frb(sync)]
pub fn read_old_section(section: Section) -> Result<OldSection, String> {
    read_old(&section).map_err(|error| error.to_string())
}

fn read_old(section: &Section) -> Result<OldSection, RhythmError> {
    let time = TimeSignature::new(section.time_top, section.time_bottom)?;
    let rhythm = section.rhythm()?;
    let accents: Accents = section.accents.iter().copied().collect();
    let converted = convert_old_beats(time, &rhythm, accents, section.bpm);
    let beats = converted.signature.beats_per_bar();
    let (notes, is_custom, polyrhythm) = match converted.rhythm {
        Rhythm::Subdivision(pattern) => (notes_of(&pattern), false, None),
        Rhythm::Custom(pattern) => (notes_of(&pattern), true, None),
        Rhythm::Polyrhythm(ratio) => (
            section.notes.clone(),
            section.is_custom,
            Some(Polyrhythm {
                main: ratio.main(),
                secondary: ratio.secondary(),
                is_per_beat: ratio.span() == PolyrhythmSpan::Beat,
            }),
        ),
    };
    // A polyrhythm keeps the notes to go back to, as they were.
    let notes = if polyrhythm.is_some() {
        let old = section.clone();
        let without = Section {
            polyrhythm: None,
            ..old
        };
        match read_old(&without) {
            Ok(read) if read.section.time_bottom == converted.signature.bottom() => {
                read.section.notes
            }
            _ => built_in_subdivisions(converted.signature.beat_unit())
                .ok()
                .and_then(|all| all.into_iter().next())
                .map_or(notes, |first| notes_of(&first.pattern)),
        }
    } else {
        notes
    };
    Ok(OldSection {
        section: Section {
            label: section.label.clone(),
            bpm: converted.bpm,
            time_top: converted.signature.top(),
            time_bottom: converted.signature.bottom(),
            accents: (0..beats)
                .map(|beat| converted.accents.contains(beat))
                .collect(),
            notes,
            is_custom,
            polyrhythm,
        },
        is_exact: converted.is_exact,
    })
}

fn notes_of(pattern: &Pattern) -> Vec<Note> {
    pattern.notes().iter().map(|&note| note.into()).collect()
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
        let rhythm = self.rhythm()?;
        let accents: Accents = self.accents.iter().copied().collect();
        let time = TimeSignature::new(self.time_top, self.time_bottom)?;
        BarPlan::new(time, &rhythm, accents)
    }

    fn rhythm(&self) -> Result<Rhythm, RhythmError> {
        Ok(match self.core_polyrhythm()? {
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
        })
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
            None if note.is_dotted => NoteLength::dotted(value),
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
            name: subdivision.name.clone(),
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
        let every_time = [2, 4, 8, 16]
            .into_iter()
            .flat_map(|bottom| (1..=32).map(move |top| (top, bottom)));
        for (time_top, time_bottom) in every_time {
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
        assert!(is_compound(6, 4));
        assert!(is_compound(12, 16));
        assert!(!is_compound(3, 8));
        assert!(!is_compound(0, 8));
        assert_eq!(beats_in_bar(6, 8), Ok(2));
        assert_eq!(beats_in_bar(6, 4), Ok(2));
        assert_eq!(beats_in_bar(3, 8), Ok(3));
        assert_eq!(beats_in_bar(5, 4), Ok(5));
        assert!(beats_in_bar(4, 3).is_err());
    }

    #[test]
    fn the_first_subdivision_is_the_beat_note() {
        let first = |top, bottom| subdivisions_in(top, bottom).unwrap().remove(0).notes[0];
        let plain = |value| note(value, Stroke::Normal);
        let dotted = |value| Note {
            is_dotted: true,
            ..plain(value)
        };
        assert_eq!(first(2, 2), plain(NoteValue::Half));
        assert_eq!(first(4, 4), plain(NoteValue::Quarter));
        assert_eq!(first(3, 8), plain(NoteValue::Eighth));
        assert_eq!(first(5, 16), plain(NoteValue::Sixteenth));
        assert_eq!(first(6, 4), dotted(NoteValue::Half));
        assert_eq!(first(6, 8), dotted(NoteValue::Quarter));
        assert_eq!(first(12, 16), dotted(NoteValue::Eighth));
    }

    #[test]
    fn only_notes_written_this_way_in_the_time_signature_can_be_written() {
        let quarter = note(NoteValue::Quarter, Stroke::Normal);
        let tuplet = |value, number| Note {
            tuplet: Some(number),
            ..note(value, Stroke::Normal)
        };
        let dotted = |value| Note {
            is_dotted: true,
            ..note(value, Stroke::Normal)
        };
        assert!(can_be_written(quarter, 4, 4));
        assert!(can_be_written(dotted(NoteValue::Quarter), 4, 4));
        assert!(can_be_written(dotted(NoteValue::Whole), 12, 8));
        assert!(!can_be_written(dotted(NoteValue::SixtyFourth), 4, 4));
        assert!(can_be_written(tuplet(NoteValue::Half, 3), 4, 4));
        assert!(!can_be_written(tuplet(NoteValue::Whole, 3), 4, 4));
        // Five in a beat are 16ths over 4, eighths over 2, 32nds over 8.
        assert!(can_be_written(tuplet(NoteValue::Sixteenth, 5), 4, 4));
        assert!(!can_be_written(tuplet(NoteValue::Quarter, 5), 4, 4));
        assert!(can_be_written(tuplet(NoteValue::Eighth, 5), 2, 2));
        assert!(can_be_written(tuplet(NoteValue::ThirtySecond, 5), 3, 8));
        // Two in a beat are a tuplet only in compound time.
        assert!(can_be_written(tuplet(NoteValue::Eighth, 2), 6, 8));
        assert!(can_be_written(tuplet(NoteValue::Quarter, 2), 6, 4));
        assert!(!can_be_written(tuplet(NoteValue::Eighth, 2), 4, 4));
        assert!(!can_be_written(quarter, 4, 3));
    }

    #[test]
    fn old_sections_are_written_for_their_beat() {
        let old = |top, bottom, bpm, notes| Section {
            bpm,
            time_top: top,
            time_bottom: bottom,
            accents: vec![true],
            ..section(notes)
        };
        let eighths = vec![note(NoteValue::Eighth, Stroke::Normal); 2];

        let read = read_old_section(old(2, 2, 60, eighths.clone())).unwrap();
        assert!(read.is_exact);
        assert_eq!(read.section.bpm, 60);
        assert_eq!(
            read.section.notes,
            vec![note(NoteValue::Quarter, Stroke::Normal); 2]
        );
        assert_eq!(read.section.accents, [true, false]);

        let read = read_old_section(old(6, 4, 120, eighths.clone())).unwrap();
        assert!(read.is_exact);
        assert_eq!(read.section.bpm, 40);
        assert_eq!(read.section.notes, vec![eighths[0]; 6]);
        assert_eq!(read.section.accents, [true, false]);
        assert!(bar_of(&read.section).is_ok());

        let read = read_old_section(old(6, 4, 115, eighths)).unwrap();
        assert!(!read.is_exact);
        assert_eq!(read.section.bpm, 38);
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
