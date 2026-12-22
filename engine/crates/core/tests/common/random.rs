use sh4downome_core::{
    Accents, BarPlan, BeatUnit, Note, NoteLength, NoteValue, Pattern, Polyrhythm, PolyrhythmSpan,
    Rhythm, Stroke, TimeSignature, built_in_subdivisions,
};

/// Repeatable random numbers (SplitMix64), so a failure can be run again.
pub struct Random(pub u64);

impl Random {
    pub fn below(&mut self, limit: usize) -> usize {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut bits = self.0;
        bits = (bits ^ (bits >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        bits = (bits ^ (bits >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        bits ^= bits >> 31;
        (bits % limit as u64) as usize
    }

    pub fn pick<T: Copy>(&mut self, options: &[T]) -> T {
        options[self.below(options.len())]
    }

    /// A note that is written with this beat.
    pub fn note(&mut self, unit: BeatUnit) -> Note {
        let value = self.pick(&NoteValue::ALL);
        let length = match self.below(3) {
            0 => NoteLength::plain(value),
            1 => NoteLength::dotted(value),
            _ => {
                let number = 2 + self.below(8) as u8;
                NoteLength::tuplet(value, number).unwrap_or(NoteLength::plain(value))
            }
        };
        if !length.fits(unit) {
            return self.note(unit);
        }
        let stroke = self.pick(&[Stroke::Normal, Stroke::Accent, Stroke::Rest]);
        Note { length, stroke }
    }

    pub fn accents(&mut self) -> Accents {
        (0..32).map(|_| self.below(2) == 0).collect()
    }

    pub fn bar(&mut self) -> BarPlan {
        let bottom = self.pick(&[2, 4, 8, 16]);
        let signature = TimeSignature::new(1 + self.below(32) as u8, bottom).unwrap();
        let rhythm = match self.below(3) {
            0 => {
                let notes = (0..=self.below(12))
                    .map(|_| self.note(signature.beat_unit()))
                    .collect();
                Rhythm::Custom(Pattern::new(notes).unwrap())
            }
            1 => {
                let main = 1 + self.below(16) as u8;
                let secondary = 1 + self.below(16) as u8;
                let span = self.pick(&[PolyrhythmSpan::Beat, PolyrhythmSpan::Bar]);
                Rhythm::Polyrhythm(Polyrhythm::new(main, secondary, span).unwrap())
            }
            _ => {
                let mut built_in = built_in_subdivisions(signature.beat_unit()).unwrap();
                let chosen = self.below(built_in.len());
                Rhythm::Subdivision(built_in.swap_remove(chosen).pattern)
            }
        };
        BarPlan::new(signature, &rhythm, self.accents()).unwrap()
    }
}
