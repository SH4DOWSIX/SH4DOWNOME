//! The Beat Window is this same program, started a second time.
//!
//! Two windows in one program crash, because Flutter lets them share the graphics card in a way
//! that is not safe. This way, nothing the Beat Window does can disturb the sound either.

use std::io::{BufRead, Write};
use std::process::{Command, Stdio};
use std::sync::mpsc::{self, SyncSender};
use std::thread;

use crate::api::now_us;
use crate::message::Message;
use crate::news::News;

/// Tells the program to be the Beat Window. Also known to `app/windows/runner/main.cpp`.
const OPTION: &str = "--beat-window";
/// Several seconds of the densest rhythm. A window that is further behind does not respond any
/// more, and is told nothing further.
const MESSAGES: usize = 1_024;

/// An open Beat Window, as seen from the main window. It closes itself when this program ends.
#[derive(Debug)]
pub struct BeatWindow {
    messages: SyncSender<Message>,
}

impl BeatWindow {
    /// Opens the window, and passes all news on to it.
    pub fn open(news: &News) -> Result<Self, String> {
        let program = std::env::current_exe().map_err(|error| error.to_string())?;
        let mut child = Command::new(program)
            .arg(OPTION)
            .stdin(Stdio::piped())
            .spawn()
            .map_err(|error| error.to_string())?;
        let pipe = child.stdin.take().ok_or("the window has no input")?;

        news.change_status(|status| status.is_beat_window_open = true);
        let messages = send_news(news, pipe);
        let news = news.clone();
        thread::spawn(move || {
            // However it ends, the window is gone.
            let _ = child.wait();
            news.change_status(|status| status.is_beat_window_open = false);
        });
        Ok(Self { messages })
    }

    /// Asks the window to close. The status tells when it is gone.
    pub fn close(&self) {
        // Fails if the window is gone already.
        let _ = self.messages.try_send(Message::Close);
    }
}

/// Writes all news to the pipe, on a thread of its own, so that nobody waits for a slow window.
fn send_news(news: &News, mut pipe: impl Write + Send + 'static) -> SyncSender<Message> {
    let (messages, waiting) = mpsc::sync_channel::<Message>(MESSAGES);
    thread::spawn(move || {
        for message in waiting {
            let line = message.to_line(now_us());
            if pipe.write_all(line.as_bytes()).is_err() || message == Message::Close {
                return;
            }
        }
    });
    let to_window = messages.clone();
    news.watch_status(move |status| to_window.try_send(Message::Status(status)).is_ok());
    let to_window = messages.clone();
    news.watch_beats(move |beat| to_window.try_send(Message::Beat(beat)).is_ok());
    messages
}

/// Announces everything the main window sends. Returns when the window should close.
pub fn follow_main_window(pipe: impl BufRead, news: &News) {
    for line in pipe.lines() {
        let Ok(line) = line else { break };
        match Message::from_line(&line, now_us()) {
            Some(Message::Beat(beat)) => news.report(&beat),
            Some(Message::Status(status)) => news.change_status(|current| *current = status),
            Some(Message::Close) => break,
            None => {}
        }
    }
    news.end();
}

#[cfg(test)]
mod tests {
    use std::io::{BufReader, pipe};
    use std::time::Duration;

    use super::*;
    use crate::api::{Beat, Status};
    use crate::section::Stroke;

    const PATIENCE: Duration = Duration::from_secs(5);

    #[test]
    fn news_reaches_the_other_window_until_it_is_closed() {
        let (reader, writer) = pipe().unwrap();
        let main_window = News::new();
        let beat_window = News::new();
        let (seen, beats) = mpsc::channel();
        beat_window.watch_beats(move |beat| seen.send(beat).is_ok());
        let (seen, status) = mpsc::channel();
        beat_window.watch_status(move |status| seen.send(status).is_ok());

        let messages = send_news(&main_window, writer);
        let window = thread::spawn(move || {
            follow_main_window(BufReader::new(reader), &beat_window);
        });
        main_window.change_status(|status| status.bar_id = 77);
        let bar_id = |status: Status| status.bar_id;
        assert_eq!(status.recv_timeout(PATIENCE).map(bar_id), Ok(0));
        assert_eq!(status.recv_timeout(PATIENCE).map(bar_id), Ok(77));

        let sent = Beat {
            heard_at_us: now_us() + 50_000,
            bar_id: 77,
            is_count_in: false,
            bar: 1,
            rhythm_bar: 3,
            note: 2,
            stroke: Stroke::Normal,
            bpm: 77,
        };
        main_window.report(&sent);
        let received = beats.recv_timeout(PATIENCE).unwrap();
        assert_eq!(
            (received.bar, received.rhythm_bar, received.note),
            (1, 3, 2)
        );
        // Here both windows have the same clock. The trip itself may take a moment.
        let late = received.heard_at_us - sent.heard_at_us;
        assert!((0..20_000).contains(&late), "{late} µs late");

        messages.send(Message::Close).unwrap();
        window.join().unwrap();
        assert!(beats.recv_timeout(PATIENCE).is_err(), "the news has ended");
    }

    #[test]
    fn a_window_that_hangs_holds_nobody_up() {
        let (_never_read, writer) = pipe().unwrap();
        let news = News::new();
        let _messages = send_news(&news, writer);
        let (done, finished) = mpsc::channel();
        thread::spawn(move || {
            for bar_id in 0..20_000 {
                news.change_status(|status| status.bar_id = bar_id);
            }
            done.send(()).unwrap();
        });
        assert!(finished.recv_timeout(PATIENCE).is_ok());
    }
}
