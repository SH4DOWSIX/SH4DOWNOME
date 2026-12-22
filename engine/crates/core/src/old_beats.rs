//! Reads bars written for the beats of version 4, and of this app before 5.0.1.
//!
//! Those counted the beat as a quarter note in every simple time signature, whatever its bottom
//! number, and only time signatures over 8 as compound. So 3/8 had three quarter-note beats, 2/2
//! two, and 6/4 six. A tuplet other than a triplet filled one beat whatever note it was written
//! in, so a "quarter-note quintuplet" played five notes in one beat.
//!
//! Now every beat is the note the time signature names (see [`TimeSignature::beat_unit`]). Each
//! old note is written again as the note that lasts exactly as long, so a bar sounds the same.
//! Only a time signature that has become compound, such as 6/4, plays at a new tempo: three of
//! its old beats are one beat now, so the tempo is a third, rounded to whole BPM.
//!
//! A simple time signature whose notes cannot be written with its beat, such as 32nds in 5/16,
//! which would be 128ths, becomes the same top number over 4: the quarter-note beat it played.

use crate::bar::Rhythm;
use crate::beats::{BeatUnit, Beats};
use crate::meter::{Accents, TimeSignature};
use crate::note::{NoteLength, NoteValue};
use crate::pattern::{Note, Pattern, Stroke};
use crate::polyrhythm::{Polyrhythm, PolyrhythmSpan};
use crate::subdivision::built_in_subdivisions;

/// A bar as the old beats played it, written for the beat of its time signature.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ConvertedBar {
    /// The time signature: the same one, or over 4 where the notes cannot be written otherwise.
    pub signature: TimeSignature,
    /// What is played.
    pub rhythm: Rhythm,
    /// Which beats are accented.
    pub accents: Accents,
    /// Beats per minute of the new beat.
    pub bpm: u16,
    /// Whether it plays exactly as before. If not, either the tempo was rounded, or the rhythm
    /// could not be written with the new beat and is now one note on each beat. Only a time
    /// signature that has become compound can lose its rhythm.
    pub is_exact: bool,
}

/// How the old beats played a bar of this time signature, rhythm, accents and tempo, written for
/// its beat now.
pub fn convert_old_beats(
    signature: TimeSignature,
    rhythm: &Rhythm,
    accents: Accents,
    bpm: u16,
) -> ConvertedBar {
    let converted = convert(signature, rhythm, accents, bpm);
    if converted.is_exact || signature.is_compound() || signature.bottom() == 4 {
        return converted;
    }
    // The beat was a quarter note, so the same notes are written over 4 as they were.
    match TimeSignature::new(signature.top(), 4) {
        Ok(over_four) => convert(over_four, rhythm, accents, bpm),
        Err(_) => converted,
    }
}

fn convert(signature: TimeSignature, rhythm: &Rhythm, accents: Accents, bpm: u16) -> ConvertedBar {
    let old = Old::of(signature);
    let unit = signature.beat_unit();
    let bpm_now = if old.beats_per_beat == 1 {
        bpm
    } else {
        // Rounded to the nearest whole BPM, halves upwards.
        ((bpm + 1) / 3).max(1)
    };
    let tempo_is_exact = bpm.is_multiple_of(u16::from(old.beats_per_beat));

    let converted = match rhythm {
        Rhythm::Subdivision(pattern) => old.subdivision(pattern, accents, signature),
        Rhythm::Custom(pattern) => old
            .pattern(pattern.notes())
            .map(|pattern| (Rhythm::Custom(pattern), accents)),
        Rhythm::Polyrhythm(polyrhythm) => old
            .polyrhythm(*polyrhythm)
            .map(|polyrhythm| (Rhythm::Polyrhythm(polyrhythm), old.accents(accents))),
    };
    match converted {
        Some((rhythm, accents)) => ConvertedBar {
            signature,
            rhythm,
            accents,
            bpm: bpm_now,
            is_exact: tempo_is_exact,
        },
        None => ConvertedBar {
            signature,
            rhythm: one_note_per_beat(unit, rhythm),
            accents: old.accents(accents),
            bpm: bpm_now,
            is_exact: false,
        },
    }
}

/// How the old beats saw a time signature.
struct Old {
    /// The old beat note: a quarter, or a dotted quarter over 8.
    unit: BeatUnit,
    /// The beat note now.
    new_unit: BeatUnit,
    /// How many old beats make one beat now: 3 where a time signature has become compound.
    beats_per_beat: u8,
    /// How many beats the old bar had.
    beats_per_bar: u8,
}

