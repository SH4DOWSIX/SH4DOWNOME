# SH4DOWNOME

A metronome for Windows and Android, being rebuilt from Qt to a Rust engine and a Flutter interface.

Start with `docs/REBUILD_PLAN.md`. Its status table says what is done and what comes next.

- `docs/CODE_STANDARDS.md`: layout and rules for all new code
- `docs/TESTING.md`: what must be tested, and the timing limits
- `docs/CURRENT_BEHAVIOUR.md`: what the Qt app does, and which of its faults not to copy
- `docs/design/`: approved screens. `.png` to look at, `source/` for exact sizes, colours and spacing

## Rules

- Timing comes first. Never loosen a timing limit or skip a timing test to make something pass.
- Report timing as measured. If something was not tested, say so.
- The old Qt app is on the `qt` branch, for reference only. Do not edit it.
- Work on the `rebuild` branch, one plan step at a time, with tests. Update the status table when a phase is finished.
- Follow the approved designs. Ask before changing how a screen looks or works.
- The owner's real pieces are in `%APPDATA%\SH4DOWSIX\SH4DOWNOME`. Only ever test on a copy, and never commit them.

## Old Qt app

On the `qt` branch, with its build steps in that branch's `README.md`. Needed for comparing timing and behaviour.
