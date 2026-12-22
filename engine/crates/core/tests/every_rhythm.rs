//! Plays every rhythm the app offers in every time signature.
//!
//! Expected positions are fractions of a beat worked out here, not by the engine.

mod common;

use common::{Fraction, assert_nearest, sample_rate, tempo};
use sh4downome_core::{
    Accents, BarPlan, Note, NoteLength, NoteValue, Pattern, Polyrhythm, PolyrhythmSpan, Practice,
    Rhythm, SamplePosition, Stroke, TimeSignature, Transport, TransportEvent,
    built_in_subdivisions,
};

const BARS: u32 = 3;
const HZ: u32 = 44_100;
const BPM: u16 = 97;

/// The ratios offered in the Qt app's polyrhythm sheet.
const POLYRHYTHM_PRESETS: [(u8, u8); 5] = [(3, 2), (4, 3), (5, 4), (5, 3), (7, 4)];

fn every_time_signature() -> impl Iterator<Item = TimeSignature> {
    [2, 4, 8, 16]
        .into_iter()
        .flat_map(|bottom| (1..=32).map(move |top| TimeSignature::new(top, bottom).unwrap()))
}

fn every_tuplet() -> impl Iterator<Item = NoteLength> {
    NoteValue::ALL
        .into_iter()
        .flat_map(|value| (2..=9).filter_map(move |number| NoteLength::tuplet(value, number).ok()))
}

/// How much of a beat a note lasts, worked out from the time signature as written: a beat is the
/// bottom number's note, or in compound time a dotted note of three of them.
fn share_of_beat(length: NoteLength, signature: TimeSignature) -> (u128, u128) {
    let per_whole_note = match length.value() {
        NoteValue::Whole => 1,
        NoteValue::Half => 2,
        NoteValue::Quarter => 4,
        NoteValue::Eighth => 8,
        NoteValue::Sixteenth => 16,
        NoteValue::ThirtySecond => 32,
        NoteValue::SixtyFourth => 64,
    };
    // How many beats a whole note lasts.
    let bottom = u128::from(signature.bottom());
    let (beats, per) = if signature.is_compound() {
        (bottom, 3)
    } else {
        (bottom, 1)
    };
    match length.tuplet_number() {
        Some(3) => (beats * 2, per * per_whole_note * 3),
        Some(number) => (1, u128::from(number)),
        None if length.is_dotted() => (beats * 3, per * per_whole_note * 2),
        None => (beats, per * per_whole_note),
    }
}

/// Plays the bar a few times and checks that every note starts at its expected beat.
fn check(signature: TimeSignature, rhythm: &Rhythm, expected: &[Fraction], name: &str) {
    let bar = BarPlan::new(signature, rhythm, Accents::NONE).unwrap();
    let mut transport = Transport::new(sample_rate(HZ), bar, tempo(BPM));
    transport.start(Practice::default());
    for beats in expected {
        let Some(TransportEvent::Note(note)) = transport.next_event(SamplePosition(u64::MAX))
        else {
            panic!("a note is missing from {name} in {signature}");
        };
        assert_nearest(
            note.sample,
            beats.times(60 * u128::from(HZ), u128::from(BPM)),
            format_args!("{name} in {signature}"),
        );
    }
}

/// Where each note starts when these play one after another.
fn one_after_another(
    lengths: impl Iterator<Item = NoteLength>,
    signature: TimeSignature,
) -> Vec<Fraction> {
    lengths
        .scan(Fraction::ZERO, |next, length| {
            let start = *next;
            let (top, bottom) = share_of_beat(length, signature);
            *next = start.plus(top, bottom);
            Some(start)
        })
        .collect()
}

#[test]
fn every_built_in_subdivision_in_every_time_signature() {
    for signature in every_time_signature() {
        for subdivision in built_in_subdivisions(signature.beat_unit()).unwrap() {
            let notes = subdivision.pattern.notes();
            let beats = usize::from(signature.beats_per_bar()) * BARS as usize;
            let lengths = notes.iter().map(|note| note.length).cycle();
            let expected = one_after_another(lengths.take(notes.len() * beats), signature);
            let rhythm = Rhythm::Subdivision(subdivision.pattern.clone());
            check(signature, &rhythm, &expected, &subdivision.name);
        }
    }
}

#[test]
fn every_tuplet_in_every_time_signature() {
    for signature in every_time_signature() {
        let unit = signature.beat_unit();
        let tuplets: Vec<_> = every_tuplet().filter(|length| length.fits(unit)).collect();
        // Six triplets, from a half note to a 64th, and four tuplets that fill a beat. With a
        // 16th-note beat, nine 32nds become 128ths, so three are left.
        let expected = if unit == sh4downome_core::BeatUnit::Sixteenth {
            9
        } else {
            10
        };
        assert_eq!(tuplets.len(), expected, "{signature}");
        for length in tuplets {
            let number = usize::from(length.tuplet_number().unwrap());
            let note = Note {
                length,
                stroke: Stroke::Normal,
            };
            let pattern = Pattern::new(vec![note; number]).unwrap();
            let lengths = std::iter::repeat_n(length, number * BARS as usize);
            let expected = one_after_another(lengths, signature);
            let name = format!("{length:?}");
            check(signature, &Rhythm::Custom(pattern), &expected, &name);
        }
    }
}

#[test]
fn every_polyrhythm_preset_in_every_time_signature() {
    for signature in every_time_signature() {
        let beats = u32::from(signature.beats_per_bar());
        for (main, secondary) in POLYRHYTHM_PRESETS {
            for (span, repeats, span_beats) in [
                (PolyrhythmSpan::Beat, beats * BARS, 1),
                (PolyrhythmSpan::Bar, BARS, beats),
            ] {
                let ratio = Polyrhythm::new(main, secondary, span).unwrap();
                let (main, secondary) = (u32::from(main), u32::from(secondary));
                // In steps of 1 / (main x secondary) of the span, both sides are whole numbers.
                let steps = main * secondary;
                let expected: Vec<_> = (0..steps * repeats)
                    .filter(|step| step % main == 0 || step % secondary == 0)
                    .map(|step| Fraction::new((step * span_beats).into(), steps.into()))
                    .collect();
                let name = format!("{main}:{secondary}");
                check(signature, &Rhythm::Polyrhythm(ratio), &expected, &name);
            }
        }
    }
}