impl Old {
    fn of(signature: TimeSignature) -> Self {
        let was_compound = signature.is_compound() && signature.bottom() == 8;
        let (unit, beats_per_bar) = if was_compound {
            (BeatUnit::DottedQuarter, signature.top() / 3)
        } else {
            (BeatUnit::Quarter, signature.top())
        };
        let beats_per_beat = if signature.is_compound() && !was_compound {
            3
        } else {
            1
        };
        Self {
            unit,
            new_unit: signature.beat_unit(),
            beats_per_beat,
            beats_per_bar,
        }
    }

    /// Old accents on the beats that are still beats.
    fn accents(&self, accents: Accents) -> Accents {
        (0..self.beats_per_bar)
            .step_by(usize::from(self.beats_per_beat))
            .map(|beat| accents.contains(beat))
            .collect()
    }

    fn subdivision(
        &self,
        pattern: &Pattern,
        accents: Accents,
        signature: TimeSignature,
    ) -> Option<(Rhythm, Accents)> {
        if self.beats_per_beat == 1 {
            let pattern = self.pattern(pattern.notes())?;
            return Some((Rhythm::Subdivision(pattern), accents));
        }
        // Three old beats make one beat now. If only those are accented, the subdivision is the
        // old one three times. Otherwise each old beat is written out in a custom bar, with its
        // first note accented as the old beat was.
        let only_new_beats = (0..self.beats_per_bar)
            .all(|beat| !accents.contains(beat) || beat % self.beats_per_beat == 0);
        if only_new_beats {
            let notes = pattern.notes().repeat(usize::from(self.beats_per_beat));
            let pattern = self.pattern(&notes)?;
            return Some((Rhythm::Subdivision(pattern), self.accents(accents)));
        }
        let notes: Vec<Note> = (0..signature.top())
            .flat_map(|beat| {
                pattern
                    .notes()
                    .iter()
                    .enumerate()
                    .map(move |(index, &note)| {
                        let stroke = match note.stroke {
                            Stroke::Rest => Stroke::Rest,
                            _ if index == 0 && accents.contains(beat) => Stroke::Accent,
                            _ => Stroke::Normal,
                        };
                        Note { stroke, ..note }
                    })
            })
            .collect();
        let pattern = self.pattern(&notes)?;
        Some((Rhythm::Custom(pattern), Accents::NONE))
    }

    /// The same notes, each written as the note that lasts as long with the new beat.
    fn pattern(&self, notes: &[Note]) -> Option<Pattern> {
        let written = notes.iter().map(|note| {
            let length = self.length(note.length)?;
            Some(Note { length, ..*note })
        });
        Pattern::new(written.collect::<Option<_>>()?).ok()
    }

    fn length(&self, old: NoteLength) -> Option<NoteLength> {
        let beats = old
            .in_beats(self.unit)
            .divided_by(u32::from(self.beats_per_beat))?;
        written_as(beats, old, self.new_unit)
    }

    fn polyrhythm(&self, polyrhythm: Polyrhythm) -> Option<Polyrhythm> {
        match polyrhythm.span() {
            // The bar lasts as long as before.
            PolyrhythmSpan::Bar => Some(polyrhythm),
            PolyrhythmSpan::Beat => {
                let times = self.beats_per_beat;
                Polyrhythm::new(
                    polyrhythm.main().checked_mul(times)?,
                    polyrhythm.secondary().checked_mul(times)?,
                    PolyrhythmSpan::Beat,
                )
                .ok()
            }
        }
    }
}

/// The note that lasts exactly this long with this beat, as close to how `old` was written as
/// can be: its note moved as far as the beat moved, then the same tuplet, then a plain note, a
/// dotted note, or a triplet. None if no note lasts exactly this long.
fn written_as(beats: Beats, old: NoteLength, unit: BeatUnit) -> Option<NoteLength> {
    let candidates = NoteValue::ALL.into_iter().flat_map(|value| {
        let tuplets = (2..=9).filter_map(move |number| NoteLength::tuplet(value, number).ok());
        [NoteLength::plain(value), NoteLength::dotted(value)]
            .into_iter()
            .chain(tuplets)
    });
    let preference = |length: &NoteLength| {
        let same_change =
            length.is_dotted() == old.is_dotted() && length.tuplet_number() == old.tuplet_number();
        let same_tuplet =
            length.tuplet_number().is_some() && length.tuplet_number() == old.tuplet_number();
        match (same_change, same_tuplet, length.tuplet_number()) {
            (true, _, _) => 0,
            (_, true, _) => 1,
            (_, _, None) if !length.is_dotted() => 2,
            (_, _, None) => 3,
            (_, _, Some(3)) => 4,
            _ => 5,
        }
    };
    candidates
        .filter(|length| length.fits(unit) && length.in_beats(unit) == beats)
        .min_by_key(preference)
}

