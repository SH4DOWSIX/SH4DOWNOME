//! Turns what is typed on the command line into something to play.

use std::error::Error;

use sh4downome_audio::SoundSet;
use sh4downome_core::{
    Accents, BeatUnit, Note, NoteLength, NoteValue, Pattern, Polyrhythm, PolyrhythmSpan, Rhythm,
    Stroke, Tempo, TimeSignature, built_in_subdivisions,
};

type Parsed<T> = Result<T, Box<dyn Error>>;

pub const RHYTHM_HELP: &str = "\
Rhythm:  quarters, eighths, triplets, sixteenths, or the name of any built-in subdivision
         a polyrhythm: 3:2 across the bar, or 3:2/beat across each beat
         a pattern of note values: \"8> 16 16 4. 4r 8t3 8t3 8t3\"
           . dotted   t3 triplet (or another number)   > accent   r rest";

/// Short names for some of the built-in subdivisions.
const SHORT_NAMES: [(&str, &str); 4] = [
    ("quarters", "Quarter Note"),
    ("eighths", "Eighth Notes"),
    ("triplets", "Eighth Triplets"),
    ("sixteenths", "Sixteenth Notes"),
];

pub fn sound_set(name: &str) -> Parsed<SoundSet> {
    let plain = |name: &str| name.replace([' ', '_', '-'], "").to_lowercase();
    SoundSet::ALL
        .into_iter()
        .find(|set| plain(set.name()) == plain(name))
        .ok_or_else(|| format!("There is no sound set called \"{name}\"").into())
}

pub fn tempo(text: &str) -> Parsed<Tempo> {
    let bpm = text
        .parse()
        .map_err(|_| format!("\"{text}\" is not a tempo"))?;
    Ok(Tempo::new(bpm)?)
}

/// Such as `6/8`.
pub fn time_signature(text: &str) -> Parsed<TimeSignature> {
    let (top, bottom) = text
        .split_once('/')
        .ok_or_else(|| format!("\"{text}\" is not a time signature"))?;
    Ok(TimeSignature::new(top.parse()?, bottom.parse()?)?)
}

/// Such as `1,3`, or `none`.
pub fn accents(text: &str) -> Parsed<Accents> {
    if text == "none" {
        return Ok(Accents::NONE);
    }
    text.split(',').try_fold(Accents::NONE, |accents, beat| {
        let beat: u8 = beat.trim().parse()?;
        let index = beat.checked_sub(1).ok_or("Beats are counted from 1")?;
        Ok(accents.with(index, true))
    })
}

/// See [`RHYTHM_HELP`].
pub fn rhythm(text: &str, unit: BeatUnit) -> Parsed<Rhythm> {
    if let Some((main, secondary)) = text.split_once(':') {
        let (secondary, span) = match secondary.strip_suffix("/beat") {
            Some(secondary) => (secondary, PolyrhythmSpan::Beat),
            None => (secondary, PolyrhythmSpan::Bar),
        };
        let ratio = Polyrhythm::new(main.parse()?, secondary.parse()?, span)?;
        return Ok(Rhythm::Polyrhythm(ratio));
    }
    let name = SHORT_NAMES
        .into_iter()
        .find(|(short, _)| short.eq_ignore_ascii_case(text))
        .map_or(text, |(_, name)| name);
    let built_in = built_in_subdivisions(unit)?
        .into_iter()
        .find(|built_in| built_in.name.eq_ignore_ascii_case(name));
    if let Some(built_in) = built_in {
        return Ok(Rhythm::Subdivision(built_in.pattern));
    }
    let notes: Option<Vec<Note>> = text.split_whitespace().map(note).collect();
    let notes = notes.ok_or_else(|| format!("There is no rhythm called \"{text}\""))?;
    Ok(Rhythm::Custom(Pattern::new(notes)?))
}

/// One note of a pattern, such as `8t3>`.
fn note(text: &str) -> Option<Note> {
    let (text, stroke) = if let Some(text) = text.strip_suffix('>') {
        (text, Stroke::Accent)
    } else if let Some(text) = text.strip_suffix('r') {
        (text, Stroke::Rest)
    } else {
        (text, Stroke::Normal)
    };
    let length = if let Some(value) = text.strip_suffix('.') {
        NoteLength::dotted(note_value(value)?).ok()?
    } else if let Some((value, number)) = text.split_once('t') {
        NoteLength::tuplet(note_value(value)?, number.parse().ok()?).ok()?
    } else {
        NoteLength::plain(note_value(text)?)
    };
    Some(Note { length, stroke })
}

fn note_value(text: &str) -> Option<NoteValue> {
    ["1", "2", "4", "8", "16", "32", "64"]
        .iter()
        .position(|&value| value == text)
        .map(|index| NoteValue::ALL[index])
}

#[cfg(test)]
mod tests {
    use super::*;

    fn pattern(text: &str) -> Pattern {
        match rhythm(text, BeatUnit::Quarter).unwrap() {
            Rhythm::Custom(pattern) => pattern,
            other => panic!("{text} became {other:?}"),
        }
    }

    #[test]
    fn every_built_in_subdivision_is_found_by_name() {
        for unit in [BeatUnit::Quarter, BeatUnit::DottedQuarter] {
            for built_in in built_in_subdivisions(unit).unwrap() {
                let found = rhythm(built_in.name, unit).unwrap();
                assert_eq!(found, Rhythm::Subdivision(built_in.pattern));
            }
        }
    }

    #[test]
    fn polyrhythms_can_span_a_bar_or_a_beat() {
        for (text, span) in [
            ("5:4", PolyrhythmSpan::Bar),
            ("5:4/beat", PolyrhythmSpan::Beat),
        ] {
            let expected = Rhythm::Polyrhythm(Polyrhythm::new(5, 4, span).unwrap());
            assert_eq!(rhythm(text, BeatUnit::Quarter).unwrap(), expected);
        }
    }

    #[test]
    fn patterns_are_read_note_by_note() {
        let expected = [
            (NoteLength::plain(NoteValue::Eighth), Stroke::Accent),
            (
                NoteLength::dotted(NoteValue::Quarter).unwrap(),
                Stroke::Normal,
            ),
            (NoteLength::plain(NoteValue::SixtyFourth), Stroke::Rest),
            (
                NoteLength::tuplet(NoteValue::Eighth, 3).unwrap(),
                Stroke::Accent,
            ),
        ];
        let notes: Vec<_> = pattern("8> 4. 64r 8t3>")
            .notes()
            .iter()
            .map(|note| (note.length, note.stroke))
            .collect();
        assert_eq!(notes, expected);
    }

    #[test]
    fn mistakes_are_refused() {
        for text in ["", "nonsense", "3", "8t", "8 x", "3:", "0:2"] {
            assert!(rhythm(text, BeatUnit::Quarter).is_err(), "{text}");
        }
        assert!(sound_set("trumpet").is_err());
        assert!(tempo("301").is_err());
        assert!(time_signature("4").is_err());
        assert!(accents("0").is_err());
    }

    #[test]
    fn accents_are_counted_from_one() {
        assert_eq!(
            accents("1,3").unwrap(),
            Accents::NONE.with(0, true).with(2, true)
        );
        assert_eq!(accents("none").unwrap(), Accents::NONE);
    }
}
