# Before and after: the Qt app and the new engine

Measured on 2026-12-21 through an RME Babyface Pro at 48,000 Hz, on Windows 11. Each figure comes from one recording of 30 seconds, of what Windows sent to the speakers.

| | Limit | Qt app 4.0.1 | New engine |
|---|---|---|---|
| **Default, 130 BPM, quarter notes** | | [Fail](windows-default-130-quarters-qt.md) | [Pass](windows-default-130-quarters-new.md) |
| Worst gap | 0.1 ms | 0.059 ms | 0.018 ms |
| Normal clicks compared with accents | 0.1 ms | 0.018 ms early | 0.003 ms late |
| Drift in an hour, at the speed measured | none | 137.5 ms early | 0.4 ms early* |
| **Hihat, 130 BPM, quarter notes** | | [Fail](windows-hihat-130-quarters-qt.md) | [Pass](windows-hihat-130-quarters-new.md) |
| Worst gap | 0.1 ms | 4.518 ms | 0.018 ms |
| Normal clicks compared with accents | 0.1 ms | 4.441 ms late | 0.003 ms late |
| Drift in an hour, at the speed measured | none | 137.5 ms early | 0.4 ms early* |
| **Wooden 2, 97 BPM, triplets** | | [Fail](windows-wooden-2-97-triplets-qt.md) | [Pass](windows-wooden-2-97-triplets-new.md) |
| Worst gap | 0.1 ms | 2.540 ms | 0.019 ms |
| Normal clicks compared with accents | 0.1 ms | 2.481 ms late | 0.002 ms late |
| Drift in an hour, at the speed measured | none | 87.5 ms early | 0.9 ms late* |
| **Default, 173 BPM, 5:4 on every beat, every processor core busy** | | [Fail](windows-default-173-polyrhythm-busy-qt.md) | [Pass](windows-default-173-polyrhythm-busy-new.md) |
| Worst gap | 0.1 ms | 0.036 ms | 0.019 ms |
| Normal clicks compared with accents | 0.1 ms | 0.018 ms early | 0.003 ms late |
| Drift in an hour, at the speed measured | none | 84.7 ms early | 0.6 ms late* |

Neither app had dropouts, missing clicks or extra clicks in any of these recordings.

\* Not real drift. Each click is on the nearest whole sample, so the last one can be off by less than half a sample. Over 30 seconds, that looks like up to about 1 ms an hour. No click of the new engine was more than 0.5 samples from its exact position.

## What this shows

- **Drift:** the Qt app runs fast at these tempos, because it cuts each beat to whole samples. The new engine does not.
- **Uneven accents:** with Hihat and Wooden 2, the Qt app plays normal clicks later than accents. The new engine lines them up.
- **With Default, the Qt app is even from one click to the next.** Its fault there is the drift.

## Not tested

- Dropouts in longer recordings, of either app.
- The other seven sound sets of the Qt app, and changes while it plays.
- Sounds other than clicks in the Qt app. It converts the sound files in its own way, so its clicks cannot be compared closely enough. Perfectly placed clicks, converted by the Qt app's own audio library, gave the same leftovers.
- Any other sound card or sample rate.

## How the Qt app was measured

The app was built from `src/` in a separate copy with one change: another organisation name, so that it used its own data folder and not the owner's pieces. It ran with its window open, and `timing-check record` recorded it.
