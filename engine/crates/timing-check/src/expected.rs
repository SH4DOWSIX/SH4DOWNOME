//! Where every click should be. Worked out here from the written rhythm, separately from the
//! engine's own sample positions, so that a mistake there cannot hide itself.

use sh4downome_core::{BarPlan, Stroke, Tempo};

const SECONDS_PER_MINUTE: f64 = 60.0;

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ExpectedClick {
    /// Counted from the start of the first bar.
    pub seconds: f64,
    pub accented: bool,
}

/// Every click of a bar that repeats without end. Endless, unless the bar has no clicks at all.
pub fn expected_clicks(bar: &BarPlan, tempo: Tempo) -> impl Iterator<Item = ExpectedClick> + '_ {
    let seconds_per_beat = SECONDS_PER_MINUTE / f64::from(tempo.bpm());
    let has_clicks = bar.notes().any(|note| note.stroke != Stroke::Rest);
    let bars = if has_clicks { u32::MAX } else { 0 };
    (0..bars).flat_map(move |repeat| {
        let bar_start = bar.length().to_f64() * f64::from(repeat);
        bar.notes()
            .filter(|note| note.stroke != Stroke::Rest)
            .map(move |note| ExpectedClick {
                seconds: (bar_start + note.position.to_f64()) * seconds_per_beat,
                accented: note.stroke == Stroke::Accent,
            })
    })
}

/// The shortest time between two clicks, or `None` if there are no clicks.
pub fn shortest_gap(bar: &BarPlan, tempo: Tempo) -> Option<f64> {
    let one_bar_and_one_click = bar
        .notes()
        .filter(|note| note.stroke != Stroke::Rest)
        .count()
        + 1;
    let clicks: Vec<_> = expected_clicks(bar, tempo)
        .take(one_bar_and_one_click)
        .collect();
    clicks
        .windows(2)
        .map(|pair| pair[1].seconds - pair[0].seconds)
        .reduce(f64::min)
}
