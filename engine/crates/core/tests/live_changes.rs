//! Checks changes made while playing: each one starts at the right note, and nothing else moves.

mod common;

use std::num::NonZeroU16;

use common::random::Random;
use common::{
    Fraction, UNITS_PER_BEAT, assert_nearest, count_units, custom_bar, eighths, plain_bar,
    sample_rate, tempo,
};
use sh4downome_core::{
    Accents, BarPlan, Beats, Place, PlayedNote, Practice, SamplePosition, SpeedTrainer, Stroke,
    Transport, TransportEvent,
};

const RATE: u32 = 44_100;
const LAST_SAMPLE: SamplePosition = SamplePosition(u64::MAX);

fn playing(bar: BarPlan, bpm: u16, practice: Practice) -> Transport {
    let mut transport = Transport::new(sample_rate(RATE), bar, tempo(bpm));
    transport.start(practice);
    transport
}

fn next(transport: &mut Transport) -> PlayedNote {
    match transport.next_event(LAST_SAMPLE) {
        Some(TransportEvent::Note(note)) => note,
        other => panic!("expected a note, not {other:?}"),
    }
}

fn take(transport: &mut Transport, count: usize) -> Vec<PlayedNote> {
    (0..count).map(|_| next(transport)).collect()
}

fn strokes(notes: &[PlayedNote]) -> Vec<Stroke> {
    notes.iter().map(|note| note.stroke).collect()
}

/// The time between each note and the one after it, in samples.
fn gaps(notes: &[PlayedNote]) -> Vec<u64> {
    notes
        .windows(2)
        .map(|pair| pair[1].sample.0 - pair[0].sample.0)
        .collect()
}

fn accents(beats: &[u8]) -> Accents {
    beats
        .iter()
        .fold(Accents::NONE, |accents, &beat| accents.with(beat, true))
}

fn trainer(bars: u16, step: u16, highest: u16) -> SpeedTrainer {
    SpeedTrainer {
        bars_per_step: NonZeroU16::new(bars).unwrap(),
        step_bpm: NonZeroU16::new(step).unwrap(),
        highest: tempo(highest),
    }
}

/// Covers the count-in, the notes inside bars and the first note of each bar.
#[test]
fn a_tempo_change_on_every_click_gives_exactly_the_new_gap() {
    const NOTES: usize = 40;
    const COUNT_IN_BEATS: usize = 4;
    let practice = Practice {
        count_in: true,
        ..Practice::default()
    };
    for old in [1, 7, 97, 130, 299, 300] {
        for new in [1, 7, 97, 130, 299, 300] {
            for changed_at in 0..NOTES {
                let mut transport = playing(custom_bar(4, 4, eighths(5)), old, practice);
                let mut expected = Fraction::ZERO;
                for index in 0..NOTES + 3 {
                    if index == changed_at {
                        transport.change_tempo(tempo(new));
                    }
                    let bpm = if index < changed_at { old } else { new };
                    let note = next(&mut transport);
                    assert_nearest(note.sample, expected, format_args!("note {index}"));
                    assert_eq!(note.tempo, tempo(bpm));

                    let per_beat = if index < COUNT_IN_BEATS { 1 } else { 2 };
                    expected = expected.plus(60 * u128::from(RATE), per_beat * u128::from(bpm));
                }
            }
        }
    }
}

#[test]
fn a_tempo_change_does_not_move_the_click_already_on_its_way() {
    let mut transport = playing(plain_bar(4, 4), 60, Practice::default());
    let first = next(&mut transport);
    // Half way to the next click.
    assert_eq!(transport.next_event(SamplePosition(22_050)), None);
    transport.change_tempo(tempo(200));
    transport.change_tempo(tempo(120));
    let after = take(&mut transport, 3);
    assert_eq!(gaps(&[first, after[0]]), [44_100]);
    assert_eq!(gaps(&after), [22_050, 22_050]);
}

#[test]
fn accents_change_on_the_next_click() {
    use Stroke::{Accent, Normal};
    let mut transport = playing(plain_bar(4, 4), 60, Practice::default());
    transport.change_accents(accents(&[0]));
    assert_eq!(strokes(&take(&mut transport, 2)), [Accent, Normal]);
    transport.change_accents(accents(&[2]));
    let notes = take(&mut transport, 6);
    assert_eq!(
        strokes(&notes),
        [Accent, Normal, Normal, Normal, Accent, Normal]
    );
    assert_eq!(gaps(&notes), [44_100; 5]);
}

