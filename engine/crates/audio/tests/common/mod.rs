//! Shared by the rendered audio tests. Each test file uses only some of it.
#![allow(dead_code)]

use std::sync::OnceLock;

use sh4downome_audio::{ClickSounds, Mixer, MixerEvent, SoundSet, Volume};
use sh4downome_core::{
    Accents, BarPlan, BeatUnit, Note, NoteLength, NoteValue, Pattern, Polyrhythm, PolyrhythmSpan,
    Rhythm, SampleRate, Stroke, Tempo, TimeSignature, built_in_subdivisions,
};

pub const RATES: [u32; 4] = [44_100, 48_000, 96_000, 192_000];

/// How long the limiter holds the sound back.
const DELAY_MS: u32 = 2;

/// How many samples later than the transport asks for a click comes out.
pub fn delay(hz: u32) -> usize {
    (hz * DELAY_MS / 1_000 - 1) as usize
}

/// The sounds at one of [`RATES`]. Loaded once, because it is slow without optimisation.
pub fn sounds(hz: u32) -> &'static ClickSounds {
    static LOADED: [OnceLock<ClickSounds>; RATES.len()] = [const { OnceLock::new() }; RATES.len()];
    let index = RATES.iter().position(|&rate| rate == hz).unwrap();
    LOADED[index].get_or_init(|| ClickSounds::load(SampleRate::new(hz).unwrap()).unwrap())
}

pub fn mixer(hz: u32, set: SoundSet, percent: u8, bar: BarPlan, bpm: u16) -> Mixer {
    let volume = Volume::from_percent(percent);
    Mixer::new(sounds(hz).clone(), set, volume, bar, tempo(bpm))
}

pub fn tempo(bpm: u16) -> Tempo {
    Tempo::new(bpm).unwrap()
}

/// A click on every beat of 4/4, with these beats accented.
pub fn quarters(accented: &[u8]) -> BarPlan {
    let mut built_in = built_in_subdivisions(BeatUnit::Quarter).unwrap();
    let accents = accented
        .iter()
        .fold(Accents::NONE, |accents, &beat| accents.with(beat, true));
    four_four(Rhythm::Subdivision(built_in.remove(0).pattern), accents)
}

/// Repeated 64th notes. Every fourth one is accented.
pub fn sixty_fourths() -> BarPlan {
    let strokes = [
        Stroke::Accent,
        Stroke::Normal,
        Stroke::Normal,
        Stroke::Normal,
    ];
    custom(NoteValue::SixtyFourth, &strokes)
}

pub fn custom(value: NoteValue, strokes: &[Stroke]) -> BarPlan {
    let length = NoteLength::plain(value);
    let notes = strokes.iter().map(|&stroke| Note { length, stroke });
    let pattern = Pattern::new(notes.collect()).unwrap();
    four_four(Rhythm::Custom(pattern), Accents::NONE)
}

/// The rhythm with the most clicks the app can play.
pub fn densest() -> BarPlan {
    let ratio = Polyrhythm::new(16, 15, PolyrhythmSpan::Beat).unwrap();
    four_four(Rhythm::Polyrhythm(ratio), Accents::NONE)
}

fn four_four(rhythm: Rhythm, accents: Accents) -> BarPlan {
    BarPlan::new(TimeSignature::new(4, 4).unwrap(), &rhythm, accents).unwrap()
}

/// Renders this many samples, asking for blocks of each size in turn.
pub fn render_in_blocks(
    mixer: &mut Mixer,
    length: usize,
    sizes: impl IntoIterator<Item = usize>,
) -> (Vec<f32>, Vec<MixerEvent>) {
    let mut sound = vec![0.0; length];
    let mut events = Vec::new();
    let mut rest = sound.as_mut_slice();
    for size in sizes {
        let (block, later) = rest.split_at_mut(size.min(rest.len()));
        mixer.render(block, |event| events.push(event));
        rest = later;
        if rest.is_empty() {
            return (sound, events);
        }
    }
    panic!("{} samples were never asked for", rest.len());
}

pub fn render(mixer: &mut Mixer, length: usize) -> Vec<f32> {
    render_in_blocks(mixer, length, std::iter::repeat(480)).0
}

pub fn peak(sound: &[f32]) -> f32 {
    sound.iter().fold(0.0, |peak, s| peak.max(s.abs()))
}

/// The biggest jump between two samples that follow each other.
pub fn biggest_step(sound: &[f32]) -> f32 {
    sound
        .windows(2)
        .fold(0.0, |step, pair| step.max((pair[1] - pair[0]).abs()))
}

/// Finds clicks by listening only: each one is where the sound first reaches a tenth of its peak,
/// after at least 20 ms of silence.
pub fn find_attacks(sound: &[f32], hz: u32) -> Vec<usize> {
    let gap = (hz / 50) as usize;
    let mut attacks = Vec::new();
    let mut at = 0;
    while let Some(start) = sound[at..].iter().position(|&s| s != 0.0) {
        let start = at + start;
        let length = sound[start..]
            .windows(gap)
            .position(|quiet| quiet.iter().all(|&s| s == 0.0))
            .unwrap_or(sound.len() - start);
        let click = &sound[start..start + length];
        let level = peak(click) * 0.1;
        attacks.push(start + click.iter().position(|s| s.abs() >= level).unwrap());
        at = start + length;
    }
    attacks
}

/// The sample nearest to a note, for notes that split each beat into equal parts.
pub fn exact_sample(note: usize, notes_per_beat: usize, bpm: u16, hz: u32) -> usize {
    let (top, bottom) = (note * 60 * hz as usize, notes_per_beat * usize::from(bpm));
    (2 * top + bottom) / (2 * bottom)
}
