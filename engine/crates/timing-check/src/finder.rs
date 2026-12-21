//! Finds clicks in recorded sound.
//!
//! Each click that is found is taken out of the sound, so the next one can be found even if the
//! first still rings on. Whatever is left over was not a click.

use std::ops::RangeInclusive;

use sh4downome_audio::{ClickSounds, SoundSet};

/// Enough of a click to recognise it by. Clicks closer together than this cannot be told apart.
pub const RECOGNISED_BY_MS: u32 = 3;
/// How far before the first loud sample a click can start.
const SLOW_ATTACK_MS: u32 = 10;
/// How far after it a click can start, once the volume is known.
const EARLY_NOISE_MS: u32 = 1;
/// The same for the first click. The Qt app plays the silence at the start of its sound files.
const FIRST_CLICK_WITHIN_MS: u32 = 40;
/// Sound that is not a click counts as one event until it has been quiet for this long.
const ONE_EVENT_MS: u32 = 50;

/// How well a click has to fit: 1 is a perfect copy, 0 has nothing in common.
const GOOD_FIT: f64 = 0.9;
/// Of places that fit about equally well, the first one is right. Later ones are later clicks.
const EQUAL_FIT: f64 = 0.01;
/// Quieter than any click that can be measured. Used until the volume is known.
const FIRST_SOUND_LEVEL: f32 = 0.002;
/// Sound that is louder than this share of a click has to be explained.
const LOUD: f32 = 0.25;
/// How loud a click can be, compared with the first one. All are played at the same volume, but
/// others that ring on can blur it.
const LIKELY_VOLUME: RangeInclusive<f32> = 0.6..=1.6;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct FoundClick {
    /// The sample its attack is on, counted from the start of the recording.
    pub at: u64,
    pub accented: bool,
}

/// What a recording contains.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Findings {
    pub clicks: Vec<FoundClick>,
    /// Where there was loud sound that is not a click, or part of a click was missing.
    pub strange_sounds: Vec<u64>,
    /// The loudest sound left when the clicks are taken out, compared with a click.
    pub loudest_leftover: f32,
    /// How many samples the recording has.
    pub length: u64,
}

struct Sound<'a> {
    samples: &'a [f32],
    accented: bool,
    peak: f32,
}

/// A click that was found, and has to be taken out of the sound that is still to come.
#[derive(Clone, Copy)]
struct Ringing {
    start: u64,
    sound: usize,
    gain: f32,
}

#[derive(Clone, Copy)]
struct Fit {
    quality: f64,
    gain: f32,
}

/// Takes a recording piece by piece, so it can be of any length.
pub struct Finder<'a> {
    sounds: [Sound<'a>; 2],
    hz: u32,
    /// The latest part of the recording, without the clicks that were found.
    rest: Vec<f32>,
    rest_start: u64,
    /// Everything before this sample has been looked at.
    looked_until: u64,
    ringing: Vec<Ringing>,
    /// How loud the quieter click is, once one was found.
    click_level: Option<f32>,
    /// The volume of the first click.
    first_gain: Option<f32>,
    strange_until: u64,
    findings: Findings,
}