#[test]
fn a_new_bar_waits_for_the_next_bar() {
    // Asked for after 1, 2, 3 or 4 notes, it always starts on the fifth.
    for asked_after in 1..=4 {
        let mut transport = playing(plain_bar(4, 4), 60, Practice::default());
        let mut notes = take(&mut transport, asked_after);
        assert_eq!(transport.change_bar(custom_bar(3, 4, eighths(6))), None);
        notes.extend(take(&mut transport, 12 - asked_after));
        assert_eq!(notes[4].place, bar_place(1, 0, 0));
        assert_eq!(notes[10].place, bar_place(2, 1, 0));
        assert_eq!(gaps(&notes)[..4], [44_100; 4]);
        assert_eq!(gaps(&notes)[4..], [22_050; 7]);
    }
}

const fn bar_place(bar: u64, rhythm_bar: u64, note: usize) -> Place {
    Place::Bar {
        bar,
        rhythm_bar,
        note,
    }
}

/// The `bar` and `rhythm_bar` of each note that starts a bar.
fn bar_counts(notes: &[PlayedNote]) -> Vec<(u64, u64)> {
    notes
        .iter()
        .filter_map(|played| match played.place {
            Place::Bar {
                bar,
                rhythm_bar,
                note: 0,
            } => Some((bar, rhythm_bar)),
            _ => None,
        })
        .collect()
}

#[test]
fn the_bars_of_a_rhythm_count_from_when_it_takes_over() {
    let mut transport = playing(plain_bar(4, 4), 60, Practice::default());
    let mut notes = take(&mut transport, 9);
    assert_eq!(transport.change_bar(plain_bar(3, 4)), None);
    notes.extend(take(&mut transport, 3 + 6));
    let _ = transport.change_section(plain_bar(2, 4), tempo(90));
    notes.extend(take(&mut transport, 4));
    assert_eq!(
        bar_counts(&notes),
        [(0, 0), (1, 1), (2, 2), (3, 0), (4, 1), (5, 0), (6, 1)]
    );
}

#[test]
fn a_speed_trainer_step_does_not_count_the_bars_of_a_rhythm_again() {
    let practice = Practice {
        speed_trainer: Some(trainer(2, 10, 300)),
        ..Practice::default()
    };
    let mut transport = playing(plain_bar(2, 4), 60, practice);
    let notes = take(&mut transport, 10);
    assert_eq!(bar_counts(&notes), [(0, 0), (1, 1), (0, 2), (1, 3), (0, 4)]);
}

#[test]
fn a_custom_pattern_finishes_before_the_next_bar_takes_over() {
    let mut transport = playing(custom_bar(4, 4, eighths(11)), 60, Practice::default());
    next(&mut transport);
    assert_eq!(transport.change_bar(plain_bar(4, 4)), None);
    let gaps = gaps(&take(&mut transport, 14));
    assert_eq!(gaps[..10], [22_050; 10]);
    assert_eq!(gaps[10..], [44_100; 3]);
}

#[test]
fn a_change_before_the_first_click_applies_to_it() {
    let practice = Practice {
        count_in: true,
        ..Practice::default()
    };
    let mut transport = playing(plain_bar(4, 4), 60, practice);
    assert_eq!(transport.change_section(plain_bar(2, 4), tempo(120)), None);
    let notes = take(&mut transport, 3);
    assert_eq!(notes[1].place, Place::CountIn { beat: 1 });
    assert_eq!(notes[2].place, bar_place(0, 0, 0));
    assert_eq!(gaps(&notes), [22_050; 2]);
}

#[test]
fn a_new_section_brings_its_tempo_and_keeps_later_changes() {
    use Stroke::{Accent, Normal};
    let mut transport = playing(plain_bar(4, 4), 60, Practice::default());
    let mut notes = take(&mut transport, 2);
    transport.change_tempo(tempo(90));
    let _ = transport.change_section(plain_bar(3, 4), tempo(200));
    // These belong to the section that is waiting, so the bar being played ignores them.
    transport.change_tempo(tempo(120));
    let _ = transport.change_bar(plain_bar(2, 4));
    transport.change_accents(accents(&[0, 3]));
    notes.extend(take(&mut transport, 5));
    assert_eq!(
        gaps(&notes),
        [44_100, 44_100, 29_400, 29_400, 22_050, 22_050]
    );
    assert_eq!(
        strokes(&notes),
        [Normal, Normal, Normal, Normal, Accent, Normal, Accent]
    );
}

