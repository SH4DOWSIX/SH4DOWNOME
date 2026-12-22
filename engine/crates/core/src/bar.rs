use crate::beats::Beats;
use crate::error::RhythmError;
use crate::meter::{Accents, TimeSignature};
use crate::pattern::{Pattern, Stroke};
use crate::polyrhythm::Polyrhythm;

/// What is played in each bar.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Rhythm {
    /// Fills one beat and repeats on every beat. Accents come from the bar, not the pattern.
    Subdivision(Pattern),
    /// Plays through at its own length, whatever the time signature. Accents come from the
    /// pattern.
    Custom(Pattern),
    /// Two sets of pulses. The main ones are accented.
    Polyrhythm(Polyrhythm),
}

/// One bar worked out in advance: every note and rest at its exact position.
///
/// Building a plan allocates memory. Reading it and changing its accents do not, so a finished
/// plan is safe to use on the audio thread.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct BarPlan {
    id: u32,
    notes: Vec<Slot>,
    length: Beats,
    beats_per_bar: u8,
    accents: Accents,
}

/// A note or rest at its place in the bar.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct PlannedNote {
    /// How far into the bar it starts.
    pub position: Beats,
    /// How it is played.
    pub stroke: Stroke,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Slot {
    position: Beats,
    source: StrokeSource,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum StrokeSource {
    Fixed(Stroke),
    /// The first note of a beat, accented when that beat is.
    BeatStart(u8),
}

impl BarPlan {
    /// Works out one bar.
    ///
    /// Fails if a note is not written this way with the time signature's beat (see
    /// [`crate::NoteLength::fits`]), or if a [`Rhythm::Subdivision`] does not fill exactly one
    /// beat.
    pub fn new(
        signature: TimeSignature,
        rhythm: &Rhythm,
        accents: Accents,
    ) -> Result<Self, RhythmError> {
        if let Rhythm::Subdivision(pattern) | Rhythm::Custom(pattern) = rhythm {
            let unit = signature.beat_unit();
            if !pattern.notes().iter().all(|note| note.length.fits(unit)) {
                return Err(RhythmError::NotWrittenWithBeat(unit));
            }
        }
        let beats_per_bar = signature.beats_per_bar();
        let bar = Beats::whole(u32::from(beats_per_bar));
        let (notes, length) = match rhythm {
            Rhythm::Subdivision(pattern) => (subdivision_notes(signature, pattern)?, bar),
            Rhythm::Custom(pattern) => (
                custom_notes(signature, pattern),
                pattern.length(signature.beat_unit()),
            ),
            Rhythm::Polyrhythm(polyrhythm) => (polyrhythm_notes(*polyrhythm, beats_per_bar), bar),
        };
        Ok(Self {
            id: 0,
            notes,
            length,
            beats_per_bar,
            accents,
        })
    }

    /// The same bar with this number, which comes back with every note that is played from it. It
    /// tells bars apart when one takes over from another. Without it, the number is 0.
    #[must_use]
    pub const fn with_id(mut self, id: u32) -> Self {
        self.id = id;
        self
    }

    /// The number given with [`BarPlan::with_id`].
    pub const fn id(&self) -> u32 {
        self.id
    }

    /// The note or rest at this place in the order, counting from 0.
    pub fn note(&self, index: usize) -> Option<PlannedNote> {
        self.notes.get(index).map(|slot| self.resolve(*slot))
    }

    /// Every note and rest, in order.
    pub fn notes(&self) -> impl Iterator<Item = PlannedNote> + '_ {
        self.notes.iter().map(|slot| self.resolve(*slot))
    }

    /// How long until the bar repeats. A custom pattern sets its own length.
    pub fn length(&self) -> Beats {
        self.length
    }

    /// How many beats the time signature has, which is also the length of a count-in.
    pub fn beats_per_bar(&self) -> u8 {
        self.beats_per_bar
    }

    /// Changes which beats are accented. Only affects subdivisions.
    pub fn set_accents(&mut self, accents: Accents) {
        self.accents = accents;
    }

    fn resolve(&self, slot: Slot) -> PlannedNote {
        let stroke = match slot.source {
            StrokeSource::Fixed(stroke) => stroke,
            StrokeSource::BeatStart(beat) if self.accents.contains(beat) => Stroke::Accent,
            StrokeSource::BeatStart(_) => Stroke::Normal,
        };
        PlannedNote {
            position: slot.position,
            stroke,
        }
    }
}

fn subdivision_notes(
    signature: TimeSignature,
    pattern: &Pattern,
) -> Result<Vec<Slot>, RhythmError> {
    let unit = signature.beat_unit();
    if pattern.length(unit) != Beats::ONE {
        return Err(RhythmError::DoesNotFillOneBeat);
    }
    let notes = (0..signature.beats_per_bar()).flat_map(|beat| {
        let beat_start = Beats::whole(u32::from(beat));
        pattern.placed_notes(unit).map(move |(offset, note)| Slot {
            position: beat_start + offset,
            source: match note.stroke {
                Stroke::Rest => StrokeSource::Fixed(Stroke::Rest),
                _ if offset == Beats::ZERO => StrokeSource::BeatStart(beat),
                _ => StrokeSource::Fixed(Stroke::Normal),
            },
        })
    });
    Ok(notes.collect())
}

fn custom_notes(signature: TimeSignature, pattern: &Pattern) -> Vec<Slot> {
    pattern
        .placed_notes(signature.beat_unit())
        .map(|(position, note)| fixed(position, note.stroke))
        .collect()
}

