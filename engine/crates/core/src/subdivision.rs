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
    /// What it is called on the screen, from its notes: "Eighths" with a quarter-note beat,
    /// "Quarters" with a half-note beat.
    pub name: String,
    /// Its notes. None are rests or accents.
    pub pattern: Pattern,
}

/// Every built-in subdivision for this beat note, in the order they are listed. The first is the
/// beat note itself.
///
/// Each beat note has the subdivisions of 4/4, or of 6/8 when dotted, written with every note
/// moved as far as the beat is: a half-note beat splits into quarters where a quarter-note beat
/// splits into eighths. Those that would need a note shorter than a 64th are left out.
pub fn built_in_subdivisions(unit: BeatUnit) -> Result<Vec<BuiltInSubdivision>, RhythmError> {
    let reference = if unit.is_dotted() {
        compound_time()?
    } else {
        simple_time()?
    };
    let steps = unit.steps_from_quarter();
    let moved = reference.iter().filter_map(|(group, lengths)| {
        let notes: Option<Vec<NoteLength>> = lengths
            .iter()
            .map(|&length| {
                let moved = length.with_value(length.value().shifted(steps)?);
                moved.fits(unit).then_some(moved)
            })
            .collect();
        notes.map(|notes| (*group, notes))
    });
    moved
        .map(|(group, lengths)| {
            let notes = lengths.iter().map(|&length| Note {
                length,
                stroke: Stroke::Normal,
            });
            Ok(BuiltInSubdivision {
                group,
                name: name_of(&lengths),
                pattern: Pattern::new(notes.collect())?,
            })
        })
        .collect()
}

type Entry = (SubdivisionGroup, Vec<NoteLength>);

/// The subdivisions of a quarter-note beat.
fn simple_time() -> Result<Vec<Entry>, RhythmError> {
    use NoteValue::{Eighth, Quarter, Sixteenth, ThirtySecond};
    use SubdivisionGroup::{Composite, Standard, Tuplet};

    let quarter = NoteLength::plain(Quarter);
    let eighth = NoteLength::plain(Eighth);
    let sixteenth = NoteLength::plain(Sixteenth);
    let thirty_second = NoteLength::plain(ThirtySecond);
    let dotted_eighth = NoteLength::dotted(Eighth);
    let eighth_triplet = NoteLength::tuplet(Eighth, 3)?;
    let sixteenth_triplet = NoteLength::tuplet(Sixteenth, 3)?;
    let quintuplet = NoteLength::tuplet(Sixteenth, 5)?;
    let septuplet = NoteLength::tuplet(Sixteenth, 7)?;

    Ok(vec![
        (Standard, vec![quarter]),
        (Standard, vec![eighth; 2]),
        (Standard, vec![sixteenth; 4]),
        (Standard, vec![eighth_triplet; 3]),
        (Standard, vec![sixteenth_triplet; 6]),
        (Composite, vec![eighth, sixteenth, sixteenth]),
        (Composite, vec![sixteenth, sixteenth, eighth]),
        (Composite, vec![sixteenth, eighth, sixteenth]),
        (Composite, vec![dotted_eighth, sixteenth]),
        (Composite, vec![sixteenth, dotted_eighth]),
        (Composite, vec![dotted_eighth, thirty_second, thirty_second]),
        (Composite, vec![thirty_second, thirty_second, dotted_eighth]),
        (Composite, vec![thirty_second, dotted_eighth, thirty_second]),
        (Tuplet, vec![quintuplet; 5]),
        (Tuplet, vec![septuplet; 7]),
    ])
}

