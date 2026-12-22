# Phone, screen off

Checked by the app itself with `cargo xtask phone proof`, until there is a cable to record the phone.

| | |
|---|---|
| Result | **Pass** |
| Phone | OnePlus CPH2747, Android 17, acting as if not charging |
| App | SH4DOWNOME app 0.1.0, installed 2026-12-22 03:15:20 |
| Played | whatever was started on the phone: not recorded |
| Sound compared with the recording | not tested |

| Battery saver | Time | Sound made | Callbacks | Slowest callback | Over the limit | Dropouts | Result |
|---|---|---|---|---|---|---|---|
| Off | 600.0 s | 600.2 s | 159431 | 18.9% | 0 of more than 25% | 0 | Pass |
| On | 600.0 s | 600.1 s | 159412 | 13.4% | 0 of more than 25% | 0 | Pass |
