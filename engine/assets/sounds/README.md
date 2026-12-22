# Click sounds

Each sound set has a normal click, `name.wav`, and an accent, `name_accent.wav`. Mono, 16-bit, 44,100 Hz. The engine trims the silence before the attack and converts them to the sound card's rate, but never changes how loud they are.

## Every sound is levelled

All sets are equally loud, and every accent is 6 dB louder than its normal click. The owner listened to them on 22 December 2026 and is happy with them.

| | Loudness |
|---|---|
| Normal click | -26.5 dB |
| Accent | -20.5 dB |

Loudness is measured as ITU-R BS.1770 does, through its K-weighting filter, over the first 100 ms from the attack, where the engine starts each sound: the first sample that reaches 10% of the peak. No sound may peak above -1 dB of full scale.

## Adding a sound set

A new set gets the same treatment before it is added:

1. Measure the K-weighted loudness of both files, as above.
2. Multiply every sample of the normal click so that it is at -26.5 dB, and of the accent so that it is at -20.5 dB.
3. Check that neither now peaks above -1 dB. If one does, the sound is too peaky for these levels: ask the owner, because levelling everything lower makes every set quieter.
4. Add it to `SoundSet` in `crates/audio/src/sounds.rs`.

`crates/audio/tests/loudness.rs` measures every set in `SoundSet::ALL` in this way, so `cargo xtask check` fails if a new set is not levelled.
