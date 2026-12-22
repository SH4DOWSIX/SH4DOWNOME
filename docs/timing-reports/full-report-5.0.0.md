# Full timing report: version 5.0.0

The timing report that phase 6 asks for, before release. This copy is from 22 December 2026, before the release is tagged. It covers what could be run without the owner. What still needs the owner, the phone or a cable is listed under [Not tested yet](#not-tested-yet), with the commands to run.

It passes only when every row passes for the exact files being released. Run it again on the tagged build.

The Windows recordings below were made before the click sounds were levelled, later the same day. They are to be made again with the levelled sounds, once the owner has heard them.

## Automatic checks

`cargo xtask check` passes on this computer, on commit `c4508f2` with the changes of this report. That covers "Timing calculations", "Rendered audio" and "Audio thread safety" in [TESTING.md](../TESTING.md), and the deliberate errors of `cargo timing-check prove`, which are all found.

| Audio callback, worst case at 300 BPM with the densest pattern | Limit | Worst |
|---|---|---|
| Windows, 44.1 to 192 kHz, 2 and 10 ms blocks | 25% of its time | 2.8%, at 192 kHz in 2 ms blocks |
| Phone, `cargo xtask phone speed`, on 2026-12-22 | 25% of its time | 5.9% |

## Windows, recorded digitally

One minute each, of what Windows sent to the speakers, through an RME Babyface Pro at 48,000 Hz, on Windows 11, with `cargo timing-check play`. Every sound set is there, in simple and compound time, with polyrhythms across the bar and in each beat, a custom pattern, the fastest tempo, and every processor core busy. The tempos are chosen so that clicks fall between samples, except for Wooden at 120 BPM, where every eighth note is exactly 12,000 samples long.

| Recording | Worst gap | Worst position | Accents compared with normal clicks | Dropouts, missing, extra, wrong sound | Result |
|---|---|---|---|---|---|
| [Default, 130 BPM, quarters, 4/4](windows-5.0.0-default-130-quarters.md) | 0.018 ms | 0.5 samples | 0.003 ms | 0 | Pass |
| [Wooden, 120 BPM, eighths, 4/4](windows-5.0.0-wooden-120-eighths.md) | 0.000 ms | 0.0 samples | 0.000 ms | 0 | Pass |
| [Wooden 2, 97 BPM, triplets, 4/4](windows-5.0.0-wooden-2-97-triplets.md) | 0.019 ms | 0.5 samples | 0.002 ms | 0 | Pass |
| [Wooden 3, 140 BPM, sixteenths, 4/4](windows-5.0.0-wooden-3-140-sixteenths.md) | 0.018 ms | 0.4 samples | 0.003 ms | 0 | Pass |
| [Bongo, 97 BPM, quarters, 3/4](windows-5.0.0-bongo-97-quarters-3-4.md) | 0.015 ms | 0.5 samples | 0.006 ms | 0 | Pass |
| [Cowbell, 116 BPM, eighths, 6/8](windows-5.0.0-cowbell-116-eighths-6-8.md) | 0.018 ms | 0.5 samples | 0.003 ms | 0 | Pass |
| [Digital, 203 BPM, eighths, accents on 1 and 3](windows-5.0.0-digital-203-eighths.md) | 0.012 ms | 0.5 samples | 0.008 ms | 0 | Pass |
| [Drum, 77 BPM, sixteenths, 4/4](windows-5.0.0-drum-77-sixteenths.md) | 0.014 ms | 0.5 samples | 0.007 ms | 0 | Pass |
| [Hihat, 130 BPM, eighths, 4/4](windows-5.0.0-hihat-130-eighths.md) | 0.019 ms | 0.5 samples | 0.002 ms | 0 | Pass |
| [Metal, 61 BPM, 3:2 across the bar](windows-5.0.0-metal-61-polyrhythm-3-2-bar.md) | 0.017 ms | 0.5 samples | 0.005 ms | 0 | Pass |
| [Default, 173 BPM, 5:4 in each beat, every core busy](windows-5.0.0-default-173-polyrhythm-5-4-beat-busy.md) | 0.019 ms | 0.5 samples | 0.003 ms | 0 | Pass |
| [Default, 101 BPM, a custom pattern with a dot, a rest and triplets](windows-5.0.0-default-101-pattern.md) | 0.020 ms | 0.5 samples | 0.009 ms | 0 | Pass |
| [Wooden, 299 BPM, sixteenths, 12/8](windows-5.0.0-wooden-299-sixteenths-12-8.md) | 0.014 ms | 0.5 samples | 0.007 ms | 0 | Pass |

The limits are 0.1 ms for a gap and for accents compared with normal clicks, and 1 sample for a position. No click was more than half a sample from its exact time, which is the least that whole samples allow. The drift shown in each report is at most 1 ms an hour for the same reason, and is not real drift: the last click is on the nearest whole sample.

Each recording found no other loud sound and no interruption of the recording.

Earlier recordings: the app itself with the Beat Window open, [30 seconds](windows-app-130-quarters.md), and the [comparison with the Qt app](before-and-after.md).

## Android

| Test | Result |
|---|---|
| [Screen off](phone-screen-off.md), 10 minutes with battery saver off and 10 with it on, checked by the app itself | Pass. No dropouts, no callback over its limit, slowest callback 18.9% |
| Timestamps of the phone's own audio | Vary by 0.009 ms on average, at most about 1 ms |

## Not tested yet

| Test | Needs | How |
|---|---|---|
| The release itself: the program from the Windows zip, recorded while it plays | The tagged build, and the owner to press Start | `cargo timing-check record "SH4DOWNOME 5.0.0" default 130 quarters --save windows-5.0.0-release-app`, then start the app and play Default, 130 BPM, quarters in 4/4 |
| Busy computer, one hour | An hour of the computer with every core busy, and nothing else making a sound | `cargo timing-check play default 173 5:4/beat --busy --minutes 60 --save windows-5.0.0-busy-hour` |
| Overnight, 8 hours at 130 BPM | A night of the computer, and nothing else making a sound | `cargo timing-check play default 130 quarters --minutes 480 --save windows-5.0.0-8-hours` |
| Interruptions on Windows | The owner: headphones in and out, another output device, sleep and wake | By hand, while playing. It recovers on the beat or stops cleanly, and never plays unevenly |
| Interruptions on the phone | The owner and the phone: a call, another app playing, a notification sound, headphones in and out, Bluetooth off, Start during a call | By hand, while playing |
| Phone, screen off, one hour unplugged | The phone, and the cable or a longer proof | `cargo xtask phone proof` runs 10 minutes for each battery saver setting. An hour needs the cable recording, or the proof made longer |
| Android recording | A cable from the phone into the computer | `cargo timing-check record`, as for the release itself |
| How closely the picture follows the sound | Watching and listening for ten minutes | By hand, on Windows and the phone |
