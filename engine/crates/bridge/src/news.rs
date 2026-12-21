use std::sync::{Arc, Mutex, MutexGuard, PoisonError};

use crate::api::{Beat, Status};

/// Where everything that happens is announced, to anyone who wants to know. Copies share the same
/// watchers.
#[derive(Clone, Default)]
pub struct News(Arc<Mutex<Board>>);

/// Is told something, and gives whether it still wants to know. It must not wait for anything.
type Watcher<T> = Box<dyn FnMut(T) -> bool + Send>;

struct Board {
    status: Status,
    status_watchers: Vec<Watcher<Status>>,
    beat_watchers: Vec<Watcher<Beat>>,
}

impl Default for Board {
    fn default() -> Self {
        Self {
            status: Status {
                is_playing: false,
                bpm: 0,
                beats_per_bar: 0,
                message: None,
                is_beat_window_open: false,
                is_beat_window_on_top: false,
            },
            status_watchers: Vec::new(),
            beat_watchers: Vec::new(),
        }
    }
}

impl News {
    /// Nothing has happened, and nobody is watching.
    pub fn new() -> Self {
        Self::default()
    }

    /// Tells the watcher about every note from now on, until it returns false.
    pub fn watch_beats(&self, watcher: impl FnMut(Beat) -> bool + Send + 'static) {
        self.board().beat_watchers.push(Box::new(watcher));
    }

    /// Tells the watcher the status now and after each change, until it returns false.
    pub fn watch_status(&self, mut watcher: impl FnMut(Status) -> bool + Send + 'static) {
        let mut board = self.board();
        if watcher(board.status.clone()) {
            board.status_watchers.push(Box::new(watcher));
        }
    }

    /// Announces a note.
    pub fn report(&self, beat: &Beat) {
        self.board()
            .beat_watchers
            .retain_mut(|watch| watch(beat.clone()));
    }

    /// Changes the status, and announces it if anything is different.
    pub fn change_status(&self, change: impl FnOnce(&mut Status)) {
        let board = &mut *self.board();
        let before = board.status.clone();
        change(&mut board.status);
        if board.status != before {
            let status = &board.status;
            board
                .status_watchers
                .retain_mut(|watch| watch(status.clone()));
        }
    }

    /// Lets go of everyone watching. For Dart, that is the end of the stream.
    pub fn end(&self) {
        let mut board = self.board();
        board.status_watchers.clear();
        board.beat_watchers.clear();
    }

    /// A watcher that panicked cannot leave the lists half changed, so they stay usable.
    fn board(&self) -> MutexGuard<'_, Board> {
        self.0.lock().unwrap_or_else(PoisonError::into_inner)
    }
}