fn polyrhythm_notes(polyrhythm: Polyrhythm, beats_per_bar: u8) -> Vec<Slot> {
    let main = polyrhythm.main_pulses(beats_per_bar);
    let secondary = polyrhythm.secondary_pulses(beats_per_bar);
    let mut notes: Vec<Slot> = main
        .map(|position| fixed(position, Stroke::Accent))
        .chain(secondary.map(|position| fixed(position, Stroke::Normal)))
        .collect();
    // The sort keeps main pulses ahead of secondary ones at the same position, so where both land
    // together the accent is the one that stays.
    notes.sort_by_key(|slot| slot.position);
    notes.dedup_by_key(|slot| slot.position);
    notes
}

fn fixed(position: Beats, stroke: Stroke) -> Slot {
    Slot {
        position,
        source: StrokeSource::Fixed(stroke),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::note::{NoteLength, NoteValue};
    use crate::pattern::Note;
    use crate::polyrhythm::PolyrhythmSpan;
    use Stroke::{Accent, Normal, Rest};

    fn eighths(strokes: &[Stroke]) -> Pattern {
        let length = NoteLength::plain(NoteValue::Eighth);
        let notes = strokes.iter().map(|&stroke| Note { length, stroke });
        Pattern::new(notes.collect()).unwrap()
    }

    fn plan(top: u8, bottom: u8, rhythm: &Rhythm, accents: Accents) -> BarPlan {
        BarPlan::new(TimeSignature::new(top, bottom).unwrap(), rhythm, accents).unwrap()
    }

    fn strokes(plan: &BarPlan) -> Vec<Stroke> {
        plan.notes().map(|note| note.stroke).collect()
    }

    /// Positions as twelfths of a beat.
    fn twelfths(plan: &BarPlan) -> Vec<u64> {
        let twelfth = Beats::ONE.divided_by(12).unwrap().ticks();
        plan.notes().map(|n| n.position.ticks() / twelfth).collect()
    }

    #[test]
    fn a_subdivision_repeats_on_every_beat_with_accents_on_the_first_note() {
        let accents = Accents::NONE.with(0, true).with(2, true);
        let plan = plan(
            3,
            4,
            &Rhythm::Subdivision(eighths(&[Normal, Normal])),
            accents,
        );
        assert_eq!(twelfths(&plan), [0, 6, 12, 18, 24, 30]);
        assert_eq!(
            strokes(&plan),
            [Accent, Normal, Normal, Normal, Accent, Normal]
        );
        assert_eq!(plan.length(), Beats::whole(3));
    }

    #[test]
    fn a_rest_stays_silent_on_an_accented_beat() {
        let all = Accents::NONE.with(0, true).with(1, true);
        let plan = plan(2, 4, &Rhythm::Subdivision(eighths(&[Rest, Normal])), all);
        assert_eq!(strokes(&plan), [Rest, Normal, Rest, Normal]);
    }

    #[test]
    fn accents_can_change_without_a_new_plan() {
        let mut plan = plan(
            2,
            4,
            &Rhythm::Subdivision(eighths(&[Normal, Normal])),
            Accents::NONE,
        );
        plan.set_accents(Accents::NONE.with(1, true));
        assert_eq!(strokes(&plan), [Normal, Normal, Accent, Normal]);
    }

    #[test]
    fn a_subdivision_must_fill_one_beat() {
        let rhythm = Rhythm::Subdivision(eighths(&[Normal, Normal]));
        let compound = TimeSignature::new(6, 8).unwrap();
        assert_eq!(
            BarPlan::new(compound, &rhythm, Accents::NONE),
            Err(RhythmError::DoesNotFillOneBeat)
        );
    }

    #[test]
    fn a_custom_pattern_keeps_its_own_length_and_accents() {
        let rhythm = Rhythm::Custom(eighths(&[Normal, Accent, Rest]));
        let plan = plan(4, 4, &rhythm, Accents::NONE.with(0, true));
        assert_eq!(strokes(&plan), [Normal, Accent, Rest]);
        assert_eq!(plan.length() * 2, Beats::whole(3));
        assert_eq!(plan.beats_per_bar(), 4);
    }

    #[test]
    fn a_polyrhythm_plays_one_accent_where_both_sides_land_together() {
        let ratio = Polyrhythm::new(3, 2, PolyrhythmSpan::Beat).unwrap();
        let plan = plan(2, 4, &Rhythm::Polyrhythm(ratio), Accents::NONE);
        assert_eq!(twelfths(&plan), [0, 4, 6, 8, 12, 16, 18, 20]);
        assert_eq!(
            strokes(&plan),
            [
                Accent, Accent, Normal, Accent, Accent, Accent, Normal, Accent
            ]
        );
    }

    #[test]
    fn every_polyrhythm_is_in_order_without_doubles() {
        for main in 1..=16 {
            for secondary in 1..=16 {
                for span in [PolyrhythmSpan::Beat, PolyrhythmSpan::Bar] {
                    let ratio = Polyrhythm::new(main, secondary, span).unwrap();
                    let plan = plan(5, 4, &Rhythm::Polyrhythm(ratio), Accents::NONE);
                    let positions: Vec<_> = plan.notes().map(|note| note.position).collect();
                    assert!(positions.is_sorted_by(|a, b| a < b), "{main}:{secondary}");

                    let accented = strokes(&plan).iter().filter(|&&s| s == Accent).count();
                    assert_eq!(accented, ratio.main_pulses(5).count());
                }
            }
        }
    }
}