/// The subdivisions of a dotted-quarter beat.
fn compound_time() -> Result<Vec<Entry>, RhythmError> {
    use NoteValue::{Eighth, Quarter, Sixteenth};
    use SubdivisionGroup::{Composite, Standard, Tuplet};

    let quarter = NoteLength::plain(Quarter);
    let eighth = NoteLength::plain(Eighth);
    let sixteenth = NoteLength::plain(Sixteenth);
    let dotted_quarter = NoteLength::dotted(Quarter);
    let dotted_eighth = NoteLength::dotted(Eighth);
    // The Qt app writes these as quarters and 16ths. They last the same.
    let duplet = NoteLength::tuplet(Eighth, 2)?;
    let quadruplet = NoteLength::tuplet(Eighth, 4)?;
    let quintuplet = NoteLength::tuplet(Sixteenth, 5)?;

    Ok(vec![
        (Standard, vec![dotted_quarter]),
        (Standard, vec![eighth; 3]),
        (Standard, vec![sixteenth; 6]),
        (Composite, vec![quarter, eighth]),
        (Composite, vec![eighth, quarter]),
        (Composite, vec![dotted_eighth, sixteenth, eighth]),
        (Composite, vec![sixteenth, quarter, sixteenth]),
        (Composite, vec![quarter, sixteenth, sixteenth]),
        (Composite, vec![sixteenth, sixteenth, quarter]),
        (Composite, vec![eighth, dotted_eighth, sixteenth]),
        (Composite, vec![sixteenth, dotted_eighth, eighth]),
        (Tuplet, vec![duplet; 2]),
        (Tuplet, vec![quadruplet; 4]),
        (Tuplet, vec![quintuplet; 5]),
    ])
}

/// "Eighths", "Eighth triplets", "Quintuplets", or for mixed notes "Dotted 8th, two 32nds".
fn name_of(lengths: &[NoteLength]) -> String {
    let first = lengths[0];
    let name = if lengths.iter().all(|&length| length == first) {
        match (first.tuplet_number(), lengths.len()) {
            (Some(3), _) => format!("{} triplets", long_name(first.value())),
            (Some(number), _) => tuplet_name(number).to_owned(),
            (None, 1) if first.is_dotted() => format!("dotted {}", long_name(first.value())),
            (None, 1) => long_name(first.value()).to_owned(),
            (None, _) => plural_name(first.value()).to_owned(),
        }
    } else {
        let mut parts = Vec::new();
        let mut rest = lengths;
        while let Some(&length) = rest.first() {
            let same = rest.iter().take_while(|&&other| other == length).count();
            let dot = if length.is_dotted() { "dotted " } else { "" };
            let short = short_name(length.value());
            parts.push(match same {
                1 => format!("{dot}{short}"),
                2 => format!("two {dot}{short}s"),
                _ => format!("{same} {dot}{short}s"),
            });
            rest = &rest[same..];
        }
        parts.join(", ")
    };
    let mut letters = name.chars();
    letters.next().map_or_else(String::new, |first| {
        first.to_uppercase().chain(letters).collect()
    })
}

const fn long_name(value: NoteValue) -> &'static str {
    match value {
        NoteValue::Whole => "whole",
        NoteValue::Half => "half",
        NoteValue::Quarter => "quarter",
        NoteValue::Eighth => "eighth",
        NoteValue::Sixteenth => "sixteenth",
        NoteValue::ThirtySecond => "thirty-second",
        NoteValue::SixtyFourth => "sixty-fourth",
    }
}

const fn plural_name(value: NoteValue) -> &'static str {
    match value {
        NoteValue::Whole => "wholes",
        NoteValue::Half => "halves",
        NoteValue::Quarter => "quarters",
        NoteValue::Eighth => "eighths",
        NoteValue::Sixteenth => "sixteenths",
        NoteValue::ThirtySecond => "thirty-seconds",
        NoteValue::SixtyFourth => "sixty-fourths",
    }
}

const fn short_name(value: NoteValue) -> &'static str {
    match value {
        NoteValue::Whole => "whole",
        NoteValue::Half => "half",
        NoteValue::Quarter => "quarter",
        NoteValue::Eighth => "8th",
        NoteValue::Sixteenth => "16th",
        NoteValue::ThirtySecond => "32nd",
        NoteValue::SixtyFourth => "64th",
    }
}

