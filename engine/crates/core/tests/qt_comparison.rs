//! Compares every bar with a saved list of what the Qt app plays.
//!
//! `qt_reference/bars.tsv` comes from the Qt app's own code. See the README beside it. The only
//! differences allowed here are the ones agreed in docs/CURRENT_BEHAVIOUR.md.
//!
//! The Qt app counted a quarter-note beat in every simple time signature, so each bar is first
//! written for the beat of its time signature, as the app does when it reads a Qt file.

use sh4downome_core::{
    Accents, BarPlan, ConvertedBar, Note, NoteLength, NoteValue, Pattern, Polyrhythm,
    PolyrhythmSpan, Rhythm, SamplePosition, SampleRate, Stroke, Tempo, TimeSignature, Timeline,
    built_in_subdivisions, convert_old_beats,
};

const QT_BARS: &str = include_str!("qt_reference/bars.tsv");

/// The Qt app plays this as a third of a beat. The new app plays its written length.
const CORRECTED_NOTE: &str = "TripletThirtySecond";

/// Both apps round, and may round a position halfway between two samples differently.
const ROUNDING_SAMPLES: u64 = 1;

/// One line of the list.
struct QtBar<'a> {
    line: &'a str,
    kind: &'a str,
    name: &'a str,
    detail: &'a str,
    signature: TimeSignature,
    accents: Accents,
    tempo: Tempo,
    sample_rate: SampleRate,
    length: u64,
    clicks: Vec<(u64, Stroke)>,
}

fn qt_bars() -> impl Iterator<Item = QtBar<'static>> {
    QT_BARS
        .lines()
        .filter(|line| !line.starts_with('#'))
        .map(|line| {
            let columns: Vec<&str> = line.split('\t').collect();
            let [
                kind,
                name,
                detail,
                signature,
                accents,
                bpm,
                sample_rate,
                length,
                clicks,
            ] = columns[..]
            else {
                panic!("wrong number of columns: {line}");
            };
            let (top, bottom) = signature.split_once('/').unwrap();
            QtBar {
                line,
                kind,
                name,
                detail,
                signature: TimeSignature::new(top.parse().unwrap(), bottom.parse().unwrap())
                    .unwrap(),
                accents: accents.chars().map(|on| on == '1').collect(),
                tempo: Tempo::new(bpm.parse().unwrap()).unwrap(),
                sample_rate: SampleRate::new(sample_rate.parse().unwrap()).unwrap(),
                length: length.parse().unwrap(),
                clicks: clicks
                    .split(' ')
                    .map(|click| {
                        let (stroke, position) = split_stroke(click);
                        (position.parse().unwrap(), stroke)
                    })
                    .collect(),
            }
        })
}

/// Splits off the mark in front of an accent (`^`) or a rest (`-`).
fn split_stroke(text: &str) -> (Stroke, &str) {
    if let Some(rest) = text.strip_prefix('-') {
        (Stroke::Rest, rest)
    } else if let Some(accent) = text.strip_prefix('^') {
        (Stroke::Accent, accent)
    } else {
        (Stroke::Normal, text)
    }
}

/// Reads the names the Qt app saves notes under.
fn note_length(name: &str) -> NoteLength {
    let value = |name: &str| match name {
        "Whole" => NoteValue::Whole,
        "Half" => NoteValue::Half,
        "Quarter" => NoteValue::Quarter,
        "Eighth" => NoteValue::Eighth,
        "Sixteenth" => NoteValue::Sixteenth,
        "ThirtySecond" => NoteValue::ThirtySecond,
        "SixtyFourth" => NoteValue::SixtyFourth,
        _ => panic!("unknown note {name}"),
    };
    let tuplets = [
        ("Duplet", 2, NoteValue::Quarter),
        ("Triplet", 3, NoteValue::Eighth),
        ("Quadruplet", 4, NoteValue::Sixteenth),
        ("Quartuplet", 4, NoteValue::Sixteenth),
        ("Quintuplet", 5, NoteValue::Sixteenth),
        ("Sextuplet", 6, NoteValue::Sixteenth),
        ("Septuplet", 7, NoteValue::Sixteenth),
        ("Octuplet", 8, NoteValue::Sixteenth),
        ("Nonuplet", 9, NoteValue::Sixteenth),
    ];
    if let Some(base) = name.strip_prefix("Dotted") {
        return NoteLength::dotted(value(base));
    }
    for (prefix, number, unnamed) in tuplets {
        // Names such as "QuintupletNote" leave the written note out.
        match name.strip_prefix(prefix) {
            Some("Note") => return NoteLength::tuplet(unnamed, number).unwrap(),
            Some(base) => return NoteLength::tuplet(value(base), number).unwrap(),
            None => {}
        }
    }
    NoteLength::plain(value(name))
}

fn pattern(detail: &str) -> Pattern {
    let notes = detail.split(' ').map(|note| {
        let (stroke, name) = split_stroke(note);
        Note {
            length: note_length(name),
            stroke,
        }
    });
    Pattern::new(notes.collect()).unwrap()
}

fn rhythm(bar: &QtBar) -> Rhythm {
    match bar.kind {
        "subdivision" => Rhythm::Subdivision(pattern(bar.detail)),
        "custom" => Rhythm::Custom(pattern(bar.detail)),
        "polyrhythm" => {
            let (main, secondary) = bar.detail.split_once(':').unwrap();
            let span = match bar.name {
                "beat" => PolyrhythmSpan::Beat,
                "bar" => PolyrhythmSpan::Bar,
                other => panic!("unknown span {other}"),
            };
            Rhythm::Polyrhythm(
                Polyrhythm::new(main.parse().unwrap(), secondary.parse().unwrap(), span).unwrap(),
            )
        }
        other => panic!("unknown kind {other}"),
    }
}

