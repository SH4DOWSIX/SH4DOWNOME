# How the Qt app behaves

What version 4.0.1 does, taken from reading its code. The new app keeps this behaviour except where "What changes" says otherwise. File names are in `src/` on the `qt` branch.

## Rhythm rules

**Tempo:** whole BPM, 1 to 300. One beat lasts 60 ÷ BPM seconds. In compound time that beat is a dotted quarter.

**Compound time:** the bottom number is 8, and the top number is above 3 and divides by 3. 6/8 has two beats, 9/8 has three. 3/8 is simple time with three beats. The top number goes up to 32.

**Accents:** one on/off setting per beat. The accent plays on the first note of the beat. Custom patterns ignore these and carry an accent on each note.

**Built-in subdivisions:** each fills one beat and repeats on every beat. The full list for simple and compound time is in `MetronomeController.cpp`, lines 25 to 119. Individual notes can be switched to rests before applying one.

**Note lengths:** `subdivisionpattern.cpp`. Dotted notes last one and a half times as long. Quarter, eighth and 16th triplets last two thirds of the plain note. Every other tuplet lasts one beat divided by its number, whatever note value is shown.

**Custom patterns:** play once through at their own length, then repeat. They do not have to fill a bar.

**Polyrhythm:** main and secondary pulses are spread evenly across the bar. Main pulses use the accent sound, secondary pulses the normal sound. When both land together, one accent sound plays. "Per beat" multiplies both numbers by the beats in the bar. While on, it replaces the subdivision.

**Changing time signature:** clears the accents. Moving between simple and compound time also resets the subdivision to a quarter note or a dotted quarter.

## Practice tools

**Count-in:** one bar of beats with the first accented, then playback.

**Speed trainer:** defaults are 4 bars per step, +2 BPM, up to 180 BPM. After the set number of bars, the tempo steps up until it reaches the maximum. With count-in on, a count-in bar at the new tempo plays before each step. Sections and polyrhythm cannot be changed while it runs. Stopping returns to the section's own tempo.

**Timer:** starts with playback, including during a count-in, and stops playback at zero. Resets when stopped.

**Tap tempo:** averages the last taps, up to nine. A gap over two seconds starts again. Playback pauses while tapping and resumes two seconds after the last tap.

**Tempo markings:** table in `MetronomeController.cpp`, line 129. Shared limits show both names, such as "Largo / Larghetto" at 60.

## Pieces and sections

- A section holds tempo, time signature, subdivision, accents, label and polyrhythm. Every edit saves straight away.
- Adding a section copies the selected one and places it below.
- Adding a range copies the selected section at stepped tempos. Going up, the new sections go above it with the fastest at the top. Going down, they go below it.
- Selecting another section while playing carries on with that section.

**Shortcuts:** Space starts and stops. Up and Down select a section. Ctrl+Up and Ctrl+Down move it.

## Saved data

In Windows this is `%APPDATA%\SH4DOWSIX\SH4DOWNOME`.

`presets.json`:

```json
{
  "presets": {
    "Piece name": {
      "sections": [{
        "label": "Section 1",
        "tempo": 120,
        "numerator": 4,
        "denominator": 4,
        "accents": [true, false, false, false],
        "subdivisionPattern": {
          "category": 0,
          "name": "Quarter Note",
          "pulses": [{ "noteValue": "...", "isRest": false, "accent": false }]
        },
        "hasPolyrhythm": true,
        "polyrhythm": { "primaryBeats": 3, "secondaryBeats": 2, "perBeat": true }
      }]
    }
  },
  "customPatterns": [{ "category": 3, "name": "...", "pulses": [] }]
}
```

- `polyrhythm` is only present when it is on. Note value names and category numbers are defined in `subdivisionpattern.cpp` and `.h`.
- **Older files** have no `presets` level: the pieces are at the top. Older notes have `duration` and `isDotted` instead of `noteValue`. See `noteValueFromLegacy`.
- **Importing** replaces pieces with the same name, and keeps the existing custom pattern when names match.

**Compound time in older files:** these lengths were damaged by the Qt app itself, and the import repairs them.

