use std::mem;

use crate::bar::BarPlan;
use crate::meter::Accents;
use crate::timeline::Tempo;

/// The bar being played, and the one that takes over when the next bar starts.
///
/// The audio thread must not free memory, so a bar that is finished with is kept here until the
/// next change hands it back.
#[derive(Debug)]
pub(crate) struct BarQueue {
    playing: BarPlan,
    /// The bar that is waiting to play, or the last one that was replaced.
    spare: Option<BarPlan>,
    waiting: Waiting,
}

/// What takes over when the next bar starts.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Waiting {
    Nothing,
    /// A new bar for the same section.
    Bar,
    /// Another section, with its own tempo.
    Section(Tempo),
}

impl BarQueue {
    pub(crate) const fn new(playing: BarPlan) -> Self {
        Self {
            playing,
            spare: None,
            waiting: Waiting::Nothing,
        }
    }

    pub(crate) const fn playing(&self) -> &BarPlan {
        &self.playing
    }

    /// Makes this bar wait, and gives back one that is no longer needed.
    pub(crate) fn change_bar(&mut self, bar: BarPlan) -> Option<BarPlan> {
        // When a section is waiting, this is a change to that section, which keeps its tempo.
        if self.waiting == Waiting::Nothing {
            self.waiting = Waiting::Bar;
        }
        self.spare.replace(bar)
    }

    /// Makes this section wait, and gives back a bar that is no longer needed.
    pub(crate) fn change_section(&mut self, bar: BarPlan, tempo: Tempo) -> Option<BarPlan> {
        self.waiting = Waiting::Section(tempo);
        self.spare.replace(bar)
    }

    /// Gives the tempo to the waiting section. Does nothing and returns false if there is none.
    pub(crate) fn change_waiting_tempo(&mut self, tempo: Tempo) -> bool {
        let section_waits = matches!(self.waiting, Waiting::Section(_));
        if section_waits {
            self.waiting = Waiting::Section(tempo);
        }
        section_waits
    }

    /// Accents go to the bar they were chosen for. If only the rhythm is about to change, the
    /// beats are the same, so the bar being played gets them too.
    pub(crate) fn change_accents(&mut self, accents: Accents) {
        let next = match self.waiting {
            Waiting::Nothing => None,
            Waiting::Bar | Waiting::Section(_) => self.spare.as_mut(),
        };
        let Some(next) = next else {
            self.playing.set_accents(accents);
            return;
        };
        next.set_accents(accents);
        let same_beats = next.beats_per_bar() == self.playing.beats_per_bar();
        if self.waiting == Waiting::Bar && same_beats {
            self.playing.set_accents(accents);
        }
    }

    /// Lets whatever is waiting take over, and says what it was.
    pub(crate) fn advance(&mut self) -> Waiting {
        let waiting = mem::replace(&mut self.waiting, Waiting::Nothing);
        if waiting != Waiting::Nothing
            && let Some(next) = &mut self.spare
        {
            mem::swap(&mut self.playing, next);
        }
        waiting
    }
}
