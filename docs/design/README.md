# Approved designs

The `.png` files show each screen. `source/` holds the page behind each image, with exact sizes, colours, spacing and behaviour. They are mock-ups: use them for the look, not as code to copy. Where the owner decided otherwise later, "Decisions" in `docs/REBUILD_PLAN.md` counts. They need the online canvas to run, so opening one directly shows raw placeholders.

| File | Screen |
|---|---|
| `Dial` | Main, narrow |
| `DialWide` | Main, wide window |
| `DialCases` | The dial with unusual bars and patterns |
| `DialBeat`, `DialStyles` | Beat Window and its styles |
| `DialTime`, `DialSubdivision`, `DialPoly` | Rhythm tabs |
| `DialEditor` | Pattern editor |
| `DialPieces`, `DialExport` | Pieces, export |
| `DialRange` | Add section range |
| `DialPractice` | Timer and speed trainer |
| `DialSettings` | Settings |

`source/note-glyphs.json` holds the outlines for note heads, flags and rests, drawn by the owner from LilyPond's, with 250 units to a staff space.

`drafts/` holds the approved drawings of what those screens leave out: names, questions, the import list, the other pattern lists, and choices in Settings. They have no source.

Main style values: background `#101214`, light `#E9E7E1`, accent `#D0252B`, Start button `#C11E24`, lines `#2B2F34`, quiet text `#A2A7AE`. Typeface Barlow Semi Condensed. Square corners.