const fn tuplet_name(number: u8) -> &'static str {
    match number {
        2 => "duplets",
        4 => "quadruplets",
        5 => "quintuplets",
        6 => "sextuplets",
        7 => "septuplets",
        _ => "nonuplets",
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::beats::Beats;

    #[test]
    fn every_built_in_fills_exactly_one_beat() {
        for unit in BeatUnit::ALL {
            let subdivisions = built_in_subdivisions(unit).unwrap();
            let first = &subdivisions[0].pattern;
            assert_eq!(first.notes().len(), 1, "{unit}");
            for subdivision in subdivisions {
                let length = subdivision.pattern.length(unit);
                assert_eq!(
                    length,
                    Beats::ONE,
                    "{} with a {unit} beat",
                    subdivision.name
                );
            }
        }
    }

    fn names(unit: BeatUnit) -> Vec<String> {
        let all = built_in_subdivisions(unit).unwrap();
        all.into_iter()
            .map(|subdivision| subdivision.name)
            .collect()
    }

    #[test]
    fn four_four_and_six_eight_keep_their_names() {
        assert_eq!(
            names(BeatUnit::Quarter),
            [
                "Quarter",
                "Eighths",
                "Sixteenths",
                "Eighth triplets",
                "Sixteenth triplets",
                "8th, two 16ths",
                "Two 16ths, 8th",
                "16th, 8th, 16th",
                "Dotted 8th, 16th",
                "16th, dotted 8th",
                "Dotted 8th, two 32nds",
                "Two 32nds, dotted 8th",
                "32nd, dotted 8th, 32nd",
                "Quintuplets",
                "Septuplets",
            ]
        );
        assert_eq!(
            names(BeatUnit::DottedQuarter),
            [
                "Dotted quarter",
                "Eighths",
                "Sixteenths",
                "Quarter, 8th",
                "8th, quarter",
                "Dotted 8th, 16th, 8th",
                "16th, quarter, 16th",
                "Quarter, two 16ths",
                "Two 16ths, quarter",
                "8th, dotted 8th, 16th",
                "16th, dotted 8th, 8th",
                "Duplets",
                "Quadruplets",
                "Quintuplets",
            ]
        );
    }

    #[test]
    fn other_beats_are_written_in_their_own_notes() {
        let two_two = names(BeatUnit::Half);
        assert_eq!(
            two_two[..4],
            ["Half", "Quarters", "Eighths", "Quarter triplets"]
        );
        assert!(two_two.contains(&"Dotted quarter, 8th".to_owned()));
        assert_eq!(two_two.len(), 15);

        let three_eight = names(BeatUnit::Eighth);
        assert_eq!(three_eight[..3], ["Eighth", "Sixteenths", "Thirty-seconds"]);
        assert_eq!(three_eight.len(), 15);

        // A 16th-note beat would need 128th notes for three of them.
        let five_sixteen = names(BeatUnit::Sixteenth);
        assert_eq!(
            five_sixteen[..3],
            ["Sixteenth", "Thirty-seconds", "Sixty-fourths"]
        );
        assert_eq!(five_sixteen.len(), 12);

        let six_four = names(BeatUnit::DottedHalf);
        assert_eq!(six_four[..3], ["Dotted half", "Quarters", "Eighths"]);
        assert!(six_four.contains(&"Half, quarter".to_owned()));
        assert_eq!(six_four.len(), 14);

        let twelve_sixteen = names(BeatUnit::DottedEighth);
        assert_eq!(
            twelve_sixteen[..3],
            ["Dotted eighth", "Sixteenths", "Thirty-seconds"]
        );
        assert_eq!(twelve_sixteen.len(), 14);

        let six_two = names(BeatUnit::DottedWhole);
        assert_eq!(six_two[..3], ["Dotted whole", "Halves", "Quarters"]);
    }
}
