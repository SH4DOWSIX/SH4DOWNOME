# Proof that timing-check finds errors

2026-12-21, engine 0.1.0 (5dd3009). Sound files of 130 BPM, quarter notes in 4/4, first beat accented, 48,000 Hz. Figures are for the Default sound set.

| Deliberate error | Worst gap | Drift | Reported problems | Measured correctly, all sound sets |
|---|---|---|---|---|
| None | -0.0176 ms (-0.8 samples) | -0.0032 ms (-0.2 samples) | none, a pass | yes |
| One click 1 sample late, which is allowed | +0.0240 ms (+1.2 samples) | -0.0032 ms (-0.2 samples) | none, a pass | yes |
| One click 4 samples late: gap allowed, position not | +0.0865 ms (+4.2 samples) | -0.0032 ms (-0.2 samples) | a click is more than 1 sample from its exact position | yes |
| One click 6 samples late | +0.1282 ms (+6.2 samples) | -0.0032 ms (-0.2 samples) | a gap is off by more than 0.1 ms; a click is more than 1 sample from its exact position | yes |
| Every normal click 2.5 ms late | -2.5176 ms (-120.8 samples) | -0.0032 ms (-0.2 samples) | a gap is off by more than 0.1 ms; accents and normal clicks are more than 0.1 ms apart; a click is more than 1 sample from its exact position | yes |
| Every beat cut to whole samples: 137 ms an hour fast | -0.0176 ms (-0.8 samples) | -0.6699 ms (-32.2 samples) | a click is more than 1 sample from its exact position | yes |
| A missing click | -0.0176 ms (-0.8 samples) | -0.0032 ms (-0.2 samples) | missing clicks: 1 | yes |
| An extra click | -0.0176 ms (-0.8 samples) | -0.0032 ms (-0.2 samples) | extra clicks: 1 | yes |
| A normal click instead of an accent | -0.0176 ms (-0.8 samples) | -0.0032 ms (-0.2 samples) | clicks with the wrong sound: 1 | yes |
| A dropout of 10 ms between two clicks | +10.0032 ms (+480.2 samples) | +9.9968 ms (+479.8 samples) | dropouts: 1; a gap is off by more than 0.1 ms; a click is more than 1 sample from its exact position | yes |
| 10 ms skipped between two clicks | -9.9968 ms (-479.8 samples) | -10.0032 ms (-480.2 samples) | a gap is off by more than 0.1 ms; a click is more than 1 sample from its exact position | yes |
| 10 ms of a click silenced | -0.0176 ms (-0.8 samples) | -0.0032 ms (-0.2 samples) | missing clicks: 1 | yes |
| A pop between two clicks | -0.0176 ms (-0.8 samples) | -0.0032 ms (-0.2 samples) | sounds that are not whole clicks: 1 | yes |
| Playback stops halfway | -0.0176 ms (-0.8 samples) | -0.0048 ms (-0.2 samples) | missing clicks: 20 | yes |
