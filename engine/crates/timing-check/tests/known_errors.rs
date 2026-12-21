//! Proves the measuring on recordings with deliberate errors, and on what the engine renders.

use std::sync::OnceLock;

use sh4downome_audio::{ClickSounds, Mixer, SoundSet, Volume};
use sh4downome_core::{Accents, BarPlan, Practice, SampleRate, Tempo};
use timing_check::finder::Finder;
use timing_check::known_errors::{KNOWN_ERRORS, load_sounds};
use timing_check::measure::Measurement;
use timing_check::parse;

const BLOCK: usize = 480;

fn sounds() -> &'static ClickSounds {
    static LOADED: OnceLock<ClickSounds> = OnceLock::new();
    LOADED.get_or_init(|| load_sounds().unwrap())
}

#[test]
fn every_known_error_is_measured_with_every_sound_set() {
    for set in SoundSet::ALL {
        for error in &KNOWN_ERRORS {
            let (found, is_measured) = error.check(sounds(), set).unwrap();
            assert!(is_measured, "{} with {set:?}: {found:#?}", error.name);
        }
    }
}

fn bar(rhythm: &str, meter: &str) -> BarPlan {
    let signature = parse::time_signature(meter).unwrap();
    let rhythm = parse::rhythm(rhythm, signature.beat_unit()).unwrap();
    BarPlan::new(signature, &rhythm, Accents::NONE.with(0, true)).unwrap()
}

/// Has the engine play for 6 seconds into memory, and measures that.
fn measure_engine(sounds: &ClickSounds, set: SoundSet, bar: &BarPlan, bpm: u16) -> Measurement {
    let hz = sounds.sample_rate().hz();
    let tempo = Tempo::new(bpm).unwrap();
    // Quiet enough to leave the limiter out of it, because that changes the shape of clicks.
    let volume = Volume::from_percent(20);
    let mut mixer = Mixer::new(sounds.clone(), set, volume, bar.clone(), tempo);
    let mut finder = Finder::new(sounds, set);
    let mut block = [0.0; BLOCK];
    for number in 0..hz as usize * 6 / BLOCK {
        if number == 1 {
            mixer.start(Practice::default());
        }
        mixer.render(&mut block, |_| {});
        finder.listen(&block);
    }
    Measurement::new(&finder.finish(), &[], bar, tempo, hz)
}

#[test]
fn overlapping_clicks_are_told_apart() {
    for set in SoundSet::ALL {
        for (rhythm, meter, bpm) in [
            ("sixteenths", "4/4", 300),
            ("Septuplets", "4/4", 200),
            ("5:4/beat", "4/4", 120),
            ("7:5", "3/4", 160),
            ("Quintuplets", "6/8", 180),
            ("64> 64 64 64", "4/4", 300),
            ("8> 16r 16 4. 8t3 8t3> 8t3", "7/8", 173),
        ] {
            let found = measure_engine(sounds(), set, &bar(rhythm, meter), bpm);
            assert!(
                found.problems().is_empty() && found.expected > 10,
                "{rhythm} with {set:?}: {found:#?}"
            );
            assert!(
                found.loudest_leftover.unwrap() < 0.01,
                "{rhythm} with {set:?}"
            );
        }
    }
}

#[test]
fn every_usual_sample_rate_can_be_measured() {
    for hz in [44_100, 96_000, 192_000] {
        let sounds = ClickSounds::load(SampleRate::new(hz).unwrap()).unwrap();
        let found = measure_engine(&sounds, SoundSet::Hihat, &bar("triplets", "4/4"), 97);
        assert!(found.problems().is_empty(), "{hz} Hz: {found:#?}");
    }
}

/// Otherwise what is left of one click can be taken for the next one, louder every time.
#[test]
fn something_much_quieter_or_louder_is_not_a_click() {
    let set = SoundSet::Drum;
    let click = |gain: f32| -> Vec<f32> {
        let mut sound: Vec<f32> = sounds().normal(set).iter().map(|s| s * gain).collect();
        sound.resize(24_000, 0.0);
        sound
    };
    for (gain, clicks) in [(0.1, 2), (0.2, 3), (0.3, 3), (0.9, 2)] {
        let mut finder = Finder::new(sounds(), set);
        for gain in [0.2, gain, 0.2, 0.0] {
            finder.listen(&click(gain));
        }
        let findings = finder.finish();
        assert_eq!(findings.clicks.len(), clicks, "volume {gain}");
        assert_eq!(findings.strange_sounds.is_empty(), clicks == 3);
    }
}

#[test]
fn another_app_is_only_measured_if_its_clicks_are_recognised() {
    let measured = |leftover| Measurement {
        strange_sounds: Some(3),
        loudest_leftover: Some(leftover),
        ..Measurement::default()
    };
    let found = measured(0.4).with_unknown_shape().unwrap();
    assert_eq!((found.strange_sounds, found.loudest_leftover), (None, None));
    assert_eq!(measured(0.9).with_unknown_shape(), None);
}

#[test]
fn silence_does_not_pass() {
    let hz = sounds().sample_rate().hz();
    let mut finder = Finder::new(sounds(), SoundSet::Default);
    finder.listen(&vec![0.0; hz as usize]);
    let tempo = Tempo::new(120).unwrap();
    let found = Measurement::new(&finder.finish(), &[], &bar("quarters", "4/4"), tempo, hz);
    assert!(!found.problems().is_empty());
}

#[test]
fn an_interrupted_recording_does_not_pass() {
    let set = SoundSet::Default;
    let bar = bar("quarters", "4/4");
    let (tempo, sound) = (Tempo::new(120).unwrap(), sounds().normal(set));
    let mut finder = Finder::new(sounds(), set);
    finder.listen(sound);
    finder.listen(&[0.0; 48_000]);
    let findings = finder.finish();
    let interruptions =
        |at: &[u64]| Measurement::new(&findings, at, &bar, tempo, 48_000).interruptions;
    assert_eq!(interruptions(&[20_000]), 1);
    // After the last click that is measured, it does no harm.
    assert_eq!(interruptions(&[findings.length]), 0);
}
