use sh4downome_core::{
    Accents, BarPlan, Practice, SamplePosition, SampleRate, Stroke, Tempo, Transport,
    TransportEvent,
};

use crate::fade::{StopFade, Volume, VolumeGlide};
use crate::limiter::Limiter;
use crate::sounds::{ClickSounds, SoundSet};
use crate::voices::Voices;

/// Plays a [`Transport`] as sound.
///
/// Runs on the audio thread. Nothing here allocates or frees memory once it is built.
///
/// Samples are mixed one at a time, so the sound is the same however many the sound card asks for.
#[derive(Debug)]
pub struct Mixer {
    transport: Transport,
    sounds: ClickSounds,
    sound_set: SoundSet,
    voices: Voices,
    volume: VolumeGlide,
    stop_fade: Option<StopFade>,
    limiter: Limiter,
    /// Playback that starts as soon as the last one has faded out.
    waiting: Option<Practice>,
    /// How many samples have been mixed.
    mixed: u64,
    /// Where the transport's sample 0 is, counted in mixed samples.
    began: u64,
}

/// One sample of the mixer's output, counted from the first one it ever made.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct OutputPosition(pub u64);

/// A transport event, and when it comes out of the mixer.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct MixerEvent {
    /// What happens.
    pub event: TransportEvent,
    /// The output sample where it happens. This can be slightly after the block being filled.
    pub heard_at: OutputPosition,
}

impl Mixer {
    /// A silent mixer, for the sample rate the sounds were loaded at.
    pub fn new(
        sounds: ClickSounds,
        sound_set: SoundSet,
        volume: Volume,
        bar: BarPlan,
        tempo: Tempo,
    ) -> Self {
        let sample_rate = sounds.sample_rate();
        Self {
            transport: Transport::new(sample_rate, bar, tempo),
            sounds,
            sound_set,
            voices: Voices::new(),
            volume: VolumeGlide::new(volume, sample_rate),
            stop_fade: None,
            limiter: Limiter::new(sample_rate),
            waiting: None,
            mixed: 0,
            began: 0,
        }
    }

    /// Starts from the first beat. If anything can still be heard, it fades out first.
    pub fn start(&mut self, practice: Practice) {
        self.stop();
        self.waiting = Some(practice);
    }

    /// Stops playback with a short fade.
    pub fn stop(&mut self) {
        self.waiting = None;
        self.transport.stop();
        self.fade_out();
    }

    /// Whether playback has started and not stopped.
    pub const fn is_playing(&self) -> bool {
        self.waiting.is_some() || self.transport.is_playing()
    }

    /// The sample rate the sounds were loaded for.
    pub const fn sample_rate(&self) -> SampleRate {
        self.sounds.sample_rate()
    }

    /// The first sample that has not been rendered yet.
    pub const fn position(&self) -> OutputPosition {
        OutputPosition(self.mixed)
    }

    /// See [`Transport::change_practice`]. Playback that waits to start gets these practice tools.
    pub fn change_practice(&mut self, practice: Practice) {
        match &mut self.waiting {
            Some(waiting) => *waiting = practice,
            None => {
                let now = SamplePosition(self.mixed - self.began);
                self.transport.change_practice(practice, now);
            }
        }
    }

    /// Changes the volume, also of clicks that can already be heard.
    pub fn change_volume(&mut self, volume: Volume) {
        self.volume.change(volume);
    }

    /// Changes the sound from the next click. Clicks that can already be heard finish as they are.
    pub fn change_sound(&mut self, sound_set: SoundSet) {
        self.sound_set = sound_set;
    }

    /// Changes the sound, and lets it be heard: while stopped, one accented click plays at once.
    /// While playing, the next click has it, and no click is added between.
    pub fn try_sound(&mut self, sound_set: SoundSet) {
        self.change_sound(sound_set);
        if !self.is_playing() && self.stop_fade.is_none() {
            self.voices.start(sound_set, true);
        }
    }

    /// See [`Transport::change_tempo`].
    pub fn change_tempo(&mut self, tempo: Tempo) {
        self.transport.change_tempo(tempo);
    }

    /// See [`Transport::change_accents`].
    pub fn change_accents(&mut self, accents: Accents) {
        self.transport.change_accents(accents);
    }

    /// See [`Transport::change_bar`].
    #[must_use = "dropping a bar frees memory, which the audio thread must not do"]
    pub fn change_bar(&mut self, bar: BarPlan) -> Option<BarPlan> {
        self.transport.change_bar(bar)
    }