#[test]
fn accents_reach_both_bars_when_only_the_rhythm_is_changing() {
    use Stroke::{Accent, Normal};
    let mut transport = playing(plain_bar(2, 4), 60, Practice::default());
    next(&mut transport);
    let _ = transport.change_bar(plain_bar(2, 4));
    transport.change_accents(accents(&[1]));
    let notes = take(&mut transport, 4);
    assert_eq!(strokes(&notes), [Accent, Normal, Accent, Normal]);

    // With a different number of beats, they are only for the new time signature.
    let _ = transport.change_bar(plain_bar(3, 4));
    transport.change_accents(accents(&[2]));
    let notes = take(&mut transport, 4);
    assert_eq!(strokes(&notes), [Accent, Normal, Normal, Accent]);
}

#[test]
fn every_replaced_bar_is_handed_back() {
    let mut transport = playing(plain_bar(1, 4), 60, Practice::default());
    next(&mut transport);
    assert_eq!(transport.change_bar(plain_bar(2, 4)), None);
    // The bar of 2 never got to play.
    assert_eq!(transport.change_bar(plain_bar(3, 4)), Some(plain_bar(2, 4)));
    next(&mut transport);
    // The bar of 3 is playing, so the bar of 1 is finished with.
    assert_eq!(transport.change_bar(plain_bar(4, 4)), Some(plain_bar(1, 4)));
    transport.stop();
    assert_eq!(transport.change_bar(plain_bar(5, 4)), Some(plain_bar(3, 4)));
    assert_eq!(transport.change_bar(plain_bar(6, 4)), Some(plain_bar(4, 4)));
}

/// The interface draws the bar that is heard, not the one that was chosen last.
#[test]
fn every_note_says_which_bar_it_belongs_to() {
    let practice = Practice {
        count_in: true,
        ..Practice::default()
    };
    let mut transport = playing(plain_bar(2, 4).with_id(1), 60, practice);
    let mut plans = vec![next(&mut transport).plan];
    drop(transport.change_section(plain_bar(3, 4).with_id(2), tempo(90)));
    plans.extend(take(&mut transport, 6).iter().map(|note| note.plan));
    drop(transport.change_bar(plain_bar(3, 4).with_id(3)));
    plans.extend(take(&mut transport, 2).iter().map(|note| note.plan));
    assert_eq!(plans, [1, 1, 2, 2, 2, 2, 2, 2, 3]);
}

#[test]
fn changes_apply_at_once_while_stopped() {
    let mut transport = Transport::new(sample_rate(RATE), plain_bar(4, 4), tempo(60));
    let _ = transport.change_section(plain_bar(2, 4), tempo(90));
    transport.change_tempo(tempo(120));
    transport.change_accents(accents(&[1]));
    transport.start(Practice::default());
    let notes = take(&mut transport, 3);
    assert_eq!(
        strokes(&notes),
        [Stroke::Normal, Stroke::Accent, Stroke::Normal]
    );
    assert_eq!(gaps(&notes), [22_050; 2]);
}

#[test]
fn a_waiting_change_is_kept_when_playback_stops() {
    let mut transport = playing(plain_bar(4, 4), 60, Practice::default());
    next(&mut transport);
    let _ = transport.change_section(plain_bar(1, 4), tempo(120));
    transport.start(Practice::default());
    let notes = take(&mut transport, 2);
    assert_eq!(notes[1].place, bar_place(1, 1, 0));
    assert_eq!(gaps(&notes), [22_050]);
}

#[test]
fn the_speed_trainer_carries_on_from_a_new_tempo_without_changing_the_sections() {
    let practice = Practice {
        speed_trainer: Some(trainer(1, 10, 300)),
        ..Practice::default()
    };
    let mut transport = playing(plain_bar(2, 4), 100, practice);
    let mut notes = take(&mut transport, 3);
    transport.change_tempo(tempo(150));
    notes.extend(take(&mut transport, 3));
    let bpm: Vec<u16> = notes.iter().map(|note| note.tempo.bpm()).collect();
    assert_eq!(bpm, [100, 100, 110, 150, 160, 160]);

    transport.start(Practice::default());
    assert_eq!(next(&mut transport).tempo, tempo(100));
}

