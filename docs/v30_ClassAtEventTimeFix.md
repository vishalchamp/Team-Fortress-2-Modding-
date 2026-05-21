# v30 Class-at-Event-Time Fix

## Plugin version
0.19.0

## Fixes
- Adds a cached active class per client.
- Uses `player_changeclass`, `player_spawn`, and `post_inventory_application` to update the active class.
- On `player_death`, uses weapon-name inference first so kills are credited to the class used at kill time.
- Empty class rows are no longer exported in `class_breakdown`. A class must have real stats such as kills, deaths, assists, damage, healing, captures, defenses, sentry kills/builds, or teleports.
- Keeps unique bot IDs from v29 so bots are not merged together.

## Expected result
If a player switches from Sniper to Pyro and gets Pyro kills, the breakdown should show Sniper and Pyro separately with their own stats.
