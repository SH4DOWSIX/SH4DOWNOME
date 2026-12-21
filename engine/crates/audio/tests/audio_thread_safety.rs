//! Fails if code meant for the audio thread allocates or frees memory.

use std::alloc::{GlobalAlloc, Layout, System};
use std::cell::Cell;
use std::num::{NonZeroU16, NonZeroU32};
use std::time::Instant;

use sh4downome_audio::{ClickSounds, Command, Controls, Mixer, SoundSet, Volume};
use sh4downome_core::{
    Accents, BarPlan, Polyrhythm, PolyrhythmSpan, Practice, Rhythm, SamplePosition, SampleRate,
    SpeedTrainer, Tempo, TimeSignature, Transport,
};

thread_local! {
    /// Counted for each thread, because tests run side by side.
    static MEMORY_CALLS: Cell<u32> = const { Cell::new(0) };
}

struct CountingAllocator;

#[global_allocator]
static ALLOCATOR: CountingAllocator = CountingAllocator;

fn count_call() {
    MEMORY_CALLS.set(MEMORY_CALLS.get() + 1);
}

// SAFETY: every call is passed unchanged to the system allocator. The counter is a plain number
// that needs no memory of its own, so counting never calls back into the allocator.
#[allow(unsafe_code)]
unsafe impl GlobalAlloc for CountingAllocator {
    unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
        count_call();
        // SAFETY: the caller keeps the promises `System` needs.
        unsafe { System.alloc(layout) }
    }

    unsafe fn dealloc(&self, pointer: *mut u8, layout: Layout) {
        count_call();
        // SAFETY: `pointer` came from `System`, through `alloc` or `realloc`.
        unsafe { System.dealloc(pointer, layout) }
    }

    unsafe fn realloc(&self, pointer: *mut u8, layout: Layout, new_size: usize) -> *mut u8 {
        count_call();
        // SAFETY: as for `dealloc`, and the caller gives a valid size.
        unsafe { System.realloc(pointer, layout, new_size) }
    }
}

/// How many times this allocates or frees memory.
fn memory_calls(work: impl FnOnce()) -> u32 {
    let before = MEMORY_CALLS.get();
    work();
    MEMORY_CALLS.get() - before
}

fn polyrhythm_bar(main: u8, secondary: u8) -> BarPlan {
    let ratio = Polyrhythm::new(main, secondary, PolyrhythmSpan::Beat).unwrap();
    let signature = TimeSignature::new(4, 4).unwrap();
    BarPlan::new(signature, &Rhythm::Polyrhythm(ratio), Accents::NONE).unwrap()
}

fn new_transport() -> Transport {
    let sample_rate = SampleRate::new(48_000).unwrap();
    Transport::new(sample_rate, polyrhythm_bar(7, 4), Tempo::new(120).unwrap())
}

fn all_tools() -> Practice {
    Practice {
        count_in: true,
        speed_trainer: Some(SpeedTrainer {
            bars_per_step: NonZeroU16::MIN,
            step_bpm: NonZeroU16::MIN,
            highest: Tempo::MAX,
        }),
        timer_seconds: NonZeroU32::new(60),
    }
}

#[test]
fn the_counter_notices_memory_being_allocated_and_freed() {
    let mut kept = None;
    assert_eq!(memory_calls(|| kept = Some(Box::new(1))), 1);
    assert_eq!(memory_calls(|| drop(kept)), 1);
}

#[test]
fn playing_with_every_practice_tool_leaves_memory_alone() {
    let mut transport = new_transport();
    let mut events = 0;
    let calls = memory_calls(|| {
        transport.start(all_tools());
        while transport.next_event(SamplePosition(u64::MAX)).is_some() {
            events += 1;
        }
        transport.start(all_tools());
        transport.stop();
    });
    assert_eq!(calls, 0);
    assert!(events > 500, "only {events} events");
}

#[test]
fn changes_while_playing_leave_memory_alone() {
    const CHANGES: usize = 200;
    // Bars are built, and freed, away from the audio thread.
    let mut waiting: Vec<BarPlan> = (0..CHANGES)
        .map(|index| polyrhythm_bar(1 + (index % 16) as u8, 3))
        .collect();
    let mut finished = Vec::with_capacity(CHANGES);
    let mut transport = new_transport();

    let calls = memory_calls(|| {
        transport.start(all_tools());
        for index in 0_u16.. {
            let Some(bar) = waiting.pop() else {
                break;
            };
            let bpm = Tempo::new(1 + index % 300).unwrap_or(Tempo::MAX);
            finished.extend(if index % 2 == 0 {
                transport.change_bar(bar)
            } else {
                transport.change_section(bar, bpm)
            });
            transport.change_tempo(bpm);
            transport.change_accents(Accents::NONE.with(1, true));
            // Some bars get to play, and some are replaced first.
            for _ in 0..index % 50 {
                transport.next_event(SamplePosition(u64::MAX));
            }
            if index % 40 == 39 {
                transport.stop();
                transport.start(all_tools());
            }
        }
    });
    assert_eq!(calls, 0);
    // The transport still holds the bar it is playing and one more.
    assert_eq!(finished.len(), CHANGES - 1);
}

