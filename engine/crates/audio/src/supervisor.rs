use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc;
use std::thread::{self, Thread};
use std::time::{Duration, Instant};

use sh4downome_core::SampleRate;

use crate::checkup::Checkup;
use crate::controls::PlayerEvent;
use crate::output::OutputError;
use crate::renderer::Renderer;

/// Where sound can be played. Tests use one that needs no sound card.
pub trait Output {
    type Device: OutputDevice;

    /// The device to play on right now.
    fn find_device(&mut self) -> Result<Self::Device, OutputError>;
}

pub trait OutputDevice {
    /// Plays until it is dropped, and has let go of the renderer by then.
    type Stream;

    fn name(&self) -> String;
    fn sample_rate(&self) -> SampleRate;
    fn play(&self, renderer: LentRenderer, alarm: Alarm) -> Result<Self::Stream, OutputError>;
}

/// A renderer that goes back to the supervisor when the sound card lets go of it.
pub struct LentRenderer {
    /// Only empty while it is being given back.
    renderer: Option<Renderer>,
    home: mpsc::Sender<Renderer>,
    checkup: Checkup,
}

impl LentRenderer {
    /// See [`Renderer::checkup`]. The sound card reports its dropouts there.
    pub fn checkup(&self) -> Checkup {
        self.checkup.clone()
    }

    /// See [`Renderer::fill`].
    pub fn fill(&mut self, buffer: &mut [f32], channels: usize, heard_at: Instant) {
        if let Some(renderer) = &mut self.renderer {
            renderer.fill(buffer, channels, heard_at);
        }
    }
}

impl Drop for LentRenderer {
    fn drop(&mut self) {
        if let Some(renderer) = self.renderer.take() {
            // Fails only if the supervisor is gone, and then nobody needs it.
            let _ = self.home.send(renderer);
        }
    }
}

/// Tells the supervisor that the stream is of no more use. Never waits.
#[derive(Clone)]
pub struct Alarm {
    raised: Arc<AtomicBool>,
    supervisor: Thread,
}

impl Alarm {
    fn new() -> Self {
        Self {
            raised: Arc::default(),
            supervisor: thread::current(),
        }
    }

    pub fn raise(&self) {
        self.raised.store(true, Ordering::Release);
        self.supervisor.unpark();
    }

    fn is_raised(&self) -> bool {
        self.raised.load(Ordering::Acquire)
    }
}

/// Keeps the sound going: opens the sound card, and moves to another when it is lost or the system
/// chooses a different one. Has a thread of its own, because opening a sound card takes time.
pub struct Supervisor<O> {
    output: O,
    events: mpsc::Sender<PlayerEvent>,
    closing: Arc<AtomicBool>,
    last_problem: Option<OutputError>,
}

impl<O: Output> Supervisor<O> {
    /// Long enough for the fade to be heard before the sound card is closed.
    const LEAVE: Duration = Duration::from_millis(100);
    const RETRY_EVERY: Duration = Duration::from_millis(500);
    /// Some sound cards may stop asking for sound without reporting a problem.
    const STALLED_AFTER: Duration = Duration::from_secs(3);
    /// How far ahead events are reported while there is no sound card.
    const SILENT_AHEAD: Duration = Duration::from_millis(60);
    const SILENT_STEP: Duration = Duration::from_millis(20);

    pub const fn new(
        output: O,
        events: mpsc::Sender<PlayerEvent>,
        closing: Arc<AtomicBool>,
    ) -> Self {
        Self {
            output,
            events,
            closing,
            last_problem: None,
        }
    }

    /// Runs until `closing` is set and the thread is unparked.
    pub fn run(mut self, mut renderer: Renderer) {
        let (home, returned) = mpsc::channel();
        while !self.is_closing() {
            let link = renderer.link();
            let alarm = Alarm::new();
            let opened = self.open(renderer, &home, &alarm).map(|stream| {
                self.wait_until_useless(&alarm, || link.fills.load(Ordering::Relaxed));
                link.leaving.store(true, Ordering::Relaxed);
                thread::sleep(Self::LEAVE);
                drop(stream);
            });
            // Whether it was played or refused, the renderer has been let go of by now.
            let Ok(back) = returned.recv() else {
                return;
            };
            renderer = back;
            if let Err(problem) = opened {
                self.report(problem);
                self.play_silently(&mut renderer);
            }
        }
    }

    fn open(
        &mut self,
        renderer: Renderer,
        home: &mpsc::Sender<Renderer>,
        alarm: &Alarm,
    ) -> Result<<O::Device as OutputDevice>::Stream, OutputError> {
        let mut lent = LentRenderer {
            checkup: renderer.checkup(),
            renderer: Some(renderer),
            home: home.clone(),
        };
        let device = self.output.find_device()?;
        if let Some(renderer) = &mut lent.renderer {
            renderer.move_to(device.sample_rate())?;
        }
        let stream = device.play(lent, alarm.clone())?;
        self.last_problem = None;
        let device = device.name();
        let _ = self.events.send(PlayerEvent::PlayingOn { device });
        Ok(stream)
    }

    fn wait_until_useless(&self, alarm: &Alarm, fills: impl Fn() -> u32) {
        let mut last_fill = (fills(), Instant::now());
        while !self.is_closing()
            && !alarm.is_raised()
            && last_fill.1.elapsed() < Self::STALLED_AFTER
        {
            thread::park_timeout(Self::RETRY_EVERY);
            let now = fills();
            if now != last_fill.0 {
                last_fill = (now, Instant::now());
            }
        }
    }

    /// Keeps the beat, so that it can be seen, and heard in time once there is sound again.
    fn play_silently(&self, renderer: &mut Renderer) {
        let begins = Instant::now();
        while begins.elapsed() < Self::RETRY_EVERY && !self.is_closing() {
            renderer.play_silently(Instant::now() + Self::SILENT_AHEAD);
            thread::park_timeout(Self::SILENT_STEP);
        }
    }

    /// Reports each problem once, however often opening is tried again.
    fn report(&mut self, problem: OutputError) {
        if self.last_problem.as_ref() != Some(&problem) {
            let _ = self.events.send(PlayerEvent::NoSound(problem.clone()));
            self.last_problem = Some(problem);
        }
    }

    fn is_closing(&self) -> bool {
        self.closing.load(Ordering::Acquire)
    }
}

#[cfg(test)]
mod tests;
