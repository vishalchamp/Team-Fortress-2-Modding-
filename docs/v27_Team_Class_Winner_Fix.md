# v27 Team/Class/Winner Tracking Fix

Fixes based on client-hosted TF2 testing:

- Tracks `player_team` so a player who starts as Spectator and then joins RED/BLU is exported with the last real active team.
- Tracks `player_changeclass`, `player_spawn`, and `post_inventory_application` so class breakdown includes classes the player actually used, even when that class has low/no stats.
- Current player class now exports the primary played class for the round instead of getting stuck on Spectator/current menu state.
- Winner now attempts multiple event fields and falls back to team score inference.
- `mp_restartgame 1` continues inside the same session JSON.
- New map/session creates a new JSON.

Expected plugin version: `0.17.0`.
