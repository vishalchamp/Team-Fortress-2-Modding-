# v31 Web Daily Class Breakdown UI Fix

Plugin v30 was correctly exporting per-class `class_breakdown` rows, but the Daily Matches table still expected duplicate player rows instead of the new nested `class_breakdown` array.

Fixes:
- Daily Matches now reads `player.class_breakdown` directly.
- `+ player` appears when a player has more than one meaningful class row.
- Empty class rows are hidden.
- Player total stats are not double-counted from class rows.