    /// See [`Transport::change_section`].
    #[must_use = "dropping a bar frees memory, which the audio thread must not do"]
    pub fn change_section(&mut self, bar: BarPlan, tempo: Tempo) -> Option<BarPlan> {
        self.transport.change_section(bar, tempo)
    }

    /// Fills the whole block with mono sound, and reports each event on the way.
    pub fn render(&mut self, block: &mut [f32], mut report: impl FnMut(MixerEvent)) {
        let mut rest = block;
        loop {
            self.start_if_waiting();
            // Playback that is waiting starts in the middle of a block if the fade ends there.
            let length = self
                .stop_fade
                .as_ref()
                .map_or(rest.len(), |fade| fade.samples_left().min(rest.len()));
            let before = SamplePosition(self.mixed + length as u64 - self.began);
            let event = self.transport.next_event(before);

            let until_event = event.map_or(length, |event| {
                let sample = self.began + sample_of(event).0;
                (sample.saturating_sub(self.mixed) as usize).min(length)
            });
            let (now, later) = rest.split_at_mut(until_event);
            self.mix(now);
            rest = later;

            if let Some(event) = event {
                report(MixerEvent {
                    event,
                    heard_at: OutputPosition(self.mixed + self.limiter.delay() as u64),
                });
                self.play(event);
            } else if rest.is_empty() {
                return;
            }
        }
    }

    /// Carries on this much later without making any sound, and reports the events on the way.
    ///
    /// Clicks that would have started by then are not heard. The next one is on time.
    pub fn skip(&mut self, samples: u64, mut report: impl FnMut(MixerEvent)) {
        self.silence();
        self.start_if_waiting();
        let end = self.mixed.saturating_add(samples);
        let before = SamplePosition(end - self.began);
        while let Some(event) = self.transport.next_event(before) {
            let sample = self.began + sample_of(event).0;
            report(MixerEvent {
                event,
                heard_at: OutputPosition(sample + self.limiter.delay() as u64),
            });
        }
        self.mixed = end;
    }

    /// Carries on at the same moment, on a sound card with another sample rate.
    ///
    /// Allocates and frees memory, so it is not for the audio thread.
    pub fn move_to(&mut self, sounds: ClickSounds) {
        let (from, to) = (self.sample_rate(), sounds.sample_rate());
        let played = SamplePosition(self.mixed - self.began);
        self.transport.change_sample_rate(to);
        self.began = 0;
        self.mixed = played.at_other_rate(from, to).0;
        self.volume.change_sample_rate(to);
        self.limiter = Limiter::new(to);
        self.sounds = sounds;
        self.silence();
    }

    fn silence(&mut self) {
        self.voices.silence();
        self.stop_fade = None;
        self.limiter.reset();
        self.volume.arrive();
    }

    fn start_if_waiting(&mut self) {
        if self.stop_fade.is_none()
            && let Some(practice) = self.waiting.take()
        {
            self.transport.start(practice);
            self.began = self.mixed;
        }
    }

    fn play(&mut self, event: TransportEvent) {
        match event {
            TransportEvent::Note(note) => match note.stroke {
                Stroke::Accent => self.voices.start(self.sound_set, true),
                Stroke::Normal => self.voices.start(self.sound_set, false),
                Stroke::Rest => {}
            },
            TransportEvent::TimerSet(_) => {}
            TransportEvent::TimerEnded(_) => self.fade_out(),
        }
    }

    fn fade_out(&mut self) {
        if self.stop_fade.is_none() && !self.voices.is_silent() {
            self.stop_fade = Some(StopFade::new(self.sounds.sample_rate()));
        }
    }

    fn mix(&mut self, block: &mut [f32]) {
        for out in block.iter_mut() {
            let clicks = self.voices.next_sample(&self.sounds);
            let sound = clicks * self.volume.next_gain() * self.next_fade_gain();
            *out = self.limiter.process(sound);
        }
        self.mixed += block.len() as u64;
    }

    fn next_fade_gain(&mut self) -> f32 {
        let Some(fade) = &mut self.stop_fade else {
            return 1.0;
        };
        let gain = fade.next_gain();
        if fade.samples_left() == 0 {
            self.stop_fade = None;
            self.voices.silence();
        }
        gain
    }
}

const fn sample_of(event: TransportEvent) -> SamplePosition {
    match event {
        TransportEvent::Note(note) => note.sample,
        TransportEvent::TimerSet(sample) | TransportEvent::TimerEnded(sample) => sample,
    }
}
