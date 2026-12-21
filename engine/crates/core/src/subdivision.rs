use crate::beats::BeatUnit;
use crate::error::RhythmError;
use crate::note::{NoteLength, NoteValue};
use crate::pattern::{Note, Pattern, Stroke};

/// The tabs that built-in subdivisions are grouped under.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum SubdivisionGroup {
    /// Equal notes.
    Standard,
    /// Mixed note values.
    Composite,
    /// Equal notes that do not divide the beat in the usual way.
    Tuplet,
}

/// A rhythm that fills one beat and repeats on every beat.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct BuiltInSubdivision {
    /// Where it is listed.
    pub group: SubdivisionGroup,
    /// What it is called on the screen.
    pub name: &'static str,
    /// Its notes. None are rests or accents.
    pub pattern: Pattern,
}

/// Every built-in subdivision for this kind of beat, in the order they are listed.
pub fn built_in_subdivisions(unit: BeatUnit) -> Result<Vec<BuiltInSubdivision>, RhythmError> {
    match unit {
        BeatUnit::Quarter => simple_time(),
        BeatUnit::DottedQuarter => compound_time(),
    }
}

fn simple_time() -> Result<Vec<BuiltInSubdivision>, RhythmError> {
    use NoteValue::{Eighth, Quarter, Sixteenth, ThirtySecond};
    use SubdivisionGroup::{Composite, Standard, Tuplet};

    let quarter = NoteLength::plain(Quarter);
    let eighth = NoteLength::plain(Eighth);
    let sixteenth = NoteLength::plain(Sixteenth);
    let thirty_second = NoteLength::plain(ThirtySecond);
    let dotted_eighth = NoteLength::dotted(Eighth)?;
    let eighth_triplet = NoteLength::tuplet(Eighth, 3)?;
    let sixteenth_triplet = NoteLength::tuplet(Sixteenth, 3)?;
    let quintuplet = NoteLength::tuplet(Sixteenth, 5)?;
    let septuplet = NoteLength::tuplet(Sixteenth, 7)?;

    build(&[
        (Standard, "Quarter", &[quarter]),
        (Standard, "Eighths", &[eighth; 2]),
        (Standard, "Sixteenths", &[sixteenth; 4]),
        (Standard, "Eighth triplets", &[eighth_triplet; 3]),
        (Standard, "Sixteenth triplets", &[sixteenth_triplet; 6]),
        (Composite, "8th, two 16ths", &[eighth, sixteenth, sixteenth]),
        (Composite, "Two 16ths, 8th", &[sixteenth, sixteenth, eighth]),
        (
            Composite,
            "16th, 8th, 16th",
            &[sixteenth, eighth, sixteenth],
        ),
        (Composite, "Dotted 8th, 16th", &[dotted_eighth, sixteenth]),
        (Composite, "16th, dotted 8th", &[sixteenth, dotted_eighth]),
        (
            Composite,
            "Dotted 8th, two 32nds",
            &[dotted_eighth, thirty_second, thirty_second],
        ),
        (
            Composite,
            "Two 32nds, dotted 8th",
            &[thirty_second, thirty_second, dotted_eighth],
        ),
        (
            Composite,
            "32nd, dotted 8th, 32nd",
            &[thirty_second, dotted_eighth, thirty_second],
        ),
        (Tuplet, "Quintuplets", &[quintuplet; 5]),
        (Tuplet, "Septuplets", &[septuplet; 7]),
    ])
}

fn compound_time() -> Result<Vec<BuiltInSubdivision>, RhythmError> {
    use NoteValue::{Eighth, Quarter, Sixteenth};
    use SubdivisionGroup::{Composite, Standard, Tuplet};

    let quarter = NoteLength::plain(Quarter);
    let eighth = NoteLength::plain(Eighth);
    let sixteenth = NoteLength::plain(Sixteenth);
    let dotted_quarter = NoteLength::dotted(Quarter)?;
    let dotted_eighth = NoteLength::dotted(Eighth)?;
    // The Qt app writes these as quarters and 16ths. They last the same.
    let duplet = NoteLength::tuplet(Eighth, 2)?;
    let quadruplet = NoteLength::tuplet(Eighth, 4)?;
    let quintuplet = NoteLength::tuplet(Sixteenth, 5)?;

    build(&[
        (Standard, "Dotted quarter", &[dotted_quarter]),
        (Standard, "Eighths", &[eighth; 3]),
        (Standard, "Sixteenths", &[sixteenth; 6]),
        (Composite, "Quarter, 8th", &[quarter, eighth]),
        (Composite, "8th, quarter", &[eighth, quarter]),
        (
            Composite,
            "Dotted 8th, 16th, 8th",
            &[dotted_eighth, sixteenth, eighth],
        ),
        (
            Composite,
            "16th, quarter, 16th",
            &[sixteenth, quarter, sixteenth],
        ),
        (
            Composite,
            "Quarter, two 16ths",
            &[quarter, sixteenth, sixteenth],
        ),
        (
            Composite,
            "Two 16ths, quarter",
            &[sixteenth, sixteenth, quarter],
        ),
        (
            Composite,
            "8th, dotted 8th, 16th",
            &[eighth, dotted_eighth, sixteenth],
        ),
        (
            Composite,
            "16th, dotted 8th, 8th",
            &[sixteenth, dotted_eighth, eighth],
        ),
        (Tuplet, "Duplets", &[duplet; 2]),
        (Tuplet, "Quadruplets", &[quadruplet; 4]),
        (Tuplet, "Quintuplets", &[quintuplet; 5]),
    ])
}

type Entry<'a> = (SubdivisionGroup, &'static str, &'a [NoteLength]);

fn build(entries: &[Entry]) -> Result<Vec<BuiltInSubdivision>, RhythmError> {
    entries
        .iter()
        .map(|&(group, name, lengths)| {
            let notes = lengths.iter().map(|&length| Note {
                length,
                stroke: Stroke::Normal,
            });
            Ok(BuiltInSubdivision {
                group,
                name,
                pattern: Pattern::new(notes.collect())?,
            })
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::beats::Beats;

    #[test]
    fn every_built_in_fills_exactly_one_beat() {
        for (unit, count) in [(BeatUnit::Quarter, 15), (BeatUnit::DottedQuarter, 14)] {
            let subdivisions = built_in_subdivisions(unit).unwrap();
            assert_eq!(subdivisions.len(), count);
            for subdivision in subdivisions {
                let length = subdivision.pattern.length(unit);
                assert_eq!(length, Beats::ONE, "{}", subdivision.name);
            }
        }
    }
}
