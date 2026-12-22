use std::str::FromStr;

use crate::api::{Beat, BeatStyle, Status};
use crate::section::{Note, NoteValue, Polyrhythm, Practice, Section, SpeedTrainer, Stroke};

/// What the main window tells the Beat Window, as one line of text each.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Message {
    Beat(Beat),
    Status(Status),
    Close,
}

impl Message {
    /// The two programs have different clocks, so a moment is sent as the time left until then.
    pub fn to_line(&self, now_us: i64) -> String {
        let words = match self {
            Self::Beat(beat) => beat_words(beat, now_us),
            Self::Status(status) => status_words(status, now_us),
            Self::Close => vec!["close".to_owned()],
        };
        words.join(" ") + "\n"
    }

    /// `None` for anything that is not a message.
    pub fn from_line(line: &str, now_us: i64) -> Option<Self> {
        let line = line.trim_end_matches(['\r', '\n']);
        let (kind, rest) = line.split_once(' ').unwrap_or((line, ""));
        let mut words = Words {
            words: rest.split(' '),
            now_us,
        };
        match kind {
            "beat" => words.beat().map(Self::Beat),
            "status" => words.status().map(Self::Status),
            "close" => Some(Self::Close),
            _ => None,
        }
    }
}

/// Stands for a value that is not there.
const NONE: &str = "-";

fn beat_words(beat: &Beat, now_us: i64) -> Vec<String> {
    vec![
        "beat".to_owned(),
        (beat.heard_at_us - now_us).to_string(),
        beat.bar_id.to_string(),
        beat.is_count_in.to_string(),
        beat.bar.to_string(),
        beat.rhythm_bar.to_string(),
        beat.note.to_string(),
        letter_of(&STROKES, beat.stroke).to_string(),
        beat.bpm.to_string(),
    ]
}

fn status_words(status: &Status, now_us: i64) -> Vec<String> {
    let trainer = status.practice.speed_trainer.map(|trainer| {
        format!(
            "{},{},{}",
            trainer.bars_per_step, trainer.step_bpm, trainer.highest_bpm
        )
    });
    let mut words = vec![
        "status".to_owned(),
        status.is_playing.to_string(),
        or_none(status.timer_from_us.map(|from| from - now_us)),
        status.has_trainer_tempo.to_string(),
        status.bar_id.to_string(),
        status.practice.has_count_in.to_string(),
        or_none(status.practice.timer_seconds),
        or_none(trainer),
        or_none(status.message.as_deref().map(escaped)),
        status.is_beat_window_open.to_string(),
        status.is_beat_window_on_top.to_string(),
        or_none(status.accent_rgb),
        status.visual_sync_ms.to_string(),
        letter_of(&STYLES, status.style).to_string(),
        letter_of(&STYLES, status.polyrhythm_style).to_string(),
    ];
    if let Some(section) = &status.section {
        words.extend(section_words(section));
    }
    words
}

fn section_words(section: &Section) -> [String; 8] {
    let polyrhythm = section
        .polyrhythm
        .map(|ratio| format!("{},{},{}", ratio.main, ratio.secondary, ratio.is_per_beat));
    let accents = section.accents.iter().map(|&on| if on { '1' } else { '0' });
    let notes = section.notes.iter().map(|&note| note_word(note));
    [
        escaped(&section.label),
        section.bpm.to_string(),
        section.time_top.to_string(),
        section.time_bottom.to_string(),
        accents.collect(),
        section.is_custom.to_string(),
        or_none(polyrhythm),
        notes.collect::<Vec<_>>().join(","),
    ]
}

/// The note value and how it is played, then its dot or tuplet: `qn`, `ea.`, `sr5`.
fn note_word(note: Note) -> String {
    let mut word = String::from_iter([
        letter_of(&NOTE_VALUES, note.value),
        letter_of(&STROKES, note.stroke),
    ]);
    if note.is_dotted {
        word.push('.');
    }
    if let Some(number) = note.tuplet {
        word.push_str(&number.to_string());
    }
    word
}

fn note_from(word: &str) -> Option<Note> {
    let mut letters = word.chars();
    let value = named(&NOTE_VALUES, letters.next()?)?;
    let stroke = named(&STROKES, letters.next()?)?;
    let rest = letters.as_str();
    let (is_dotted, number) = match rest.strip_prefix('.') {
        Some(number) => (true, number),
        None => (false, rest),
    };
    let tuplet = if number.is_empty() {
        None
    } else {
        Some(number.parse().ok()?)
    };
    Some(Note {
        value,
        is_dotted,
        tuplet,
        stroke,
    })
}

fn or_none(value: Option<impl ToString>) -> String {
    value.map_or_else(|| NONE.to_owned(), |value| value.to_string())
}