#[test]
fn mixing_leaves_memory_alone_whatever_changes() {
    const CHANGES: usize = 200;
    let mut waiting: Vec<BarPlan> = (0..CHANGES).map(|_| polyrhythm_bar(16, 15)).collect();
    let mut finished = Vec::with_capacity(CHANGES);
    let sounds = ClickSounds::load(SampleRate::new(48_000).unwrap()).unwrap();
    let bar = polyrhythm_bar(16, 15);
    let mut mixer = Mixer::new(sounds, SoundSet::Wooden3, Volume::FULL, bar, Tempo::MAX);
    let mut block = [0.0; 512];
    let mut events = 0;

    let calls = memory_calls(|| {
        // The longest sound and the most clicks: as many as can ever overlap.
        mixer.start(all_tools());
        for _ in 0..500 {
            mixer.render(&mut block, |_| events += 1);
        }
        for index in 0_u16.. {
            let Some(bar) = waiting.pop() else {
                break;
            };
            finished.extend(if index % 2 == 0 {
                mixer.change_bar(bar)
            } else {
                mixer.change_section(bar, Tempo::MAX)
            });
            mixer.change_tempo(Tempo::new(200 + index % 100).unwrap_or(Tempo::MAX));
            mixer.change_accents(Accents::NONE.with(1, true));
            mixer.change_volume(Volume::from_percent((index % 101) as u8));
            mixer.change_sound(SoundSet::ALL[usize::from(index) % SoundSet::ALL.len()]);
            mixer.try_sound(SoundSet::ALL[usize::from(index + 3) % SoundSet::ALL.len()]);
            match index % 40 {
                20 => mixer.start(all_tools()),
                39 => mixer.stop(),
                0 => mixer.start(all_tools()),
                _ => {}
            }
            for _ in 0..5 {
                mixer.render(&mut block, |_| events += 1);
            }
        }
    });
    assert_eq!(calls, 0);
    assert_eq!(finished.len(), CHANGES - 1);
    assert!(events > 500, "only {events} events");
}

#[test]
fn the_callback_leaves_memory_alone_whatever_it_is_told() {
    const ROUNDS: u16 = 600;
    let sounds = ClickSounds::load(SampleRate::new(48_000).unwrap()).unwrap();
    let bar = polyrhythm_bar(16, 15);
    let mixer = Mixer::new(sounds, SoundSet::Wooden3, Volume::FULL, bar, Tempo::MAX);
    let (mut controls, mut renderer) = Controls::connect(mixer);
    let mut buffer = [0.0; 2 * 480];
    let mut calls = 0;
    controls.send(Command::Start(all_tools()));
    for index in 0..ROUNDS {
        // Sending may allocate, because it happens away from the audio thread.
        for turn in 0..3 {
            let bar = polyrhythm_bar(1 + ((index + turn) % 16) as u8, 15);
            controls.send(Command::ChangeBar(bar.clone()));
            controls.send(Command::ChangeSection(bar, Tempo::MAX));
        }
        controls.send(Command::ChangeTempo(Tempo::new(200 + index % 100).unwrap()));
        controls.send(Command::ChangeAccents(Accents::NONE.with(1, true)));
        controls.send(Command::ChangeVolume(Volume::from_percent(
            (index % 101) as u8,
        )));
        controls.send(Command::ChangeSound(
            SoundSet::ALL[usize::from(index) % SoundSet::ALL.len()],
        ));
        controls.send(Command::TrySound(
            SoundSet::ALL[usize::from(index + 3) % SoundSet::ALL.len()],
        ));
        match index % 40 {
            10 => controls.send(Command::ChangePractice(Practice {
                timer_seconds: NonZeroU32::new(u32::from(index)),
                ..all_tools()
            })),
            30 => controls.send(Command::ChangePractice(Practice::default())),
            20 | 0 => controls.send(Command::Start(all_tools())),
            39 => controls.send(Command::Stop),
            _ => {}
        }
        if index % 100 == 50 {
            // Opening another sound card happens on another thread too, but joining in does not.
            let hz = if index % 200 == 50 { 44_100 } else { 48_000 };
            renderer.move_to(SampleRate::new(hz).unwrap()).unwrap();
        }
        calls += memory_calls(|| {
            for _ in 0..5 {
                renderer.fill(&mut buffer, 2, Instant::now());
            }
        });
        // At first nobody listens, so the events run out of room.
        if index > ROUNDS / 2 {
            while controls.next_event().is_some() {}
        }
    }
    assert_eq!(calls, 0);
}