#[test]
fn the_speed_trainer_counts_bars_of_a_new_length() {
    let practice = Practice {
        speed_trainer: Some(trainer(4, 10, 300)),
        ..Practice::default()
    };
    let mut transport = playing(plain_bar(4, 4), 100, practice);
    // Three bars of 4, then one bar of 3 to make up the four.
    let mut notes = take(&mut transport, 12);
    let _ = transport.change_bar(plain_bar(3, 4));
    notes.extend(take(&mut transport, 4));
    let first_step = notes.iter().position(|note| note.tempo == tempo(110));
    assert_eq!(first_step, Some(15));
}

#[derive(Clone, Copy)]
enum ModelNext {
    Start,
    CountIn(u8),
    Bar(usize),
}

/// A slow and simple copy of what should happen, to compare random sessions with.
///
/// It adds up time one gap at a time as exact fractions, and keeps a list of every bar played.
struct Model {
    bar: BarPlan,
    waiting: Option<(BarPlan, Option<u16>)>,
    bpm: u16,
    next_bpm: Option<u16>,
    practice: Practice,
    /// Takes over at the next bar.
    next_speed_trainer: Option<Option<SpeedTrainer>>,
    /// The length and beats per bar of each bar since the last step.
    played: Vec<(Beats, u8)>,
    next: ModelNext,
    now: Fraction,
}

impl Model {
    /// Moves on to the next note, and gives its exact time, tempo and stroke.
    fn next_note(&mut self) -> (Fraction, u16, Stroke) {
        let bar_is_over = match self.next {
            ModelNext::Start => true,
            ModelNext::CountIn(beat) => beat == self.bar.beats_per_bar(),
            ModelNext::Bar(note) => note == self.bar.notes().count(),
        };
        if bar_is_over {
            self.start_bar();
        }
        self.bpm = self.next_bpm.take().unwrap_or(self.bpm);
        if bar_is_over {
            self.step_up_or_begin();
        }

        let (stroke, length) = match self.next {
            ModelNext::Start => unreachable!("a bar has started"),
            ModelNext::CountIn(beat) => {
                self.next = ModelNext::CountIn(beat + 1);
                let stroke = [Stroke::Normal, Stroke::Accent][usize::from(beat == 0)];
                (stroke, Beats::ONE)
            }
            ModelNext::Bar(index) => {
                self.next = ModelNext::Bar(index + 1);
                let notes: Vec<_> = self.bar.notes().collect();
                let end = notes
                    .get(index + 1)
                    .map_or(self.bar.length(), |note| note.position);
                (notes[index].stroke, end - notes[index].position)
            }
        };
        let start = self.now;
        self.now = start.plus(
            count_units(length) * 60 * u128::from(RATE),
            u128::from(UNITS_PER_BEAT) * u128::from(self.bpm),
        );
        (start, self.bpm, stroke)
    }

    fn start_bar(&mut self) {
        if let ModelNext::Bar(_) = self.next {
            self.played
                .push((self.bar.length(), self.bar.beats_per_bar()));
        }
        if let Some((bar, bpm)) = self.waiting.take() {
            self.bar = bar;
            self.next_bpm = bpm.or(self.next_bpm);
            // Marks where a new bar starts, so what is left of the old one is not counted.
            self.played.push((Beats::ZERO, 0));
        }
    }

    fn step_up_or_begin(&mut self) {
        if let Some(speed_trainer) = self.next_speed_trainer.take() {
            self.practice.speed_trainer = speed_trainer;
            self.played.clear();
        }
        let counts_in = match self.next {
            ModelNext::Start => true,
            ModelNext::CountIn(_) => false,
            ModelNext::Bar(_) => self.step_up(),
        };
        self.next = if counts_in && self.practice.count_in {
            ModelNext::CountIn(0)
        } else {
            ModelNext::Bar(0)
        };
    }

    fn step_up(&mut self) -> bool {
        let Some(trainer) = self.practice.speed_trainer else {
            return false;
        };
        if self.bars_since_step() < u128::from(trainer.bars_per_step.get())
            || self.bpm >= trainer.highest.bpm()
        {
            return false;
        }
        self.bpm = (self.bpm + trainer.step_bpm.get()).min(trainer.highest.bpm());
        self.played.clear();
        true
    }