/// The bar length the Qt app should give: it cuts each of its beats down to whole samples, except
/// in custom patterns. The new app keeps the exact length.
fn length_with_qt_rounding(bar: &QtBar, exact: SamplePosition) -> u64 {
    if bar.kind == "custom" {
        return exact.0;
    }
    let samples_per_beat = bar.sample_rate.hz() * 60 / u32::from(bar.tempo.bpm());
    let qt_beats = if bar.signature.bottom() == 8 && bar.signature.is_compound() {
        bar.signature.top() / 3
    } else {
        bar.signature.top()
    };
    u64::from(samples_per_beat) * u64::from(qt_beats)
}

/// The bar written for the beat of its time signature.
fn converted(bar: &QtBar) -> ConvertedBar {
    convert_old_beats(bar.signature, &rhythm(bar), bar.accents, bar.tempo.bpm())
}

/// Those that need a note shorter than a 64th with their beat are written over 4 instead: the
/// three with 32nds in 5/16, which would be 128ths, each with and without its first note
/// silenced, at two tempos, and those with a 64th in 3/8.
const OVER_FOUR: usize = 16;

#[test]
fn every_bar_matches_the_qt_app() {
    let mut compared = 0;
    let mut over_four = 0;
    for bar in qt_bars().filter(|bar| !bar.detail.contains(CORRECTED_NOTE)) {
        let new = converted(&bar);
        assert!(new.is_exact, "{}", bar.line);
        assert_eq!(new.bpm, bar.tempo.bpm());
        if new.signature != bar.signature {
            assert_eq!(new.signature.bottom(), 4, "{}", bar.line);
            over_four += 1;
        }
        let plan = BarPlan::new(new.signature, &new.rhythm, new.accents).unwrap();
        let timeline = Timeline::new(bar.sample_rate, bar.tempo);

        assert_eq!(plan.notes().count(), bar.clicks.len(), "{}", bar.line);
        for (note, &(qt_position, qt_stroke)) in plan.notes().zip(&bar.clicks) {
            let position = timeline.sample_at(note.position).0;
            assert!(
                position.abs_diff(qt_position) <= ROUNDING_SAMPLES,
                "{position} is not {qt_position} in {}",
                bar.line
            );
            assert_eq!(note.stroke, qt_stroke, "{}", bar.line);
        }

        let length = length_with_qt_rounding(&bar, timeline.sample_at(plan.length()));
        assert!(
            length.abs_diff(bar.length) <= ROUNDING_SAMPLES,
            "length {length} in {}",
            bar.line
        );
        compared += 1;
    }
    assert_eq!(over_four, OVER_FOUR);
    assert_eq!(compared, 1272);
}

#[test]
fn the_built_in_subdivisions_are_the_same_list() {
    for signature in ["4/4", "6/8"] {
        let bars: Vec<_> = qt_bars()
            .filter(|bar| bar.kind == "subdivision" && bar.line.contains(signature))
            // Each one is also listed with its first note silenced.
            .filter(|bar| !bar.detail.starts_with('-') && bar.tempo.bpm() == 120)
            .collect();
        let built_in = built_in_subdivisions(bars[0].signature.beat_unit()).unwrap();
        assert_eq!(built_in.len(), bars.len());
        for (new, old) in built_in.iter().zip(bars) {
            // The names are new, and two are written with other notes. They play the same.
            let unit = old.signature.beat_unit();
            let old_pattern = pattern(old.detail);
            assert!(
                (new.pattern
                    .placed_notes(unit)
                    .map(|(at, note)| (at, note.stroke)))
                .eq(old_pattern
                    .placed_notes(unit)
                    .map(|(at, note)| (at, note.stroke))),
                "{} is not {}",
                new.name,
                old.name
            );
        }
    }
}

/// An eighth, the triplet note, then another eighth. The last one shows how long the triplet was.
#[test]
fn a_32nd_triplet_differs_only_as_agreed() {
    let bars: Vec<_> = qt_bars()
        .filter(|bar| bar.detail.contains(CORRECTED_NOTE))
        .collect();
    // Three time signatures at two tempos.
    assert_eq!(bars.len(), 6);
    for bar in bars {
        let samples_per_beat = f64::from(bar.sample_rate.hz()) * 60.0 / f64::from(bar.tempo.bpm());
        // A dotted-quarter beat is one and a half quarters, so the same note is a smaller share.
        let new_share = if bar.signature.is_compound() {
            1.0 / 18.0
        } else {
            1.0 / 12.0
        };
        let converted = converted(&bar);
        assert!(converted.is_exact, "{}", bar.line);
        let plan = BarPlan::new(converted.signature, &converted.rhythm, converted.accents).unwrap();
        let timeline = Timeline::new(bar.sample_rate, bar.tempo);
        let new: Vec<u64> = plan
            .notes()
            .map(|note| timeline.sample_at(note.position).0)
            .collect();
        let old: Vec<u64> = bar.clicks.iter().map(|click| click.0).collect();

        assert_eq!(new[..2], old[..2]);
        let shorter_by = (old[2] - new[2]) as f64;
        let agreed = (1.0 / 3.0 - new_share) * samples_per_beat;
        assert!((shorter_by - agreed).abs() <= 1.0, "{}", bar.line);
    }
}
