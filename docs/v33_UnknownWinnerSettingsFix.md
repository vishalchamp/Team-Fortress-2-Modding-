# v33 Unknown Winner Settings Fix

- Fixes the Settings checkbox for `Load Winner: Unknown rounds` so checked/unchecked state persists after Save Settings.
- Adds safer backend boolean parsing for `true`, `false`, `on`, `off`, `1`, and `0`.
- Adds frontend-side protection so `Winner: Unknown` rounds are hidden from Daily Matches whenever the setting is unchecked, even after a manual JSON upload.
- When enabled, Unknown winner rounds are displayed as `Unknown (Might be map restart)`.