/// Text as one word, that is never mistaken for [`NONE`].
fn escaped(text: &str) -> String {
    let mut word = "=".to_owned();
    for letter in text.chars() {
        match letter {
            '%' => word.push_str("%p"),
            ' ' => word.push_str("%s"),
            '\n' => word.push_str("%n"),
            '\r' => word.push_str("%r"),
            other => word.push(other),
        }
    }
    word
}

fn unescaped(word: &str) -> Option<String> {
    let mut text = String::new();
    let mut letters = word.strip_prefix('=')?.chars();
    while let Some(letter) = letters.next() {
        text.push(match letter {
            '%' => match letters.next()? {
                'p' => '%',
                's' => ' ',
                'n' => '\n',
                'r' => '\r',
                _ => return None,
            },
            other => other,
        });
    }
    Some(text)
}

/// The words of a line, read one after another.
struct Words<'a, I: Iterator<Item = &'a str>> {
    words: I,
    now_us: i64,
}

impl<'a, I: Iterator<Item = &'a str>> Words<'a, I> {
    fn value<T: FromStr>(&mut self) -> Option<T> {
        self.words.next()?.parse().ok()
    }

    /// The outer `None` is for words that make no sense.
    #[allow(
        clippy::option_option,
        reason = "a missing value is not an unreadable one"
    )]
    fn optional<T>(&mut self, read: impl FnOnce(&str) -> Option<T>) -> Option<Option<T>> {
        match self.words.next()? {
            NONE => Some(None),
            word => read(word).map(Some),
        }
    }

    fn beat(&mut self) -> Option<Beat> {
        Some(Beat {
            heard_at_us: self.now_us.checked_add(self.value()?)?,
            bar_id: self.value()?,
            is_count_in: self.value()?,
            bar: self.value()?,
            rhythm_bar: self.value()?,
            note: self.value()?,
            stroke: named(&STROKES, self.value()?)?,
            bpm: self.value()?,
        })
    }

    fn status(&mut self) -> Option<Status> {
        let now_us = self.now_us;
        Some(Status {
            is_playing: self.value()?,
            timer_from_us: self.optional(|word| now_us.checked_add(word.parse().ok()?))?,
            has_trainer_tempo: self.value()?,
            bar_id: self.value()?,
            practice: Practice {
                has_count_in: self.value()?,
                timer_seconds: self.optional(|word| word.parse().ok())?,
                speed_trainer: self.optional(speed_trainer_from)?,
            },
            message: self.optional(unescaped)?,
            is_beat_window_open: self.value()?,
            is_beat_window_on_top: self.value()?,
            accent_rgb: self.optional(|word| word.parse().ok())?,
            visual_sync_ms: self.value()?,
            style: named(&STYLES, self.value()?)?,
            polyrhythm_style: named(&STYLES, self.value()?)?,
            section: match self.words.next() {
                Some(label) => Some(self.section(label)?),
                None => None,
            },
        })
    }

    fn section(&mut self, label: &str) -> Option<Section> {
        Some(Section {
            label: unescaped(label)?,
            bpm: self.value()?,
            time_top: self.value()?,
            time_bottom: self.value()?,
            accents: self.words.next()?.chars().map(|on| on == '1').collect(),
            is_custom: self.value()?,
            polyrhythm: self.optional(polyrhythm_from)?,
            notes: self
                .words
                .next()?
                .split(',')
                .filter(|word| !word.is_empty())
                .map(note_from)
                .collect::<Option<_>>()?,
        })
    }
}

fn speed_trainer_from(word: &str) -> Option<SpeedTrainer> {
    let mut parts = word.split(',');
    Some(SpeedTrainer {
        bars_per_step: parts.next()?.parse().ok()?,
        step_bpm: parts.next()?.parse().ok()?,
        highest_bpm: parts.next()?.parse().ok()?,
    })
}

fn polyrhythm_from(word: &str) -> Option<Polyrhythm> {
    let mut parts = word.split(',');
    Some(Polyrhythm {
        main: parts.next()?.parse().ok()?,
        secondary: parts.next()?.parse().ok()?,
        is_per_beat: parts.next()?.parse().ok()?,
    })
}

const STROKES: [(Stroke, char); 3] = [
    (Stroke::Accent, 'a'),
    (Stroke::Normal, 'n'),
    (Stroke::Rest, 'r'),
];

const STYLES: [(BeatStyle, char); 8] = [
    (BeatStyle::Dial, 'd'),
    (BeatStyle::Score, 's'),
    (BeatStyle::Classic, 'c'),
    (BeatStyle::Pulse, 'p'),
    (BeatStyle::Sweep, 'w'),
    (BeatStyle::Lcd, 'l'),
    (BeatStyle::Stage, 't'),
    (BeatStyle::Polyrhythm, 'y'),
];