- Up to version 2, a note was saved as a share of the beat: `1.0` for "Dotted Quarter", `1/3` for each of "Eighths (3 per beat)", `1/6` for each of "Sixteenths (6 per beat)" (`subdivisionselectordialog.cpp` in v2.0.2).
- In 6/8, 9/8 and 12/8 the beat is a dotted quarter, which is three eighths or six 16ths. Version 3 and later read those shares as if the beat were a plain quarter (`presetmanager.cpp` passes `compoundTime = false`). So a dotted quarter became a quarter, an eighth became a triplet eighth, and so on. Every note is a third too short, and the rhythm runs 1.5 times too fast.
- "Quarter Note" in 6/8 comes from version 1, which had no compound time. Version 2 gave it the length `1.0`, one click for every beat. In 6/8 that is a dotted quarter. Three quarter notes in a 6/8 bar would go against its two beats.
- The import makes such notes half as long again, but only in compound time, only in subdivisions that do not fill the beat, and never in custom patterns.
- Tempos are kept as they are. In version 1 the tempo counted the bottom number, so in 6/8 it counted eighths. A piece from then may need a third of its old number.

`settings.ini`: `accentColor` (#960000), `soundSet` (Default), `volume` (90), `terminology` (Piece), `obsHidden` (true), `alwaysOnTop` (false), `beatWindowAuto` (false), `beatWindowSubdivisionStyle` (0), `beatWindowPolyrhythmStyle` (5). Defaults are in brackets. Style numbers are Classic, Pulse, Sweep, LCD, Stage, Polyrhythm, counting from 0.

## Sound files

Sound set names do not match their file names:

| Sound set | Files |
|---|---|
| Default | `click`, `accent` |
| Wooden | `woodblock`, `woodblock_accent` |
| Wooden 2 | `wooden`, `wooden_accent` |
| Wooden 3 | `wooden2`, `wooden2_accent` |
| Bongo, Cowbell, Digital, Drum, Hihat, Metal | Named after the set |

All are 44.1 kHz, mono, 16-bit. Nearly all start with about 25 ms of silence, which the app does not remove. Wooden 3 starts almost at once.

Where the sound reaches a tenth of its peak, normal and accent files differ by:

| Sound set | Normal click lands later than accent by |
|---|---|
| Hihat | 4.5 ms |
| Wooden 2 | 2.5 ms |
| Bongo | 0.8 ms |
| All others | Under 0.7 ms, some of them earlier rather than later |

`hihat_accent` is also cut off before it fades out, which can add a small click at its end.

## What changes

Faults in the Qt app that the new one must not copy:

| Qt app | New app |
|---|---|
| Changing tempo, accents, polyrhythm or section while playing stops and restarts playback | Changes apply without a gap |
| Beat length is cut to whole samples, so tempo runs slightly fast. About 0.15 seconds an hour at 130 BPM and 44.1 kHz | Exact fractions, no drift |
| Accents and normal clicks land at slightly different moments | Every sound trimmed to its attack |
| The audio thread waits on locks, allocates memory and signals the interface | None of these |
| The beat display updates when audio is prepared, not when it is heard | Follows the time the beat is heard |
| Android has no background service, so it may be stopped with the screen off | Foreground service |
| A 32nd-note triplet lasts a third of a beat | A twelfth of a quarter-note beat |
| The timer stops one second late | Stops on time |
| 3/8 is simple time when playing, but compound time in the pattern editor | Simple everywhere |
| Only time signatures over 8 can be compound. 6/4, 9/4 and 12/16 count every one of their top number as a beat | A top number above 3 that divides by 3 is compound over any bottom number, as in music theory. 6/4 has two dotted-half beats, 9/16 three dotted-eighth beats |
| In simple time the beat is always a quarter note. In 2/2, "Eighths" plays four to a half note, and in 3/8 "Quarter Note" clicks every eighth | The beat is the note of the bottom number: a half note in 2/2, an eighth in 3/8. The subdivisions, and the notes the pattern editor offers, are written for that beat |
| Tuplets other than triplets last one beat, whatever note value is shown, so an eighth quintuplet in 4/4 plays as five 16ths | Such a tuplet fills one beat, written as music is: five, six or seven 16ths, or nine 32nds, to a quarter-note beat; two or four eighths, or five or seven 16ths, to a dotted-quarter beat; longer or shorter for other beats |
| For custom patterns, the speed trainer counts several plays of the pattern as one bar, as many as there are beats in the bar | Counts real bars if the pattern fits the bar evenly, otherwise each play as a bar. Steps up when the pattern next starts |
| Changing the tempo while the speed trainer runs changes the number shown, but not the sound | Playback follows, and the speed trainer carries on from there. Stopping still returns to the section's own tempo |

## Code that is not used

These files are not part of the Qt build, or are never opened. Do not use them as a reference.

`mainwindow`, `beatindicatorwidget`, `obsbeatwidget`, `obsbeatwindow`, `polyrhythmdialog`, `sectiontablewidget`, `settingsdialog`, `subdivisionselectordialog`, `timesignaturedialog`, and in `qml/`: `OBSWindow`, `PendulumView`, `PolyrhythmDialog`, `SettingsDialog`, `TimeSignatureDialog`.
