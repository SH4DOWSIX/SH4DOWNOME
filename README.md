# SH4DOWNOME

A metronome for Windows and Android, built for structured practice: pieces made of sections, rhythms written as real sheet music, polyrhythms, a speed trainer, and a Beat Window for OBS.

Version 5 is a new app. Playback is a Rust engine that places every click within one audio sample of its exact time, and the interface is written in Flutter. It replaces the Qt app of versions 1 to 4, and reads its pieces and settings.

<p align="center">
  <a href="img/screens/main-wide.png"><img src="img/screens/main-wide.png" width="560" alt="The main screen in a wide window: sections on the left, the dial with the tempo on the right"></a>
</p>
<p align="center">
  <a href="img/screens/main.png"><img src="img/screens/main.png" width="160" alt="The main screen on a phone"></a>
  <a href="img/screens/rhythm.png"><img src="img/screens/rhythm.png" width="160" alt="Choosing a subdivision"></a>
  <a href="img/screens/pattern-editor.png"><img src="img/screens/pattern-editor.png" width="160" alt="The pattern editor, with the pattern written as sheet music"></a>
  <a href="img/screens/practice.png"><img src="img/screens/practice.png" width="160" alt="Timer, speed trainer and count-in"></a>
  <a href="img/screens/beat-window-score.png"><img src="img/screens/beat-window-score.png" width="160" alt="The Beat Window in the Score style"></a>
</p>

## What it does

- **Pieces and sections.** Each section keeps its own name, tempo, time signature, accents, subdivision or polyrhythm. Switch sections while playing, without a gap. Add a whole range of tempos at once for slow practice. Call them pieces, songs or presets.
- **Rhythm.** Simple and compound time, accents and silenced notes per beat, every common subdivision and tuplet, and polyrhythms from 2:2 to 16:16.
- **Pattern editor.** Write a rhythm of your own as sheet music, with beams, rests, dots and tuplets. Hear it while you write it.
- **Practice tools.** Tap tempo, count-in, a timer, and a speed trainer that raises the tempo every few bars. Each can be changed while playing.
- **Beat Window.** A large view of the beat in eight styles: Dial, Score, Classic, Pulse, Sweep, LCD, Stage and Polyrhythm. On Windows it can also open in a window of its own, always on top if you like, for OBS.
- **Sound.** Ten click sounds, volume, and visual sync to line the picture up with Bluetooth headphones.
- **Your data.** Export the pieces you choose to a file, and import them on another device. A newer version is announced in the app.

### Keyboard shortcuts (Windows)

| Key | What it does |
|---|---|
| `Space` | Start and stop |
| `Up` / `Down` | Choose the section above or below |
| `Ctrl+Up` / `Ctrl+Down` | Move the chosen section up or down |

Press the chosen section again to rename it.

## Install

Download the newest version from [Releases](../../releases).

### Windows

1. Download `SH4DOWNOME-<version>-Windows.zip`.
2. Unzip it anywhere, and run `sh4downome.exe` in the `SH4DOWNOME` folder.

Windows 10 or 11, 64-bit. Nothing else needs installing. Windows may warn that the app is from an unknown publisher: choose "More info", then "Run anyway".

### Android

1. Download `SH4DOWNOME-<version>-Android.apk` on the phone.
2. Open it, and allow installing apps from your browser or files app if asked.

Android 8 or later, on a 64-bit phone. The app installs beside the Qt app, so both can be kept while you try it.

Test builds before version 5.0.0 were signed differently. To move from one of those, export your pieces in Settings, uninstall the test build, install this one, and import them again.

## Coming from the Qt app

- **Windows:** the first time it opens, the new app reads the pieces and settings of the Qt app. It never changes the Qt app's files, so both can be used side by side.
- **Android:** in the Qt app, use Backup to save your pieces to a file. In the new app, open Settings, then Import pieces, and choose that file.

Most rhythms play as before. Two differences are deliberate:

- A 32nd-note triplet lasts its correct written length, a twelfth of a quarter-note beat. The Qt app plays it as a third of a beat.
- Rhythms in 6/8, 9/8 and 12/8 that the Qt app damaged, so that they played 1.5 times too fast, are repaired.

[docs/CURRENT_BEHAVIOUR.md](docs/CURRENT_BEHAVIOUR.md) lists the differences and why.

## Where your data is

| | Folder |
|---|---|
| Windows | `%APPDATA%\SH4DOWSIX\SH4DOWNOME` |
| Android | The app's own storage. Use Export pieces to make a copy |

`pieces.json` holds the pieces and custom patterns, and `settings.json` the settings. On Windows, the Qt app's `presets.json` and `settings.ini` are in the same folder and are only ever read.

## Build it yourself

| Part | Folder | Technology |
|---|---|---|
| Timing engine | `engine/` | Rust, with `cpal` for audio |
| App | `app/` | Flutter, linked to the engine with `flutter_rust_bridge` |
| Qt app, versions 1 to 4 | `src/` | Qt 6, kept for comparison |

You need:

- [Rust](https://rustup.rs). `rust-toolchain.toml` picks the version.
- Flutter 3.50.3, the version in `app/pubspec.yaml`.
- On Windows, Visual Studio with "Desktop development with C++".
- For Android: the Android SDK, Java 17, and `cargo install cargo-ndk --locked`.

`.cargo/config.toml` looks for Flutter in `D:\flutter` and the SDK in `D:\Android\Sdk`. Set `FLUTTER_ROOT` and `ANDROID_HOME` if yours are elsewhere. Then, from the top folder:

```
cargo xtask check     every check: format, lint, the engine's timing tests and the app's tests
cargo xtask app       build the Windows app and open it
cargo xtask           every other command
```

[docs/CODE_STANDARDS.md](docs/CODE_STANDARDS.md) explains how the code is laid out, and [docs/TESTING.md](docs/TESTING.md) how timing is measured.

### Releases

Pushing a tag such as `v5.0.0` runs every check on GitHub, builds the Windows zip and the signed APK, and makes a draft release with them. The tag has to match the version in `app/pubspec.yaml`. Write the notes, then publish it: as a full release, both the new app and the Qt app offer it as an update.

The APK is signed with the release key, which is never in this repository. GitHub has it in two secrets: `ANDROID_KEYSTORE`, the keystore in base64, and `ANDROID_KEYSTORE_PASSWORD`. `cargo xtask release` builds the same files on your own computer, into `build/release`, with the `key.properties` named by `SH4DOWNOME_SIGNING`, or else `%USERPROFILE%\.sh4downome-signing\key.properties`. Without the key, release builds are signed with the debug key and are only for testing.

### The old Qt app

`src/` holds the Qt app of version 4.0.1, unchanged, to compare its timing and behaviour with the new one. It needs Qt 6.11.1 with MinGW 64-bit, CMake 3.16 or newer, and Ninja:

```bash
cmake -S src -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=D:/Qt/6.11.1/mingw_64
cmake --build build
```

Replace `D:/Qt/6.11.1/mingw_64` with your own Qt path. The MinGW `bin` folder and the Ninja folder from `Qt/Tools` need to be on your `PATH`. Qt Creator is easiest for its Android build.

## Licence

[GNU General Public License v3.0](LICENSE).