const NOTE_VALUES: [(NoteValue, char); 7] = [
    (NoteValue::Whole, 'w'),
    (NoteValue::Half, 'h'),
    (NoteValue::Quarter, 'q'),
    (NoteValue::Eighth, 'e'),
    (NoteValue::Sixteenth, 's'),
    (NoteValue::ThirtySecond, 't'),
    (NoteValue::SixtyFourth, 'x'),
];

fn letter_of<T: Copy + PartialEq>(names: &[(T, char)], wanted: T) -> char {
    names
        .iter()
        .find(|(this, _)| *this == wanted)
        .map_or('?', |(_, letter)| *letter)
}

fn named<T: Copy>(names: &[(T, char)], wanted: char) -> Option<T> {
    names
        .iter()
        .find(|(_, letter)| *letter == wanted)
        .map(|(this, _)| *this)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_beat_keeps_its_moment_on_another_clock() {
        for (stroke, _) in STROKES {
            let beat = Beat {
                heard_at_us: 5_030,
                bar_id: 12,
                is_count_in: false,
                bar: 7,
                rhythm_bar: 11,
                note: 3,
                stroke,
                bpm: 130,
            };
            let line = Message::Beat(beat.clone()).to_line(5_000);
            let expected = Beat {
                heard_at_us: 930,
                ..beat
            };
            assert_eq!(
                Message::from_line(&line, 900),
                Some(Message::Beat(expected))
            );
        }
    }

    fn every_kind_of_note() -> Vec<Note> {
        let mut notes = Vec::new();
        for (value, _) in NOTE_VALUES {
            for (stroke, _) in STROKES {
                for (is_dotted, tuplet) in [(false, None), (true, None), (false, Some(7))] {
                    notes.push(Note {
                        value,
                        is_dotted,
                        tuplet,
                        stroke,
                    });
                }
            }
        }
        notes
    }

    fn a_full_status() -> Status {
        Status {
            is_playing: true,
            timer_from_us: Some(400),
            has_trainer_tempo: true,
            section: Some(Section {
                label: "50% slower,  then\nfast - ♪".to_owned(),
                bpm: 43,
                time_top: 7,
                time_bottom: 8,
                accents: vec![true, false, true],
                notes: every_kind_of_note(),
                is_custom: true,
                polyrhythm: Some(Polyrhythm {
                    main: 7,
                    secondary: 4,
                    is_per_beat: false,
                }),
            }),
            bar_id: 9,
            practice: Practice {
                has_count_in: true,
                timer_seconds: Some(300),
                speed_trainer: Some(SpeedTrainer {
                    bars_per_step: 4,
                    step_bpm: 2,
                    highest_bpm: 180,
                }),
            },
            message: Some("No sound: the card said  no".to_owned()),
            is_beat_window_open: true,
            is_beat_window_on_top: false,
            accent_rgb: Some(0x1D_9A_8A),
            visual_sync_ms: 240,
            style: BeatStyle::Lcd,
            polyrhythm_style: BeatStyle::Polyrhythm,
        }
    }

    #[test]
    fn a_status_arrives_unchanged() {
        let empty_section = Section {
            label: String::new(),
            accents: Vec::new(),
            notes: Vec::new(),
            polyrhythm: None,
            ..a_full_status().section.unwrap()
        };
        for status in [
            a_full_status(),
            Status::default(),
            Status {
                section: Some(empty_section),
                message: Some(String::new()),
                ..Status::default()
            },
        ] {
            let line = Message::Status(status.clone()).to_line(9);
            assert_eq!(line.lines().count(), 1);
            assert_eq!(Message::from_line(&line, 9), Some(Message::Status(status)));
        }
    }

    #[test]
    fn every_style_arrives() {
        for (style, _) in STYLES {
            let status = Status {
                style,
                polyrhythm_style: style,
                ..Status::default()
            };
            let line = Message::Status(status.clone()).to_line(0);
            assert_eq!(Message::from_line(&line, 0), Some(Message::Status(status)));
        }
    }

    #[test]
    fn the_timer_keeps_its_moment_on_another_clock() {
        let line = Message::Status(a_full_status()).to_line(500);
        let Some(Message::Status(status)) = Message::from_line(&line, 2_000) else {
            panic!("not a status");
        };
        assert_eq!(status.timer_from_us, Some(1_900));
    }

    #[test]
    fn anything_else_is_ignored() {
        for line in [
            "",
            "beat",
            "beat 1 2 3",
            "status true 1",
            "hello",
            "beat x 1 false 0 0 r 1",
            "beat 0 1 false 0 0 z 1",
        ] {
            assert_eq!(Message::from_line(line, 0), None, "{line}");
        }
        let cut_off = Message::Status(a_full_status()).to_line(0);
        let cut_off = cut_off.rsplit_once(' ').unwrap().0;
        assert_eq!(Message::from_line(cut_off, 0), None);
    }
}
