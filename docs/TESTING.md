# Testing

Timing is measured, not judged by ear. The app is only called rock solid when these numbers say so.

## What "perfect" means here

| Measure | Target |
|---|---|
| Any click, compared with its exact position | Within 1 audio sample, about 0.02 ms |
| Drift after 8 hours | None. The last click meets the same 1-sample limit |
| Accent and normal clicks | Attacks line up within 0.1 ms |
| Dropouts in a one-hour run | 0 |
| Tempo or setting changed while playing | No gap, no double click, no restart |

Two things are outside any app's control:

- **The sound card's clock.** Every device runs very slightly fast or slow. Clicks stay perfectly even, but two devices left side by side for hours will slowly separate.
- **Speaker and Bluetooth delay.** It moves every click by the same amount, so the rhythm stays even. The visual sync setting lines up the display.

## 1. Timing calculations

Automatic, on every push. No sound card needed.

- Every whole BPM from 1 to 300, at 44.1, 48, 96 and 192 kHz: each click is within 1 sample of an independently calculated exact position.
- The same check at 8 simulated hours for a spread of tempos, including awkward ones such as 7, 97, 130 and 299 BPM.
- Every built-in subdivision, tuplet, polyrhythm preset and time signature, in simple and compound time.
- Thousands of random patterns, tempos and mid-play changes. Clicks are always in order, never missing, never doubled.
- Tempo change on every possible click position: the next gap is exactly the new length.
- Speed trainer, count-in and timer step at the exact bar or sample.
- Results compared with a saved list from the Qt app. Only the agreed differences are allowed.

## 2. Rendered audio

Automatic, on every push. The engine writes to memory instead of a sound card, and the test finds the clicks in the audio itself.

- Found attacks match the calculated positions for all ten sound sets.
- The output is identical whatever size of audio block the device asks for, from 1 to 8,192 samples, including sizes that keep changing.
- Accent and normal attacks line up. This would catch the late Hihat and Wooden 2 clicks in the current app.
- No distortion when clicks overlap at 300 BPM with 64th notes. No pop on stop.
- Every sound set is equally loud, and every accent 6 dB louder than its normal click, within 0.5 dB, measured as ITU-R BS.1770 does over the first 100 ms of each click. No sound reaches full scale.

## 3. Audio thread safety

Automatic, on every push.

- A test fails if the audio callback allocates or frees memory.
- The callback finishes in under a quarter of the time available, in the worst case measured at 300 BPM with the densest pattern. This one runs on a real computer, because shared GitHub machines are too uneven to time. `cargo xtask phone speed` runs the same test on the phone, optimised, with the same limit.
- Commands sent as fast as possible from another thread never block playback or get lost.

## 4. Real output

Run with `timing-check` on real devices at the end of phases 2 and 3, before each release, and after any change to the audio layer.

| Test | How | Pass |
|---|---|---|
| Windows digital recording | Record what Windows sends to the speakers and measure every gap | Every gap within 0.1 ms of the target, once the card's constant clock offset is removed |
| Android recording | Record the phone through a cable into the computer | Same limit |
| Busy computer | One hour with all processor cores loaded | No dropouts |
| Overnight | 8 hours at 130 BPM | No dropouts, no drift |
| Phone, screen off | One hour, unplugged from power, battery saver on and off | No dropouts, never stopped by Android |
| Interruptions | Plug and unplug headphones, change output device, sleep and wake, phone call | Recovers or stops cleanly. Never plays unevenly |
| Before and after | Same recording of the Qt app | Reported side by side |

First check the tool on a file with known, deliberate errors, so a pass can be trusted: `cargo timing-check prove`. The same errors are part of `cargo xtask check`.

`cargo timing-check` lists the commands. Keep everything else silent while it records, because it records all sound.

- **The card's clock offset** needs no correction in a digital recording. Clicks are counted in the card's own samples, so any drift that shows is the app's own.
- **A dropout** shows as every later click being late by the same amount.
- **Not measured:** clicks less than 3 ms apart, and full volume with overlapping clicks, where the limiter changes their shape. "Rendered audio" covers those.
- **Another app** can convert the sound files in its own way, as the Qt app does. Its clicks then have a slightly different shape, so sounds other than clicks are "not tested". At 48 kHz, the Drum clicks of the Qt app differ too much to be measured at all.

Each run saves a short report in `docs/timing-reports/`: device, app version, settings, worst gap, average gap, drift and dropouts. A result that was not measured is written as "not tested".

## 5. App

- **Logic tests:** sections, accents, tap tempo, pattern editing, undo, import and export.
- **Import tests:** current, older and damaged `presets.json` files. Nothing lost, original untouched.
- **Screen tests:** each screen in its narrow and wide size, with long names, large text and empty lists. Compared with saved images.
- **Whole-app tests:** on Windows and an Android emulator, build a piece, play it, edit it while playing, close, reopen, and check nothing changed. `cargo xtask whole-app` and `cargo xtask whole-app emulator` run them, with pieces and settings in a folder of their own, silently.
- **Accessibility:** works with keyboard only and with a screen reader. Text contrast is checked.

## 6. By hand, before each release

On Windows and on a real phone:

- [ ] Start, stop and change tempo by ruler, typing, buttons and tap
- [ ] Switch sections while playing
- [ ] Time signature, subdivision, polyrhythm and accents while playing
- [ ] Create, edit, save, reopen and delete a custom pattern
- [ ] Count-in, speed trainer and timer, alone and together
- [ ] Every sound set, volume from silent to full
- [ ] Beat Window: every style, always on top, captured in OBS
- [ ] Pieces: create, search, rename, duplicate name, delete
- [ ] Export some pieces, import them on the other device
- [ ] Upgrade from the Qt app with real pieces
- [ ] Every keyboard shortcut
- [ ] Watch the beat and listen for ten minutes: sound and visuals agree

## When something fails

Write a test that reproduces the fault, then fix it. Never loosen a limit to make a test pass without the owner agreeing.