impl<'a> Finder<'a> {
    pub fn new(sounds: &'a ClickSounds, set: SoundSet) -> Self {
        let sound = |samples: &'a [f32], accented| Sound {
            samples,
            accented,
            peak: loudest(samples),
        };
        Self {
            sounds: [
                sound(sounds.normal(set), false),
                sound(sounds.accent(set), true),
            ],
            hz: sounds.sample_rate().hz(),
            rest: Vec::new(),
            rest_start: 0,
            looked_until: 0,
            ringing: Vec::new(),
            click_level: None,
            first_gain: None,
            strange_until: 0,
            findings: Findings::default(),
        }
    }

    /// Takes the next part of the recording.
    pub fn listen(&mut self, recorded: &[f32]) {
        let new_from = self.end();
        self.rest.extend_from_slice(recorded);
        for index in 0..self.ringing.len() {
            self.take_out(self.ringing[index], new_from);
        }
        let end = self.end();
        let sounds = &self.sounds;
        self.ringing
            .retain(|click| click.start + sounds[click.sound].samples.len() as u64 > end);
        self.look();
        self.forget_what_is_done();
    }

    /// Where the first click was, once it has been found.
    pub fn first_click(&self) -> Option<u64> {
        self.findings.clicks.first().map(|click| click.at)
    }

    pub fn finish(mut self) -> Findings {
        // Clicks after this have not been taken out.
        self.note_leftover(self.looked_until.saturating_sub(self.rest_start) as usize);
        self.findings.length = self.end();
        self.findings
    }

    /// How many samples have been recorded.
    pub fn end(&self) -> u64 {
        self.rest_start + self.rest.len() as u64
    }

    fn samples_in(&self, ms: u32) -> u64 {
        u64::from(ms) * u64::from(self.hz) / 1_000
    }

    fn look(&mut self) {
        while let Some(loud) = self.next_loud_sample() {
            if let Some(click) = self.recognise(loud) {
                self.findings.clicks.push(FoundClick {
                    at: click.start,
                    accented: self.sounds[click.sound].accented,
                });
                let level = self.sounds[0].peak.min(self.sounds[1].peak) * click.gain;
                self.click_level.get_or_insert(level);
                self.first_gain.get_or_insert(click.gain);
                self.take_out(click, click.start);
                self.ringing.push(click);
                self.looked_until = click.start;
            } else {
                if loud >= self.strange_until {
                    self.findings.strange_sounds.push(loud);
                }
                self.strange_until = loud + self.samples_in(ONE_EVENT_MS);
                self.looked_until = loud + self.samples_in(EARLY_NOISE_MS);
            }
        }
    }

    /// `None` until enough of the recording has arrived to recognise a click there.
    fn next_loud_sample(&mut self) -> Option<u64> {
        let decide_before = self
            .end()
            .saturating_sub(self.samples_in(FIRST_CLICK_WITHIN_MS + RECOGNISED_BY_MS));
        if decide_before <= self.looked_until {
            return None;
        }
        let level = self
            .click_level
            .map_or(FIRST_SOUND_LEVEL, |level| level * LOUD);
        let from = (self.looked_until - self.rest_start) as usize;
        let to = (decide_before - self.rest_start) as usize;
        let loud = self.rest[from..to].iter().position(|s| s.abs() >= level);
        self.looked_until = loud.map_or(decide_before, |loud| self.looked_until + loud as u64);
        loud.map(|_| self.looked_until)
    }

    /// Finds which click this loud sample belongs to, and where that click starts.
    fn recognise(&self, loud: u64) -> Option<Ringing> {
        let latest = match self.click_level {
            Some(_) => EARLY_NOISE_MS,
            None => FIRST_CLICK_WITHIN_MS,
        };
        let after_last_click = self
            .findings
            .clicks
            .last()
            .map_or(0, |click| click.at + self.samples_in(EARLY_NOISE_MS));
        let from = loud
            .saturating_sub(self.samples_in(SLOW_ATTACK_MS))
            .max(after_last_click)
            .max(self.rest_start);
        let to = loud + self.samples_in(latest);
        (0..self.sounds.len())
            .filter_map(|sound| {
                let (start, fit) = self.best_place(sound, from, to)?;
                let click = Ringing {
                    start,
                    sound,
                    gain: fit.gain,
                };
                let volume = fit.gain / self.first_gain.unwrap_or(fit.gain);
                LIKELY_VOLUME
                    .contains(&volume)
                    .then_some((click, fit.quality))
            })
            .max_by(|(_, a), (_, b)| a.total_cmp(b))
            .map(|(click, _)| click)
    }

    fn best_place(&self, sound: usize, from: u64, to: u64) -> Option<(u64, Fit)> {
        let fits: Vec<Fit> = (from..=to).map(|at| self.fit(sound, at)).collect();
        let best = fits.iter().map(|fit| fit.quality).fold(0.0, f64::max);
        if best < GOOD_FIT {
            return None;
        }
        let quality = |index: usize| fits.get(index).map_or(0.0, |fit| fit.quality);
        let index = (0..fits.len()).find(|&index| {
            let before = index.checked_sub(1).map_or(0.0, quality);
            quality(index) >= best - EQUAL_FIT
                && quality(index) >= before
                && quality(index) >= quality(index + 1)
        })?;
        Some((from + index as u64, fits[index]))
    }

    /// How much the sound from this sample on looks like the start of a click.
    fn fit(&self, sound: usize, at: u64) -> Fit {
        let from = (at - self.rest_start) as usize;
        let click = self.sounds[sound].samples;
        let length = (self.samples_in(RECOGNISED_BY_MS) as usize).min(click.len());
        let (mut both, mut recorded, mut wanted) = (0.0, 0.0, 0.0);
        for (&r, &w) in self.rest[from..].iter().zip(&click[..length]) {
            let (r, w) = (f64::from(r), f64::from(w));
            both += r * w;
            recorded += r * r;
            wanted += w * w;
        }
        let quality = if recorded > 0.0 {
            both / (recorded * wanted).sqrt()
        } else {
            0.0
        };
        Fit {
            quality,
            gain: (both / wanted) as f32,
        }
    }

    /// Takes a click out of the sound from this sample on.
    fn take_out(&mut self, click: Ringing, from: u64) {
        let samples = self.sounds[click.sound].samples;
        let from = from.max(click.start);
        let skipped = ((from - click.start) as usize).min(samples.len());
        let rest = &mut self.rest[(from - self.rest_start) as usize..];
        for (rest, sample) in rest.iter_mut().zip(&samples[skipped..]) {
            *rest -= sample * click.gain;
        }
    }

    fn forget_what_is_done(&mut self) {
        let keep_from = self
            .looked_until
            .saturating_sub(self.samples_in(SLOW_ATTACK_MS));
        let done = keep_from.saturating_sub(self.rest_start) as usize;
        self.note_leftover(done);
        self.rest.drain(..done);
        self.rest_start += done as u64;
    }

    fn note_leftover(&mut self, length: usize) {
        if let Some(level) = self.click_level {
            let leftover = loudest(&self.rest[..length]) / level;
            self.findings.loudest_leftover = self.findings.loudest_leftover.max(leftover);
        }
    }
}

fn loudest(sound: &[f32]) -> f32 {
    sound.iter().fold(0.0, |peak, s| peak.max(s.abs()))
}
