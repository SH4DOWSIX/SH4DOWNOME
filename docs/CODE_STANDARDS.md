# Code standards

The goal is code that someone new can read, find their way around and change without breaking something else.

## Layout

```
engine/                     Rust workspace
  assets/sounds/            Click sounds
  crates/
    core/src/
      beats.rs              Exact lengths and positions
      error.rs              Why a value was rejected
      note.rs               Note values, dots, tuplets
      pattern.rs            Rhythms made of notes and rests
      meter.rs              Time signatures, compound time, accents
      polyrhythm.rs
      subdivision.rs        The built-in subdivisions
      bar.rs                One bar as a list of clicks
      bar_queue.rs          The playing bar, and the one waiting to replace it
      timeline.rs           Exact click positions across tempo changes
      practice.rs           Speed trainer steps and bar counting
      transport.rs          Start, stop, practice tools, changes while playing
    core/tests/             Exact timing, practice tools, and comparison with the Qt app
    audio/src/
      sounds.rs             The sound sets: loading and trimming
      wav.rs                Reading the sound files
      resample.rs           Matching the sound card's sample rate
      mixer.rs              The transport's notes to audio
      voices.rs             The clicks that can be heard right now
      fade.rs               Volume changes and the fade when stopping
      limiter.rs            Keeps overlapping clicks from distorting
      renderer.rs           The audio callback: follows commands, fills the buffer
      controls.rs           The other side: sends commands, receives events
      reports.rs            Tells the interface what is played, and when it is heard
      checkup.rs            Counts callbacks, how long they take, and dropouts
      queue.rs              Carries both between threads without waiting
      output.rs             The system's default sound device
      supervisor.rs         Moves to another device when one is lost or changed
      player.rs             All of it together, playing through the speakers
    audio/tests/            Rendered audio, changes while playing, changing device, audio thread safety and speed
    bridge/src/
      api.rs                Everything Dart can call. `cargo xtask bridge` turns it into Dart
      android.rs            What the app's Android code asks of the engine directly
      section.rs            Sections, practice tools and bars, as Dart knows them
      playback.rs           Looks after the player
      news.rs               Tells everyone who is watching about beats and the status
      beat_window.rs        Opens the Beat Window as a program of its own, and keeps it informed
      message.rs            What is said between the two, as lines of text
    timing-check/src/
      parse.rs              Rhythms and settings as typed on the command line
      recorder.rs           Records what Windows sends to the speakers
      finder.rs             Finds the clicks in recorded sound
      expected.rs           Where the clicks should be, worked out separately from the engine
      measure.rs            Compares the two, and holds the limits
      known_errors.rs       Recordings with deliberate errors, to prove the measuring
      report.rs             Writes and saves the reports
      computer.rs           The version measured, and keeping the computer busy
    timing-check/examples/  `cargo listen`, to judge the sounds by ear
    xtask/                  The command that runs every check, and builds releases
app/                        Flutter
  lib/
    main.dart               Where the app starts
    gallery.dart            Where `cargo xtask gallery` starts
    engine/                 The only Dart code that talks to the bridge
      generated/            Written by `cargo xtask bridge`. Never edit it
    data/                   Pieces, settings, import and export
    features/               One folder per screen: player, rhythm, pattern_editor,
                            pieces, section_range, practice, settings, beat_window,
                            gallery
    shared/                 Theme, controls, notation, dial
  fonts/                    Barlow Semi Condensed, and its licence
  test/                     Fast tests, some with the real engine, played silently
  integration_test/         The whole-app tests, with the real engine and files of their own
    images/                 What screens should look like
  windows/                  The Windows program around it. Also builds the engine
  android/                  The Android program around it. Also builds the engine, and plays
                            with the screen off
docs/
src/                        The old Qt app. Reference only
```

This is a starting point. Split or merge files when it makes the code clearer.

## Rules

**Boundaries**

