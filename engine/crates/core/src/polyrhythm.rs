use crate::beats::Beats;
use crate::error::RhythmError;

/// What a polyrhythm's pulses are spread across.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum PolyrhythmSpan {
    /// The whole ratio fits into each beat.
    Beat,
    /// The whole ratio fits into the bar once.
    Bar,
}

/// Two sets of evenly spread pulses played together, such as 3:2.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Polyrhythm {
    main: u8,
    secondary: u8,
    span: PolyrhythmSpan,
}

/// The most pulses on either side of the ratio.
const MAX_PULSES: u8 = 16;

impl Polyrhythm {
    /// Each side of the ratio is 1 to 16.
    pub const fn new(main: u8, secondary: u8, span: PolyrhythmSpan) -> Result<Self, RhythmError> {
        if main == 0 || secondary == 0 || main > MAX_PULSES || secondary > MAX_PULSES {
            return Err(RhythmError::NoSuchPolyrhythm { main, secondary });
        }
        Ok(Self {
            main,
            secondary,
            span,
        })
    }

    /// The first number of the ratio. These pulses are accented.
    pub const fn main(self) -> u8 {
        self.main
    }

    /// The second number of the ratio.
    pub const fn secondary(self) -> u8 {
        self.secondary
    }

    /// What the ratio is spread across.
    pub const fn span(self) -> PolyrhythmSpan {
        self.span
    }

    /// The exact position of every main pulse in a bar.
    pub fn main_pulses(self, beats_per_bar: u8) -> impl Iterator<Item = Beats> {
        self.pulses(self.main, beats_per_bar)
    }

    /// The exact position of every secondary pulse in a bar.
    pub fn secondary_pulses(self, beats_per_bar: u8) -> impl Iterator<Item = Beats> {
        self.pulses(self.secondary, beats_per_bar)
    }

    fn pulses(self, pulses_per_span: u8, beats_per_bar: u8) -> impl Iterator<Item = Beats> {
        let beats_per_bar = u32::from(beats_per_bar);
        let (span, spans_per_bar) = match self.span {
            PolyrhythmSpan::Beat => (Beats::ONE, beats_per_bar),
            PolyrhythmSpan::Bar => (Beats::whole(beats_per_bar), 1),
        };
        // Exact, because a beat splits evenly into any number up to 16.
        let gap = Beats::from_ticks(span.ticks() / u64::from(pulses_per_span));
        (0..u32::from(pulses_per_span) * spans_per_bar).map(move |pulse| gap * pulse)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn impossible_ratios_are_refused() {
        for (main, secondary) in [(0, 2), (3, 0), (17, 2), (3, 17)] {
            assert_eq!(
                Polyrhythm::new(main, secondary, PolyrhythmSpan::Bar),
                Err(RhythmError::NoSuchPolyrhythm { main, secondary })
            );
        }
    }

    /// Compares by multiplying out, so the test does no rounding of its own.
    #[test]
    fn every_ratio_is_spread_exactly() {
        for beats in 1..=32_u8 {
            for count in 1..=MAX_PULSES {
                for (span, total) in [
                    (PolyrhythmSpan::Beat, u64::from(count) * u64::from(beats)),
                    (PolyrhythmSpan::Bar, u64::from(count)),
                ] {
                    let polyrhythm = Polyrhythm::new(count, count, span).unwrap();
                    let main: Vec<_> = polyrhythm.main_pulses(beats).collect();
                    assert_eq!(main.len() as u64, total);
                    assert!(polyrhythm.secondary_pulses(beats).eq(main.iter().copied()));

                    let bar = Beats::whole(u32::from(beats)).ticks();
                    for (pulse, position) in (0_u64..).zip(main) {
                        assert_eq!(position.ticks() * total, bar * pulse);
                    }
                }
            }
        }
    }
}
