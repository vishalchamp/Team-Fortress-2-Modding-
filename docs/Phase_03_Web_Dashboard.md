# Phase 03 - Web Dashboard v4

The dashboard is tab-based, not an endless scroller.

## Tabs

- Overall: aggregated Worthy Meter, total matches, maps loaded, player count, spider card, Excel export.
- Daily Matches: upload Daily Matches JSON, view list of daily matches, click match to inspect match stats.
- Tournament: create tournament, add day slots, and see uploaded daily match events.

## Important Team Logic

There is no dedicated RED/BLU team assignment in the dashboard. The uploaded JSON decides which player was on which team for that match. This supports round switching.