- `core` knows nothing about audio, Flutter or files. `audio` depends on `core`. `bridge` only translates.
- Features do not import each other. Shared code goes in `shared/` or `data/`.
- Widgets draw state and send actions. Timing, saving and music rules live elsewhere.
- Each fact has one home. "Is this compound time?" is answered by one function. The Qt app answers it in several places, and they disagree.

**Readable code**

- Use the same musical words everywhere: piece, section, meter, beat, pattern, note, rest, tuplet, accent, click.
- Use types that prevent mistakes, such as `Tempo`, `Beats` and `SamplePosition`, rather than bare numbers.
- Name every constant and say its unit: `STOP_FADE_MS`, not `5`.
- A function does one thing. Past about 40 lines, look for a split. Past about 300 lines, do the same for a file.
- Comments explain why, not what. Public items in `core` have a short description, with an example where it helps.
- No commented-out code, no "patch" notes, no unused files. Git keeps the history.

**Simple code**

- Build what the plan needs now. No settings, layers or abstractions for things that might be wanted later.
- Prefer the standard library. Each new dependency needs a clear reason, active maintenance and a licence compatible with GPL-3.0.

**Errors**

- `core` never panics on bad input. Constructors reject invalid values with a clear error.
- Audio problems reach the user as a plain message and playback recovers if it can.
- Reading a damaged file never loses data. Keep the original and say what could not be read.

**Audio thread**

- No locks, memory allocation, file access, logging or panics.
- `unsafe` is forbidden in `core`. Anywhere else it needs a comment explaining why it is sound.

## Tools

| | Rust | Dart |
|---|---|---|
| Format | `cargo fmt` | `dart format` |
| Lint | `cargo clippy`, warnings are errors | `flutter analyze`, `flutter_lints` plus strict types |
| Test | `cargo test` | `flutter test` |
| State | | `riverpod`, one approach throughout |

One command runs all of these, from the top folder. GitHub runs the same command on every push, except for the speed of the audio callback. The whole-app tests are not part of it, because they open a window or need an emulator:

```
cargo xtask check
```

Eight more commands: `cargo xtask app` builds and opens the app, `cargo xtask phone` builds it for Android, installs it on the phone connected with adb and opens it, `cargo xtask phone speed` times the audio callback on that phone, as `check` does on this computer, `cargo xtask phone proof` has the app on the phone check its own sound while it plays with the screen off, `cargo xtask gallery` shows the buttons, notation, dials and other shared parts on their own, `cargo xtask whole-app` runs the whole-app tests on this computer, in a window of their own for a few seconds, and `cargo xtask whole-app emulator` on an Android emulator that is already running, `cargo xtask release` builds the Windows zip and the APK signed with the release key into `build/release`, as the README explains, and `cargo xtask bridge` writes the code between Dart and Rust again after a change to `api.rs` or `section.rs`.

Saved images of screens are compared on Windows. After a wanted change, run `flutter test --update-goldens` in `app/`, and look at the new images before committing them.

The Rust version and its Android targets are pinned in `rust-toolchain.toml`, and the Flutter version in `app/pubspec.yaml`. Android builds also need `cargo install cargo-ndk --locked`, and the SDK in `D:\Android\Sdk`. Gradle uses the NDK version Flutter asks for, and installs it there if it is missing. `.cargo/config.toml` says where Flutter and the SDK are: `D:\flutter` and `D:\Android\Sdk`, unless `FLUTTER_ROOT` and `ANDROID_HOME` say otherwise. `cargo xtask phone` uses the first phone that adb lists, or the one named in `ANDROID_SERIAL`.

## Working method

1. Pick one step from the plan.
2. Write the tests for the behaviour, then the code.
3. Run every check.
4. Re-read the change as if someone else wrote it, and simplify.
5. Update the docs if behaviour or a decision changed.

Keep each commit to one change, with a message that says what and why. `rebuild` must always build and pass its tests.
