# SH4DOWNOME rebuild plan

Rebuild the app with a Rust playback engine and a Flutter interface. Windows and Android ship first.

Priorities, in order:

1. Playback with rock solid timing: no drift, no stutter, no unexpected restarts.
2. Code that is easy to read and easy to change.
3. One cohesive interface across phone, desktop and the Beat Window.
4. Every current feature kept, and existing pieces carried over.

| Document | What it covers |
|---|---|
| This plan | What gets built, in what order, and when each phase is finished |
| [CODE_STANDARDS.md](CODE_STANDARDS.md) | How the code is organised and written |
| [TESTING.md](TESTING.md) | How the app and its timing are proven to work |
| [CURRENT_BEHAVIOUR.md](CURRENT_BEHAVIOUR.md) | What the Qt app does today, including its bugs |
| [design/](design/) | The approved screens, as images and as source |

The clickable designs are at https://claude.ai/artifact/51AcynKj8kYPUxnchKzyue (private to the owner).

## Status

| Phase | State |
|---|---|
| 0. Project setup | Done. `cargo xtask check` passes on GitHub too, since the first push on 22 December 2026. The click sounds may be shipped, as the owner decided |
| 1. Timing engine | Done. All "Timing calculations" checks pass on this computer |
| 2. Real audio | Done, except for tests the owner moved to phase 6. The owner has listened and thinks the sounds are fine. All "Rendered audio" and "Audio thread safety" checks pass on this computer. Of "Real output", 30-second digital recordings pass, also with every processor core busy, and the [comparison with the Qt app](timing-reports/before-and-after.md) is done. Not tested, moved to phase 6: one hour on a busy computer, 8 hours at 130 BPM, and the interruptions with real devices (headphones, another output device, sleep and wake) |
| 3. Prove the risky parts | Windows parts built. The bare app plays, and a [30-second recording](timing-reports/windows-app-130-quarters.md) of it passes. The Beat Window in its own window is a separate program, which the owner confirmed. Capture in OBS: not tested. Android parts: steps 1 to 5 are done. The app builds for the phone and the emulator, with the engine, and `cargo xtask phone` installs it on the phone. There the engine loads, and the owner found Start, Stop, tempo and saving working, with sound. On the phone, `cargo xtask phone speed` passes: the worst callback took 5.9% of its time, against the limit of 25%. AAudio gives the app a fast track, at 48 kHz, with 53 ms from writing a click to hearing it, and no underruns. It took the "Legacy" path, although the phone allows MMAP. The phone's own timestamps vary by 0.009 ms on average and at most about 1 ms, so `cpal` stays and `oboe` is not needed. On the phone, the owner found playback going on with the screen off and after back, the notification asking for permission once, naming the piece and section and following a new section, its Stop button working, and swiping the app away stopping playback. The app fills the whole screen there, clear of the rounded corners. On its side, it has the wide layout, which the owner found good on the phone. Not tested: how exactly the time each beat is heard matches the sound, which needs the cable, the emulator, and the Android build on GitHub. Step 6 is built: audio focus, calls, other apps, and headphones or Bluetooth that are gone. Its tests pass on this computer. Not tried on the phone yet, which the owner does later: a call, another app playing, a notification sound, headphones in and out, Bluetooth off, and Start during a call. Step 7 is done, as the check that stands in for the recording until there is a cable: with `cargo xtask phone proof`, the app played [10 minutes with the screen off](timing-reports/phone-screen-off.md) with battery saver off and 10 with it on, with no dropouts, no callback over its limit and no sound missing. The slowest callback took 18.9% of its time, against 25%. Not tested yet: the cable recording and the one-hour run with the screen off, which come with the cable, at the latest in phase 6. Phases 4 and 5 on Android have begun, as their rows say. The owner does the by-hand checklist on the phone once the app is nearly done, and the emulator tests stand in until then |
| 4. Main screens | Done on Windows. The main screen in both layouts and the Beat Window, inside the app and in its own window, match the designs, and saved images guard them. Of a section, the tempo and polyrhythm on and off can be edited there. The rhythm screens were added in phase 5. How closely the picture follows the sound: not tested. On Android, tested on this computer: every screen fits upright and on its side, what is typed stays above the keyboard, and back does what X does. The Beat Window opens inside the app only, and Settings has no rows for Windows. The whole-app test passes on an Android 16 emulator, in four runs out of four: a new piece with a second section, tempo, 3/4 and eighth triplets is played, its tempo and section are changed while playing without a restart, and after closing and opening again the pieces, the settings and what plays are the same. On Windows, `cargo xtask whole-app` passes it too. Not tried on the phone yet |
| 5. Remaining features | Every feature built on Windows: saving pieces, importing those of the Qt app, Pieces, naming sections, the rhythm tabs, the pattern editor, adding a section range, timer and speed, settings, export and import, the Beat Window styles and keyboard shortcuts. Check for updates was added in phase 6. By hand on Windows so far: the whole checklist of [TESTING.md](TESTING.md) that can be done before release, with the faults found there fixed. Not tested yet: capture in OBS, ten minutes of watching and listening, and export to another device. On Android, export uses Android's own "save to" screen, and import offers every file. A backup in the Qt app's format, made from a copy of the owner's pieces, imports in full: 53 pieces, 627 sections and 10 patterns, the same as from `presets.json`. Not tried on the phone yet: export, and import of a backup made by the Qt app there |
| 6. Release | Done. [5.0.2](https://github.com/SH4DOWSIX/SH4DOWNOME/releases/tag/v5.0.2) is the full release, made from the third beta with the same files on 22 December 2026, when the owner decided the app was ready. Both the new app and the Qt app offer it as an update. The betas before it were 5.0.0, 5.0.1, with time signatures as music theory has them, and 5.0.2, which shows the note the tempo counts, all published that day as pre-releases. GitHub built each from its tag, after every check, and its APK is signed with the release key. Check for updates, `cargo xtask release`, the release workflow and the README are done. The Qt app moved to the `qt` branch, and `rebuild` was merged into `main`, so the website shows the new app. The click sounds are levelled, and the owner has heard them. The [full timing report](timing-reports/full-report-5.0.0.md) has what can be run without the owner: every check, and 13 one-minute recordings on Windows, of every sound set, which all pass. Not tested before the release, as the owner chose: what the full timing report lists for the owner (the release program recorded, one hour busy and 8 hours on Windows, the interruptions, and the phone), the zip on a computer without the Visual C++ Redistributable, and the APK on the phone |

Update this table as work finishes. Work happens on the `rebuild` branch.

The owner wants every feature working in the new look first, and does the long-term and real device tests after that. Do not ask for them before phase 6.

Everything stays local until the app is finished and working. Do not push before the owner says so. Until then, `cargo xtask check` on this computer is the check that counts.

## The old code

The Qt code is replaced, not tidied up. Cleaning code that is about to be removed would only delay the new app.

- It is on the `qt` branch, in `src/`, unchanged and buildable, as the reference for behaviour and for side-by-side timing tests.
- Nothing is translated line by line. New code is written from [CURRENT_BEHAVIOUR.md](CURRENT_BEHAVIOUR.md).
- At release, on 22 December 2026, the Qt code moved to the `qt` branch and left this one.

## How it fits together

| Part | Technology | Job |
|---|---|---|
| `engine/crates/core` | Rust, no audio or interface dependencies | Works out where every click goes. Fully testable without a sound card |
| `engine/crates/audio` | Rust, `cpal` | Fills the sound card's buffer, mixes clicks, handles device changes |
| `engine/crates/bridge` | Rust, `flutter_rust_bridge` | Commands in, beats and status out. Passes them on to the Beat Window. No music logic |
| `engine/crates/timing-check` | Rust, command line | Plays patterns, records the output and measures the timing |
| `app/` | Flutter | All screens, pieces and settings |

Dart never triggers a click. It sends commands and draws what the engine reports.

### Playback rules

- The audio thread never locks, allocates or frees memory, reads files or logs. Commands and events use fixed-size lock-free queues.
- Click positions are calculated as exact fractions from the last tempo change, never by adding up rounded beat lengths. Rounding can then never build up.
- Every click sound is trimmed so its attack starts at the click position. The current sound files start with different amounts of silence.
- Tempo, accent, volume and sound changes apply without stopping. Tempo and accents apply at the next note or rest. Time signature, subdivision, polyrhythm and section changes apply at the next bar, or the next time a custom pattern starts. Tempo and accent changes made after choosing another section belong to that section.
- The speed trainer, count-in and practice timer run inside the engine, so they stay exact with the screen off.
- Stop and device changes use a short fade, so there is no pop. A device that is unplugged is gone at once, so there the sound just ends.
- When the sound device changes, the beat carries on in time: clicks are silent for a moment, then return on the beat. Without any device it carries on silently. After a gap of more than 10 seconds, as when the computer sleeps, playback stops.
- Overlapping clicks go through a limiter, so they cannot distort.
- All click sounds are decoded and converted to the device's sample rate before playback starts.
- Each beat event carries the time it should be heard. The interface uses that, plus the user's visual sync setting, to draw the beat.

## Phase 0: project setup

1. Create the Rust workspace in `engine/` with empty `core`, `audio` and `timing-check` crates. The `bridge` crate and `app/` come in phase 3.
2. Set up formatting and lint rules, and one command that runs every check.
3. Run those checks on GitHub for every push.
4. Copy the 20 click sounds into `engine/assets/sounds/`, renamed to match the sound set names. Ask the owner where the sounds came from and confirm they can be redistributed.

**Done when** the check command passes on this computer and on GitHub.

## Phase 1: timing engine

Everything in `core`. Each step is written with its tests before the next one starts.

1. **Note lengths and patterns:** note values, dots, tuplets and rests as exact fractions of a beat.
2. **Meter:** time signatures, including compound time, and accents.
3. **Bar plan:** turn meter, subdivision, custom pattern or polyrhythm into a list of clicks at exact positions.
4. **Timeline:** turn bar plans and tempo into sample positions, with tempo changes that never accumulate error.
5. **Transport:** start, stop, count-in, speed trainer and practice timer.
6. **Live changes:** apply each kind of change at the right moment without restarting.

**Done when** all "Timing calculations" checks in [TESTING.md](TESTING.md) pass, and every built-in pattern matches the Qt app except for the differences listed in [CURRENT_BEHAVIOUR.md](CURRENT_BEHAVIOUR.md).

## Phase 2: real audio

1. Load, trim and resample the click sounds.
2. Mix clicks into the output, with fades and the limiter. Test this without a sound card first.
3. Play through the sound card, using lock-free queues for commands and events.
4. Recover when headphones are plugged in or removed, or the default device changes.
5. Build `timing-check`: play any pattern, record the output, report the timing.
6. Measure the Qt app the same way, for a before and after comparison.

**Done when** the "Rendered audio", "Audio thread safety" and Windows "Real output" checks pass, except for the long recordings and real device tests that moved to phase 6, and the owner has listened to it and is happy.

## Phase 3: prove the risky parts

The owner chose Windows first, to have a usable app sooner. The order is:

1. Install Flutter in `D:\flutter`, and build a bare Windows app with Start, Stop and tempo.
2. Prove the Beat Window.
3. Phases 4 and 5 on Windows.
4. Install the Rust Android targets, and prove the two Android parts below. Then finish phases 4 and 5 on Android.

- **Beat Window in its own window:** open a second window on Windows, capture it in OBS, keep it on top. Two Flutter windows in one program proved unreliable: the app crashed within two openings, because both windows draw through the same graphics device. Flutter's own support for more windows is not ready for use either. So the fallback is used: the Beat Window is the same `sh4downome.exe`, started a second time with `--beat-window`. The main app sends it the beats and the status through a pipe. Whatever happens to it, the sound carries on.
- **Android background play:** keep playing with the screen off, using a media playback foreground service with a notification. Handle calls, audio focus and unplugged headphones.
- **Audio on a real phone:** if `cpal` performs badly, swap the output layer for `oboe` or miniaudio. `core` does not change.

### The Android parts, step by step

The phone is the owner's OnePlus CPH2747, on Android 17. Each step is finished, with its tests, before the next.

1. **Tools.** Add the Rust targets `aarch64-linux-android`, for the phone, and `x86_64-linux-android`, for the emulator, and `cargo-ndk`. The NDK and SDK are already in `D:\Android\Sdk`. The owner accepts the SDK licences with `flutter doctor --android-licenses`.
2. **The Android program.** Add `app/android` as package `io.github.sh4dowsix.sh4downome`, from Android 8 (API 26), the first with AAudio. Gradle builds the engine with `cargo-ndk`, always optimised, as the Windows build does. `cargo xtask check` also runs Clippy for Android, and builds the Android app, and with it the engine. A new `cargo xtask phone` builds the app, installs it on the phone and opens it. The app is built for the phone and the emulator only, as the engine is, and uses the NDK that Flutter asks for.
3. **The bare app on the phone.** The engine is given the app's Java VM and context when it loads, as `cpal` needs them. Pieces and settings are kept in the app's own folder, where Windows uses `APPDATA`. Start, Stop and tempo work, with sound.
4. **Audio on the phone.** Run the audio callback's speed test on the phone, with the same limit of a quarter of the time available. Ask AAudio for low latency, and take the time each beat is heard from its timestamps, as on Windows. If `cpal` falls short, swap the output layer for `oboe`. `core` does not change.
5. **Playing in the background.** A foreground service of the media playback kind runs from Start to Stop, with a notification that names the piece and section and has a Stop button. It asks for permission to show notifications the first time playback starts.
6. **Interruptions.** Playback asks for audio focus. A phone call, or another app taking the focus, stops playback, which does not start again by itself. Unplugged headphones, or Bluetooth that drops, stop it too. A new output, such as headphones plugged in, carries on in time, as on Windows.
7. **Proof on the phone.** Until there is a cable to record the phone, the app checks itself: over 10 minutes with the screen off, with battery saver on and off, it counts dropouts from AAudio and times every callback. No dropouts, and every callback within its limit. The cable recording and the one-hour run with the screen off come when there is a cable, and at the latest in phase 6, as on Windows.

Then phases 4 and 5 on Android:

- Every screen on the phone, in the narrow layout upright and the wide one on its side, around the camera cut-out and the gesture bar. The back gesture does what X does.
- The Beat Window opens inside the app only. Settings has neither "Open in its own window" nor Keyboard.
- Export uses Android's own "save to" screen, through a small piece of Android code, because `file_selector` cannot ask where to save. Import uses `file_selector`.
- Pieces of the Qt app come over through its Backup, then Import. Tested with a copy of a backup of the owner's real pieces, never the pieces themselves.
- The whole-app tests of [TESTING.md](TESTING.md) on an emulator, and the by-hand checklist on the phone.

**Done when** the Android "Real output" checks pass, including with the screen off, and the Beat Window approach is chosen. Until there is a cable, the check in step 7 stands in for the recording, and the status says so.

## Phase 4: main screens

The chosen design is the Dial. One bar is one turn of the dial.

- **Outer ring:** beats. Accented beats are thicker, the current beat is in the accent colour.
- **Ticks:** notes, placed at their true time in the bar. Accents are longer, rests are small circles. This works for uneven and very long custom patterns.
- **Polyrhythm:** replaces the ticks with filled dots (main) and open rings (secondary).
- **Ruler:** drag to change tempo. Tap the number to type one.

Steps:

1. **Shared parts:** colours, type, buttons, steppers, sheets, music notation and the dial. Each is viewable on its own in a gallery screen.
2. **Main screen** in its narrow and wide layouts.
3. **Beat Window** in the Dial style, inside the app and in its own window.

**Done when** a section can be selected, edited and played on both layouts, with visuals matching the sound.

## Phase 5: remaining features

One feature at a time, each finished with its tests before the next.

| Current view | New screen | Design |
|---|---|---|
| Main window | Main, plus a two-column wide window (built in phase 4) | `Dial`, `DialWide`, `DialCases` |
| Beat Window styles | All six kept, plus Dial and Score | `DialBeat`, `DialStyles` |
| Time signature sheet | Rhythm, first tab | `DialTime` |
| Subdivision sheet | Rhythm, second tab | `DialSubdivision` |
| Polyrhythm sheet | Rhythm, third tab | `DialPoly` |
| Custom subdivision editor | Pattern editor | `DialEditor` |
| Piece picker, rename, delete | Pieces, with search | `DialPieces` |
| Bulk add | Add section range | `DialRange` |
| Timer, speed trainer, count-in | On and off from Main, values in Timer and speed | `DialPractice` |
| Settings, colour picker, updates | Settings | `DialSettings` |
| Backup and restore | Export pieces, Import pieces | `DialExport` |

**Pattern editor:** the pattern is written as sheet music, with proper beams, rests, dots, tuplet numbers, barlines and beat counts. Choose a note value, set rest, dotted, accent or tuplet, then tap Add, and the notation redraws. Tap a note in the pattern to change it, remove it or insert another after it; changes show straight away. Common rhythms can be added in one tap.

The screens that the designs leave out are drawn in `design/drafts/`: name entry, duplicate name and delete confirmations, import list, the other pattern lists, sound list, custom colour, and the wording for pieces. The owner has approved them.

Also to carry over: tap tempo, tempo markings, volume, all ten sound sets, custom accent colours, Piece/Song/Preset wording, keyboard shortcuts, duplicate name handling, and choosing which pieces to export or import.

### Existing data

- Read the current `presets.json` format, including custom patterns, and import it on first run.
- Never change the original file. The new app saves to its own file, with a version number for future changes.
- Test with copies of real files from the current version. Never commit anyone's personal pieces.

**Done when** every row above works on Windows and Android, and the by-hand checklist in [TESTING.md](TESTING.md) passes.

## Phase 6: release

- Windows installer or zip, and a properly signed Android release build. Current APKs are debug builds. Anyone using one must export their pieces and uninstall it before installing a build signed with a different key.
- Run the full timing report on both platforms. This includes what was moved here from phase 2: the one-hour busy and 8-hour recordings on Windows, and the interruptions with real devices.
- Beta alongside the Qt version, then replace it.
- Update the README, website and screenshots.

**Done when** the beta has run without a playback fault being reported, and the full timing report passes for the exact files being released.

## Risks

| Risk | Response |
|---|---|
| Second window is unreliable in Flutter | Confirmed in phase 3. The Beat Window in its own window is a separate program |
| Android audio varies by device | Test on real phones early. The output layer can be swapped |
| Bluetooth delay | Clicks stay even. Visual sync setting lines up the display |
| Imported pieces sound different | Compare old and new engines pattern by pattern |

## Decisions

**Made**

- Rust engine, Flutter interface, Dial design, sheet-music pattern editor.
- A 32nd-note triplet lasts its correct written length, a twelfth of a quarter-note beat. The Qt app plays it as a third of a beat, so imported patterns that use it will play differently.
- A custom pattern counts bars in whatever it lines up with. If it fits the bar evenly, because whole passes fill a bar or a pass is a whole number of bars, real bars are counted. Otherwise one pass is one bar, so the count only changes when the pattern starts again, as the dial starts a new turn. The speed trainer counts in the same way, so a step always comes with "Bar 1". The Stop button groups those counts by the time signature's top number and calls them bars, as it does real bars. The owner chose this when a short pattern in 32/4 changed bar in the middle of a pass.
- The Beat Window opens inside the app, from the button at the bottom right, on Windows and Android. On Windows, a switch in Settings also opens it in its own window. The two are independent, and can be open together.
- In its own window, the Beat Window stays a separate program. It has no Tap, Start and close row, so that it is clean for OBS.
- Pieces are saved in `pieces.json`, in the folder of the Qt app. The first time, the pieces are read from `presets.json`, which is never changed. Rhythms in 6/8, 9/8 and 12/8 that the Qt app damaged are repaired. [CURRENT_BEHAVIOUR.md](CURRENT_BEHAVIOUR.md) explains how that is known.
- In 6/8 and other compound time, duplets and quadruplets are written as eighth notes, as is usual. The Qt app shows a duplet as quarter notes and a quadruplet as 16ths. They sound the same.
- The unused pendulum view is left out.
- With a polyrhythm, its ratio takes the place of the subdivision, at the top right of the main screen and in the list of sections. Pressed there, it opens Rhythm at Polyrhythm. Polyrhythm at the bottom left shows On or Off. The notes are drawn larger than in the designs, so that they can be read. The owner asked for these when trying the app.
- The Beat Window in the Dial style also shows the ratio above the dial, in place of the subdivision. While playing, the dial lights the clicks of a polyrhythm as Classic does: the main click heard last is filled in the accent colour, the other click heard last is a white ring, and the rest are grey. Stopped, it looks as in the designs. The owner found that it did not show what was being played.
- The tempo ruler has a number at every 10 BPM. The designs show it without numbers.
- Count-in shows Off or On, like Polyrhythm. The box in the designs was not clear.
- Problems, such as having no sound device, appear in a thin line above Tap and Start. The line is only there while there is a problem.
- In a wide window, the screens that open over the main one take the place of the left column. The dial, tempo and Start stay visible and usable.
- Holding a section renames it, choosing it first; a right click does the same on Windows, as do the menu key and Shift+F10. Pressing the chosen section again does nothing, so that a second tap cannot rename it by mistake. The owner asked for this. Sections may have the same name, pieces may not.
- When the open piece is deleted, the first in the alphabet opens. After the last piece comes a new one.
- While the speed trainer runs, no other piece can be opened, for the same reason as sections.
- Where a screen has both an X and Done, changes are heard and seen straight away. Done keeps them, X puts everything back as it was when the screen opened.
- Time signatures follow music theory, as the owner asked, "100% beyond a doubt". A top number above 3 that divides by 3 is compound over any bottom number, and its beat is the dotted note of three of the bottom note: 6/8 has two dotted quarters, 6/4 two dotted halves, 9/16 three dotted eighths. In simple time, the beat is the note of the bottom number: a half in 2/2, an eighth in 3/8 and 7/8. 5/8 and 7/8 count every eighth, and accents show how they are grouped. Plain notes fit every beat, dotted notes all but the 64th, and triplets all but the whole note. Other tuplets fill exactly one beat, in the note value music uses: five, six or seven 16ths and nine 32nds to a quarter note, two or four eighths and five or seven 16ths to a dotted quarter, each a value longer or shorter with a longer or shorter beat. The pattern editor offers only these, and a saved pattern that does not fit the beat of the section, such as eighth duplets in 4/4, cannot be chosen.
- Sections saved before, by the Qt app or in a `pieces.json` of version 1, are written for the new beat so that they sound the same. Eighths that filled a quarter-note beat of 2/2 become quarters, and a quarter in 3/8 becomes an eighth. Time signatures that have become compound, such as the owner's 19 sections of "Ancora 6/8" in 6/4, get a third of their tempo and their notes three to a beat. A tempo that does not divide by 3 is rounded to the nearest whole BPM, so 115 becomes 38, and plays as 114 did: 12 of those 19 sections. An accent on a beat that is not there any more makes the section a custom pattern, so that it is still heard. All 1272 bars of the comparison with the Qt app are written in the new way and still land within one sample of it. `pieces.json` is now version 2. The 5.0.0 beta cannot read it, keeps a copy of it, as it does of any file it cannot read, and starts without pieces.
- Changing the time signature takes the accents away, as in the Qt app. The notes stay while the beat note does. With another beat note, the notes last used with it come back, so that going from 5/8 to 7/8 past 6/8 does not lose them. Otherwise a subdivision that is there too stays, if both time signatures are simple or both compound: sixteenths stay sixteenths, two to an eighth-note beat. Otherwise each beat has one note.
- The tempo counts the beat note, as a score's tempo marking does: ♩. = 120 in 6/8 is two dotted quarters a second. MuseScore played ♩. = 120 in time with the app, as the owner heard. Some metronomes count eighths in 6/8 instead, so their 120 is the app's 40. To make this plain, the dial draws the beat note before the tempo marking, such as a dotted quarter before "Largo" in 6/8, and a screen reader says "Counting dotted quarter notes". The owner asked for it.
- In simple time with an eighth-note beat or shorter, beams take in two beats, and three at the end of an odd bar: 7/8 is beamed 2 + 2 + 3, and 3/8 as one beam. Other time signatures are beamed by the beat.
- Accents and silenced notes can be changed for the built-in subdivisions only. A custom pattern has its own, and a polyrhythm has none, so Rhythm does not show them there. Choosing a subdivision switches a polyrhythm off, because otherwise nothing would change.
- Deleting a custom pattern takes it out of the list. Sections that use it keep their notes, and X does not bring it back.
- A polyrhythm keeps its ratio while it is off, until the app closes, also when switched from the main screen. Changing the ratio in Rhythm switches it on. Each side goes from 2 to 16, as in the Qt app.
- While the speed trainer runs, Rhythm can change the time signature, subdivision and accents, as the Qt app can, and the tempo goes on. The polyrhythm cannot be changed, as before.
- While the pattern editor is open, the chosen section plays the pattern as it is written. Play pattern is the same as Start: it plays the pattern over and over, and a change is heard the next time the pattern starts, without stopping. X puts back what played before.
- Save puts the pattern in the Custom list, and the chosen section plays it. After Edit, other sections of the open piece that played the old notes get the new ones, as in the Qt app.
- In the pattern editor, a note with a flag and no beam takes at least 32 pixels, more than the design gives 16ths, 32nds and 64ths, so that its flag never touches the next note. Lengths of a third are written with the font's fractions, because it has no ⅓ or ⅔, and the other fractions in the same way, so they look alike.
- Notes are drawn with LilyPond's proportions: stems 3.5 staff spaces, longer for 32nds and 64ths so the flags clear the head, stems about 0.13 staff spaces thick, beams 0.48 thick, and the glyph heads from `note-glyphs.json`.
- Add section range counts from the chosen section, the red bar. From starts at its tempo, and Add gives it the new one, and it stays chosen. Below From, the range goes down, and "Up to" reads "Down to". As in the Qt app, a rising range goes above the chosen section, fastest at the top, and a falling one below it, slowest at the bottom. The owner chose this when trying the app.
- The practice tools can be changed during playback without stopping it. A new timer value counts from the moment it is changed. The speed trainer starts or stops at the next bar, and its bar count begins again. When it is switched off, the tempo stays where it is until playback stops. The count-in is used at the next speed trainer step, or the next start.
- Timer and speed opens from the timer or speed trainer value below the dial. Its limits are those of the Qt app: up to 99 minutes 59 seconds, every 1 to 99 bars, add 1 to 50 BPM, stop at 1 to 300 BPM. The timer is at least one second, so Minutes and Seconds cannot both be 0. X puts the values back, and a timer that was changed while playing then counts again from that moment.
- Once a speed trainer switched off during playback has stopped, the sections can be changed again. A new tempo, from the ruler or from another section, ends the trainer's tempo.
- Settings are saved in `settings.json`, next to `pieces.json`. The first time, `settings.ini` of the Qt app is read, and never changed. Its own red, `#960000`, becomes the red of the designs. Any other colour chosen there is kept.
- Visual sync goes from 0 to 500 ms, and only draws the beat later than the sound leaves the computer, as Bluetooth needs. Beats are known only shortly before they are heard, so they cannot be drawn earlier. The design shows 0 ms in the middle.
- The Start button follows the accent colour, a shade darker, as `#C11E24` is of `#D0252B`. A note heard in the pattern editor is a shade lighter in the same way.
- A click sound is heard when it is pressed in Click sound. While playing, the next click lets it be heard, and no click is added between.
- An accent colour of one's own shows inside the button beside the five colours, once it is chosen.
- "Open when playback starts" opens the Beat Window inside the app when playback starts, and closes it when playback stops, as in the Qt app. On Windows, "Open in its own window" stays as a switch of its own.
- Check for updates asks GitHub for the newest full release of this repository, as the Qt app does, so neither app sees a pre-release. Three seconds after the app starts, it checks quietly. A newer version then shows in the thin line above Tap and Start, with Open, Later and Ignore. Later takes it away until the app starts again. Ignore takes it away for that version only, and is kept in `settings.json`, also when Settings is closed with X. A problem in that line goes first. In Settings, the row shows this version until it checks, then "Up to date", the newer version, or "Could not check". Pressed, it checks again, or opens the page of the newer version. A version found from Settings is not announced on the main screen as well. The owner chose these.
- The new app is version 5.0.0, after the Qt app's 4.0.1, so that the Qt app's own check offers it once it is a full release.
- The Android release key was made on 22 December 2026, and is kept in `%USERPROFILE%\.sh4downome-signing` on the owner's computer, with its passwords in `key.properties` next to it. It is never in the repository, and the owner keeps a copy of it. Without it, no update to the Android app can be installed over the last. Its certificate's SHA-256 fingerprint is `75:E4:3D:91:6D:5B:96:33:73:14:E4:65:06:49:D1:8B:E8:45:DC:F5:AC:98:14:F4:49:37:74:D5:70:8D:A9:76`. Release builds use it only when `SH4DOWNOME_SIGNING` names its `key.properties`, as `cargo xtask release` and GitHub do. Otherwise they keep the debug key, so that `cargo xtask phone` still installs over the app on the test phone. The owner chose a new key, kept outside the repository.
- The click sounds are shipped as they came with the Qt app. The owner holds that sounds this short cannot be copyrighted.
- The click sounds are levelled, as the owner asked. Measured as ITU-R BS.1770 does, with its K-weighting, over the first 100 ms of each click, every normal click is at -26.5 dB and every accent 6 dB louder. The Qt app's accents were anything from 3 dB quieter to 10 dB louder than their normal click, and its sets differed by 8 dB. Default's accent has the highest peak for its loudness, and stays 1.2 dB below full scale, so the clicks are quieter than before: Default by about 7 dB, Metal by 15. A test keeps them level. The owner listened to them and is happy with them. Any sound set added later gets the same treatment, as [the sounds' README](../engine/assets/sounds/README.md) explains.
- The beta is version 5.0.0, published on GitHub as a pre-release, so that neither app announces it. If the beta passes, the same release becomes a full one, so the files tested are the files released. A fix during the beta is 5.0.1. A tag such as `v5.0.0-beta.1` would read as 5.0.0 in the update check, and beta testers would not hear of the final version. The owner chose this.
- Releases are built by GitHub when a tag such as `v5.0.0` is pushed, after every check, with the key from the secrets `ANDROID_KEYSTORE` and `ANDROID_KEYSTORE_PASSWORD`. They are made as drafts, so that the owner writes the notes and decides when Qt users hear of it. The owner chose GitHub. The secrets were set on 22 December 2026, from the key on the owner's computer.
- Windows gets a zip, as with the Qt app, with one folder that holds the program. The C++ runtime is built into the program, its plugins and the engine, so that it runs without the Visual C++ Redistributable.
- Android gets one APK, for 64-bit phones and the emulator. The Qt app also had APKs for 32-bit phones and x86.
- Export pieces saves the chosen pieces, and every custom pattern as the Qt app does, in the format of `pieces.json`. Import pieces reads those files, and the Qt app's backups and `presets.json`. Both start with every piece chosen. An imported piece takes the place of the one with its name, marked "Replaces yours". A pattern is only added if its name is free, as in the Qt app. When it is done, Settings shows again.
- Files are chosen with the system's own dialogs, through `file_selector`. On Android it cannot ask where to save, so export there is decided with the Android parts.
- While the speed trainer runs, the open piece cannot be replaced by an import, as no other piece can be opened.
- What a file holds that cannot be read is named in a thin line above Import, as problems are on the main screen. A file without pieces shows an empty list that says so.
- The Beat Window has two styles, as in the Qt app: one for sections without a polyrhythm, and one for those with one. Settings has a row for each under "Beat Window", "Style" and "With a polyrhythm", where the design shows one. "Style" offers Dial, Score, Classic, Pulse, Sweep, LCD and Stage. "With a polyrhythm" offers Dial, Classic and Polyrhythm. Both start as Dial. The Style button in the Beat Window inside the app changes the one in use. In its own window, the Beat Window learns them through the status.
- From the Qt app, only a style that was changed there carries over, as with its red. Its first styles, Classic and Polyrhythm, become Dial.
- Classic shows a polyrhythm as two rows of circles, each where it is heard: filled circles for the main clicks, rings for the others. The Qt app drew a grid there, as the Polyrhythm style does.
- Every style but Dial and LCD shows the tempo as "43 BPM". Below it, every style has the line that the Dial has: time signature, bar of the speed trainer and time left.
- Pulse glows on each beat for 260 ms, and Stage flashes for 180 ms in a shade darker than the Start button, as in the Qt app. While stopped, Stage is dark.
- Score writes the bar on a staff with a percussion clef. The notes between beats are counted "e & a" in 16ths, "&" in 8ths and "& a" in thirds of a beat. A beat split in another way has only its number.
- Sweep has a bar for every note, as the Qt app has. Rests are shorter.
- While playing, the Stop button says where playback is, as in the Qt app: "Count 2 of 4" on a darker red during the count-in, then "Bar 3 of 4". While the speed trainer is on, bars are counted up to each step. Otherwise they are counted in groups as long as the time signature's top number, from when the section or rhythm started playing. The engine reports both counts with each beat, so the screen never works them out itself. The Qt app did, and was often wrong. The owner asked for this when trying the app.
- The keyboard shortcuts are those of the Qt app: Space starts and stops, Up and Down choose a section, Ctrl+Up and Ctrl+Down move it. Space works in the main window and the Beat Window inside the app, also when a button has the focus, as in the Qt app. Enter presses that button. While typing, the keys are for the text. The section keys only work on the main screen with nothing open over it, and not while the speed trainer runs. The Beat Window in its own window has none, as it only follows the main window.
- The Android app is `io.github.sh4dowsix.sh4downome`, so it installs beside the Qt app, which the beta needs. Its pieces come over through the Qt app's Backup.
- On Android, unplugged headphones, or Bluetooth that drops, stop playback, as Android's music apps pause. The click never suddenly comes out of the phone's speaker.
- The Android test phone is the owner's OnePlus CPH2747.
- On Android, Import offers every file, not only JSON, as the Qt app's Backup does. A backup, or a file that came through another app, may not be known as JSON there. A file without pieces is said to be one.
- A screen over the main one ends above the phone's keyboard, and scrolls what is typed into sight. On a phone on its side, the keyboard covered the lower numbers before.
- The sound card's stream stays open while stopped, on Windows and Android, so that Start and a tried sound are heard at once. The owner chose this, knowing that it keeps the phone's audio hardware awake while the app is open, and may keep Windows from sleeping by itself.
- On Android, back with nothing left to close puts the app out of sight, as Android does for other apps, and playback goes on. Swiping the app away stops playback, takes the notification away and lets go of the sound card, as closing the window does on Windows. The owner chose this.
- On Android, Settings has a "Full screen" switch under Look, off at first, which the owner asked for. On, the app fills the whole screen without the status and navigation bars, and a swipe from the edge shows them for a moment. Then only the screen's rounded corners are kept clear, not the strip around the camera, which may cover a little of the top. Off, the bars are shown with light icons and the app keeps below the status bar.
- The notification while playing asks for permission once, the first time playback starts. Without it, the app still plays with the screen off.
- A window wider than it is tall has the wide layout, also when it is narrower than the design's 941 points, as a phone on its side is. The narrow layout was far too low there. The sections get a third of what is missing, the dial two thirds. A screen that does not fit the height there scrolls, and the pattern editor then keeps one line of the score. On Android, the Beat Window button has the full-screen icon, because the Beat Window only opens inside the app. The owner asked for this when trying the app.
- Settings has a "Keyboard" heading before "Your data", on Windows only, with a "Shortcuts" row. It lists each key and what it does. They cannot be changed.
- On Windows, the app and the Beat Window in its own window each open where they were when they last closed, at the same size, and maximized if they were. Each keeps that in a file of its own next to `pieces.json`, `main-window.ini` and `beat-window.ini`, because the two are separate programs that can close at the same moment. If the place is no longer on a screen, as when a monitor was unplugged, the window opens where it first did. The owner asked for this when trying the app.
- In the list of sections, the time signature and the notes or ratio each have a column of their own, and are centred in it, so that they line up from row to row. The notes are the same size in every row, and only a rhythm too long for its column is drawn smaller. The owner asked for this when trying the app.

**Still needed**

| Question | Needed by |
|---|---|
| A cable to record the phone's output into the computer | The Android recording of "Real output" |
