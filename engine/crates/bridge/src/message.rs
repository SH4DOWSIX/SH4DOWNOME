use crate::api::{Beat, Status, Stroke};

/// What the main window tells the Beat Window, as one line of text each.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Message {
    Beat(Beat),
    Status(Status),
    Close,
}

impl Message {
    /// The two programs have different clocks, so a beat is sent as the time left until it is
    /// heard.
    pub fn to_line(&self, now_us: i64) -> String {
        match self {
            Self::Beat(beat) => format!(
                "beat {} {} {} {} {} {}\n",
                beat.heard_at_us - now_us,
                beat.is_count_in,
                beat.bar,
                beat.note,
                stroke_name(beat.stroke),
                beat.bpm
            ),
            Self::Status(status) => format!(
                "status {} {} {} {} {} {}\n",
                status.is_playing,
                status.bpm,
                status.beats_per_bar,
                status.is_beat_window_open,
                status.is_beat_window_on_top,
                // Last, because it can have spaces in it.
                status.message.as_deref().unwrap_or("").replace('\n', " ")
            ),
            Self::Close => "close\n".to_owned(),
        }
    }

    /// `None` for anything that is not a message.
    pub fn from_line(line: &str, now_us: i64) -> Option<Self> {
        let line = line.trim_end_matches(['\r', '\n']);
        let (kind, rest) = line.split_once(' ').unwrap_or((line, ""));
        match kind {
            "beat" => {
                let mut words = rest.split(' ');
                Some(Self::Beat(Beat {
                    heard_at_us: now_us.checked_add(words.next()?.parse().ok()?)?,
                    is_count_in: words.next()?.parse().ok()?,
                    bar: words.next()?.parse().ok()?,
                    note: words.next()?.parse().ok()?,
                    stroke: stroke_named(words.next()?)?,
                    bpm: words.next()?.parse().ok()?,
                }))
            }
            "status" => {
                let mut words = rest.splitn(6, ' ');
                Some(Self::Status(Status {
                    is_playing: words.next()?.parse().ok()?,
                    bpm: words.next()?.parse().ok()?,
                    beats_per_bar: words.next()?.parse().ok()?,
                    is_beat_window_open: words.next()?.parse().ok()?,
                    is_beat_window_on_top: words.next()?.parse().ok()?,
                    message: words
                        .next()
                        .filter(|message| !message.is_empty())
                        .map(str::to_owned),
                }))
            }
            "close" => Some(Self::Close),
            _ => None,
        }
    }
}

const STROKES: [(Stroke, &str); 3] = [
    (Stroke::Accent, "accent"),
    (Stroke::Normal, "normal"),
    (Stroke::Rest, "rest"),
];

fn stroke_name(stroke: Stroke) -> &'static str {
    STROKES
        .iter()
        .find(|(this, _)| *this == stroke)
        .map_or("", |(_, name)| name)
}

fn stroke_named(name: &str) -> Option<Stroke> {
    STROKES
        .iter()
        .find(|(_, this)| *this == name)
        .map(|(stroke, _)| *stroke)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_beat_keeps_its_moment_on_another_clock() {
        for (stroke, _) in STROKES {
            let beat = Beat {
                heard_at_us: 5_030,
                is_count_in: false,
                bar: 7,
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

    #[test]
    fn a_status_arrives_unchanged() {
        for message in [None, Some("No sound: the card said  no".to_owned())] {
            let status = Message::Status(Status {
                is_playing: true,
                bpm: 43,
                beats_per_bar: 7,
                message,
                is_beat_window_open: true,
                is_beat_window_on_top: false,
            });
            assert_eq!(Message::from_line(&status.to_line(9), 0), Some(status));
        }
    }

    #[test]
    fn anything_else_is_ignored() {
        for line in [
            "",
            "beat",
            "beat 1 2 3",
            "status true 1",
            "hello",
            "beat x false 0 0 rest 1",
        ] {
            assert_eq!(Message::from_line(line, 0), None, "{line}");
        }
    }
}