/// The beat note on every beat, or `fallback` if that cannot be made.
fn one_note_per_beat(unit: BeatUnit, fallback: &Rhythm) -> Rhythm {
    let first = built_in_subdivisions(unit)
        .ok()
        .and_then(|all| all.into_iter().next());
    first.map_or_else(
        || fallback.clone(),
        |subdivision| Rhythm::Subdivision(subdivision.pattern),
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::bar::BarPlan;

    fn notes(lengths: &[NoteLength]) -> Pattern {
        let notes = lengths.iter().map(|&length| Note {
            length,
            stroke: Stroke::Normal,
        });
        Pattern::new(notes.collect()).unwrap()
    }

    fn signature(top: u8, bottom: u8) -> TimeSignature {
        TimeSignature::new(top, bottom).unwrap()
    }

    /// Where each click falls, in seconds, at this tempo.
    fn clicks(signature: TimeSignature, rhythm: &Rhythm, accents: Accents, bpm: u16) -> Vec<f64> {
        let plan = BarPlan::new(signature, rhythm, accents).unwrap();
        plan.notes()
            .map(|note| note.position.to_f64() * 60.0 / f64::from(bpm))
            .collect()
    }

    use NoteValue::{Eighth, Half, Quarter, Sixteenth};

    #[test]
    fn four_four_and_six_eight_are_left_alone() {
        for (top, bottom, pattern) in [
            (4, 4, notes(&[NoteLength::plain(Eighth); 2])),
            (6, 8, notes(&[NoteLength::plain(Eighth); 3])),
        ] {
            let rhythm = Rhythm::Subdivision(pattern);
            let converted = convert_old_beats(signature(top, bottom), &rhythm, Accents::NONE, 97);
            assert_eq!(converted.rhythm, rhythm);
            assert_eq!(converted.bpm, 97);
            assert!(converted.is_exact);
        }
    }

    #[test]
    fn two_two_is_written_in_quarters_and_sounds_the_same() {
        // "Elegy for the Arctic": eighths on a quarter-note beat at 60, now quarters on a half.
        let old = Rhythm::Subdivision(notes(&[NoteLength::plain(Eighth); 2]));
        let converted = convert_old_beats(signature(2, 2), &old, Accents::NONE, 60);
        assert_eq!(
            converted.rhythm,
            Rhythm::Subdivision(notes(&[NoteLength::plain(Quarter); 2]))
        );
        assert_eq!(converted.bpm, 60);
        assert!(converted.is_exact);
    }

    #[test]
    fn three_eight_is_written_in_eighths() {
        let old = Rhythm::Subdivision(notes(&[NoteLength::plain(Quarter)]));
        let converted = convert_old_beats(signature(3, 8), &old, Accents::NONE, 120);
        assert_eq!(
            converted.rhythm,
            Rhythm::Subdivision(notes(&[NoteLength::plain(Eighth)]))
        );
    }

    #[test]
    fn six_four_has_two_beats_at_a_third_of_the_tempo() {
        // "Ancora 6/8": eighths on six quarter-note beats.
        let old = Rhythm::Subdivision(notes(&[NoteLength::plain(Eighth); 2]));
        let six_four = signature(6, 4);
        for (bpm, now, exact) in [(120, 40, true), (115, 38, false), (110, 37, false)] {
            let converted = convert_old_beats(six_four, &old, Accents::NONE, bpm);
            assert_eq!(
                converted.rhythm,
                Rhythm::Subdivision(notes(&[NoteLength::plain(Eighth); 6]))
            );
            assert_eq!(converted.bpm, now, "{bpm}");
            assert_eq!(converted.is_exact, exact, "{bpm}");
        }
        // At 120 every click falls where it did.
        let converted = convert_old_beats(six_four, &old, Accents::NONE, 120);
        let before: Vec<f64> = (0..12).map(|eighth| f64::from(eighth) * 0.25).collect();
        let after = clicks(six_four, &converted.rhythm, converted.accents, 40);
        assert_eq!(after.len(), before.len());
        for (a, b) in after.iter().zip(&before) {
            assert!((a - b).abs() < 1e-9, "{after:?}");
        }
    }

    #[test]
    fn accents_off_the_new_beats_are_kept_in_a_custom_bar() {
        let old = Rhythm::Subdivision(notes(&[NoteLength::plain(Quarter)]));
        let accents = Accents::NONE.with(0, true).with(2, true);
        let converted = convert_old_beats(signature(6, 4), &old, accents, 60);
        let Rhythm::Custom(pattern) = &converted.rhythm else {
            panic!("{converted:?}");
        };
        let strokes: Vec<Stroke> = pattern.notes().iter().map(|note| note.stroke).collect();
        use Stroke::{Accent, Normal};
        assert_eq!(strokes, [Accent, Normal, Accent, Normal, Normal, Normal]);
        assert_eq!(converted.bpm, 20);
        assert!(converted.is_exact);
    }

    #[test]
    fn old_tuplets_are_written_as_the_note_that_fills_the_beat() {
        // A quintuplet of quarters filled one quarter-note beat: it is 16ths.
        let old = Rhythm::Subdivision(notes(&[NoteLength::tuplet(Quarter, 5).unwrap(); 5]));
        let converted = convert_old_beats(signature(4, 4), &old, Accents::NONE, 100);
        let quintuplet = NoteLength::tuplet(Sixteenth, 5).unwrap();
        assert_eq!(
            converted.rhythm,
            Rhythm::Subdivision(notes(&[quintuplet; 5]))
        );
        assert!(converted.is_exact);

        // Two in a beat is not a tuplet in simple time: they are eighths.
        let old = Rhythm::Subdivision(notes(&[NoteLength::tuplet(Quarter, 2).unwrap(); 2]));
        let converted = convert_old_beats(signature(4, 4), &old, Accents::NONE, 100);
        assert_eq!(
            converted.rhythm,
            Rhythm::Subdivision(notes(&[NoteLength::plain(Eighth); 2]))
        );

        // A quarter-note duplet in 6/8 is two eighths in the time of three.
        let old = Rhythm::Subdivision(notes(&[NoteLength::tuplet(Quarter, 2).unwrap(); 2]));
        let converted = convert_old_beats(signature(6, 8), &old, Accents::NONE, 100);
        let duplet = NoteLength::tuplet(Eighth, 2).unwrap();
        assert_eq!(converted.rhythm, Rhythm::Subdivision(notes(&[duplet; 2])));
    }

    #[test]
    fn notes_that_would_be_shorter_than_a_64th_are_written_over_four() {
        let thirty_second = NoteLength::plain(NoteValue::ThirtySecond);
        let old = Rhythm::Subdivision(notes(&[thirty_second; 8]));
        let converted = convert_old_beats(signature(5, 16), &old, Accents::NONE, 100);
        assert_eq!(converted.signature, signature(5, 4));
        assert_eq!(converted.rhythm, old);
        assert!(converted.is_exact);

        // Those that can be written keep their time signature.
        let old = Rhythm::Subdivision(notes(&[NoteLength::plain(Sixteenth); 4]));
        let converted = convert_old_beats(signature(5, 16), &old, Accents::NONE, 100);
        assert_eq!(converted.signature, signature(5, 16));
        assert_eq!(
            converted.rhythm,
            Rhythm::Subdivision(notes(&[NoteLength::plain(NoteValue::SixtyFourth); 4]))
        );
    }

    #[test]
    fn a_rhythm_that_cannot_be_written_becomes_one_note_per_beat() {
        // A quintuplet filled one old beat of 6/4, which is a third of a beat now.
        let old = Rhythm::Subdivision(notes(&[NoteLength::tuplet(Sixteenth, 5).unwrap(); 5]));
        let converted = convert_old_beats(signature(6, 4), &old, Accents::NONE, 90);
        assert_eq!(
            converted.rhythm,
            Rhythm::Subdivision(notes(&[NoteLength::dotted(Half)]))
        );
        assert!(!converted.is_exact);
    }

    #[test]
    fn a_polyrhythm_on_each_beat_spans_the_three_old_beats() {
        let per_beat = Polyrhythm::new(3, 2, PolyrhythmSpan::Beat).unwrap();
        let converted = convert_old_beats(
            signature(6, 4),
            &Rhythm::Polyrhythm(per_beat),
            Accents::NONE,
            60,
        );
        assert_eq!(
            converted.rhythm,
            Rhythm::Polyrhythm(Polyrhythm::new(9, 6, PolyrhythmSpan::Beat).unwrap())
        );
        let per_bar = Polyrhythm::new(3, 2, PolyrhythmSpan::Bar).unwrap();
        let converted = convert_old_beats(
            signature(6, 4),
            &Rhythm::Polyrhythm(per_bar),
            Accents::NONE,
            60,
        );
        assert_eq!(converted.rhythm, Rhythm::Polyrhythm(per_bar));
    }
}