    /// Adds up each run of equal bars, and rounds each run down to whole bars. A pattern that
    /// does not fit the bar evenly counts each play as a bar.
    fn bars_since_step(&self) -> u128 {
        self.played
            .split(|&(_, beats_per_bar)| beats_per_bar == 0)
            .filter_map(|run| {
                let (length, beats_per_bar) = *run.first()?;
                let bar = u128::from(beats_per_bar) * u128::from(UNITS_PER_BEAT);
                let length = count_units(length);
                let fits = bar.is_multiple_of(length) || length.is_multiple_of(bar);
                let plays = run.len() as u128;
                Some(if fits { plays * length / bar } else { plays })
            })
            .sum()
    }

    fn change_accents(&mut self, accents: Accents) {
        let beats = self.bar.beats_per_bar();
        let for_this_bar = match &mut self.waiting {
            None => true,
            Some((next, bpm)) => {
                next.set_accents(accents);
                bpm.is_none() && next.beats_per_bar() == beats
            }
        };
        if for_this_bar {
            self.bar.set_accents(accents);
        }
    }
}

/// Makes one random change to both the engine and the model.
fn change_something(
    random: &mut Random,
    tempos: &[u16],
    engine: &mut Transport,
    model: &mut Model,
) {
    let bpm = random.pick(tempos);
    match random.below(5) {
        0 => {
            engine.change_tempo(tempo(bpm));
            match &mut model.waiting {
                Some((_, Some(waiting))) => *waiting = bpm,
                _ => model.next_bpm = Some(bpm),
            }
        }
        1 => {
            let accents = random.accents();
            engine.change_accents(accents);
            model.change_accents(accents);
        }
        2 => {
            let bar = random.bar();
            let _ = engine.change_bar(bar.clone());
            let section_bpm = model.waiting.take().and_then(|(_, bpm)| bpm);
            model.waiting = Some((bar, section_bpm));
        }
        3 => {
            let bar = random.bar();
            let _ = engine.change_section(bar.clone(), tempo(bpm));
            model.waiting = Some((bar, Some(bpm)));
        }
        _ => {
            // Only with tempos in tens, which the trainer keeps.
            let mut practice = random_practice(random);
            if !tempos.contains(&10) {
                practice.speed_trainer = None;
            }
            // Any sample will do: without a timer, it is not used.
            engine.change_practice(practice, SamplePosition(0));
            let chosen = model
                .next_speed_trainer
                .unwrap_or(model.practice.speed_trainer);
            if practice.speed_trainer != chosen {
                model.next_speed_trainer = Some(practice.speed_trainer);
            }
            model.practice.count_in = practice.count_in;
        }
    }
}

fn random_practice(random: &mut Random) -> Practice {
    let speed_trainer = (random.below(2) == 0).then(|| {
        let bars = 1 + random.below(4) as u16;
        trainer(bars, random.pick(&[10, 30, 50]), 300)
    });
    Practice {
        count_in: random.below(2) == 0,
        speed_trainer,
        timer_seconds: None,
    }
}

#[test]
fn thousands_of_random_sessions_play_every_note_once_in_order() {
    const SESSIONS: u64 = 3_000;
    const NOTES: usize = 150;
    let mut changes = 0;
    for seed in 0..SESSIONS {
        let mut random = Random(seed);
        let practice = random_practice(&mut random);
        // The trainer adds tens, and tens keep the exact fractions small enough to add up.
        let tempos: &[u16] = match practice.speed_trainer {
            Some(_) => &[10, 60, 110, 130, 170, 290, 300],
            None => &[1, 7, 97, 120, 130, 299, 300],
        };
        let (bar, bpm) = (random.bar(), random.pick(tempos));
        let mut engine = playing(bar.clone(), bpm, practice);
        let mut model = Model {
            bar,
            waiting: None,
            bpm,
            next_bpm: None,
            practice,
            next_speed_trainer: None,
            played: Vec::new(),
            next: ModelNext::Start,
            now: Fraction::ZERO,
        };
        let mut last = None;
        for index in 0..NOTES {
            while random.below(5) == 0 {
                change_something(&mut random, tempos, &mut engine, &mut model);
                changes += 1;
            }
            let note = next(&mut engine);
            let (exact, bpm, stroke) = model.next_note();
            assert_nearest(
                note.sample,
                exact,
                format_args!("seed {seed}, note {index}"),
            );
            assert_eq!(note.tempo.bpm(), bpm, "seed {seed}, note {index}");
            assert_eq!(note.stroke, stroke, "seed {seed}, note {index}");
            assert!(
                last < Some(note.sample),
                "seed {seed}: doubled or out of order"
            );
            last = Some(note.sample);
        }
    }
    assert!(changes > 50_000, "only {changes} changes");
}
