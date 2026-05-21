# TF2 StatForge

Toon-style Team Fortress 2 match analytics for client-hosted/listen-server testing and small tournament workflows.

TF2 StatForge has two parts:

1. **SourceMod plugin** — runs inside TF2 and exports match JSON.
2. **Web dashboard** — loads the exported JSON, calculates Worthy Meter, role impact, player cards, spider chart, daily match rounds, and tournament days.

This package includes:

```text
.setup.bat
launch website.bat
backend/
frontend/
data/
docs/
sourcemod_plugin/tf2_statforge.sp
```

---

## 1. Quick Start: Web Dashboard

Run this from the extracted TF2 StatForge folder:

```bat
.setup.bat
launch website.bat
```

Then open:

```text
http://127.0.0.1:8000
```

The setup batch creates a local Python virtual environment and installs the backend requirements.

---

## 2. Recommended Folder Flow

For manual testing, the plugin writes daily JSON here:

```text
Team Fortress 2\tf\addons\sourcemod\data\tf2_statforge\daily\
```

Example output:

```text
tf2_session_20260522_011353_live.json
```

For network/team usage, configure TF2 network roots in the website **Settings** page.

Expected root structure:

```text
\\server\share\tf2\daily
\\server\share\tf2\tournament
\\server\share\tf2\data
```

The website supports two root paths:

```text
Network Path A: \\192.172.186.1.1\tf2
Network Path B: \\192.172.169.1.1\tf2
```

If only one path is available for a user, the site loads from that path. If both are available, the site can sync JSON/data both ways when the sync checkbox is enabled.

---

## 3. Manual JSON Upload Mode

Manual upload panels are hidden by default to keep the UI clean.

To reveal them:

1. Open **Settings**.
2. Enable **Manual JSON Upload Mode**.
3. Click **Save Settings**.
4. Go to **Daily Matches** or **Tournament**.

Daily JSON upload accepts a plugin-generated JSON file that may contain multiple rounds:

```text
Round 1
Round 2
Round 3
...
```

After upload, the website recalculates:

- Overall Worthy Meter
- Daily Matches list
- Round tables
- Team Worthy Meter
- Role Impact Board
- Player Spider Card
- Tournament day data when uploaded inside Tournament

---

## 4. Install MetaMod:Source and SourceMod for TF2

Install these only on the machine hosting the local/client-hosted TF2 server or the actual TF2 server. Other players do not need the plugin unless they are hosting/exporting JSON.

### 4.1 Download MetaMod:Source

Download the Windows version of MetaMod:Source from the official AlliedModders/MetaMod:Source download page.

Extract it into:

```text
C:\Program Files (x86)\Steam\steamapps\common\Team Fortress 2\tf\
```

After extraction, you should have:

```text
Team Fortress 2\tf\addons\metamod\
Team Fortress 2\tf\addons\metamod.vdf
```

If `metamod.vdf` is missing, generate/download the VDF for TF2 from the MetaMod:Source site and place it in:

```text
Team Fortress 2\tf\addons\metamod.vdf
```

### 4.2 Download SourceMod

Download the Windows version of SourceMod from the official AlliedModders/SourceMod download page.

Extract it into:

```text
C:\Program Files (x86)\Steam\steamapps\common\Team Fortress 2\tf\
```

After extraction, you should have:

```text
Team Fortress 2\tf\addons\sourcemod\
Team Fortress 2\tf\cfg\sourcemod\
```

Important SourceMod folders:

```text
Team Fortress 2\tf\addons\sourcemod\plugins\
Team Fortress 2\tf\addons\sourcemod\scripting\
Team Fortress 2\tf\addons\sourcemod\scripting\compiled\
```

### 4.3 Launch TF2 in insecure mode for local plugin testing

For local/client-hosted testing, add this to TF2 launch options in Steam:

```text
-insecure -console
```

Steam path:

```text
Steam Library → Team Fortress 2 → Properties → Launch Options
```

Do not join normal VAC-secured public servers while using `-insecure`.

### 4.4 Verify MetaMod and SourceMod

Launch TF2, open console, and start a local map:

```text
map cp_badlands
```

After the map loads, run:

```text
meta version
meta list
sm version
sm plugins list
```

Expected result:

```text
MetaMod:Source version information appears
SourceMod version information appears
sm plugins list shows SourceMod plugins
```

If `sm` says `Unknown command`, SourceMod is not loaded. Check that MetaMod is active and SourceMod was extracted to the correct `tf` folder.

---

## 5. Compile `tf2_statforge.sp` to `.smx`

The package includes the SourcePawn plugin source here:

```text
sourcemod_plugin\tf2_statforge.sp
```

Copy it to the SourceMod scripting folder:

```text
C:\Program Files (x86)\Steam\steamapps\common\Team Fortress 2\tf\addons\sourcemod\scripting\tf2_statforge.sp
```

Compile it by dragging `tf2_statforge.sp` onto:

```text
Team Fortress 2\tf\addons\sourcemod\scripting\compile.exe
```

Or run from Command Prompt:

```bat
cd /d "C:\Program Files (x86)\Steam\steamapps\common\Team Fortress 2\tf\addons\sourcemod\scripting"
compile.exe tf2_statforge.sp
```

Compiled output appears here:

```text
Team Fortress 2\tf\addons\sourcemod\scripting\compiled\tf2_statforge.smx
```

Copy the compiled `.smx` to the plugins folder:

```text
Team Fortress 2\tf\addons\sourcemod\plugins\tf2_statforge.smx
```

Reload in TF2 console:

```text
sm plugins reload tf2_statforge
sm plugins list
sm_statforge_status
```

Expected plugin name:

```text
TF2 StatForge Daily Matches Exporter
```

The current included plugin source supports:

- 64 players
- Accuracy field
- Headshots field
- Unique bot IDs
- Class-at-event-time breakdown
- JSON publishing for Daily Matches

Compiler warnings such as “symbol is never used” are not always fatal. If compilation says `1 Error`, fix the error before copying the `.smx`.

---

## 6. Plugin Test Commands

Start a clean local test:

```text
map pl_goldrush
sm plugins list
sm_statforge_status
```

Add bots:

```text
tf_bot_quota 12
tf_bot_quota_mode fill
tf_bot_difficulty 2
```

Restart the round inside the same session JSON:

```text
mp_restartgame 1
```

Force a short match/round test:

```text
mp_timelimit 3
mp_winlimit 1
mp_maxrounds 1
mp_restartgame 1
```

Force a winner for testing:

```text
mp_forcewin 2
mp_forcewin 3
```

Usually:

```text
2 = RED
3 = BLU
```

Check plugin state:

```text
sm_statforge_status
```

Force a JSON write for testing:

```text
sm_statforge_export
```

Shutdown/leave a client-hosted server while keeping TF2 open:

```text
disconnect
```

Close TF2 completely:

```text
quit
```

---

## 7. JSON Export Behavior

Expected behavior:

```text
Map/client-hosted server starts
→ One live session JSON is created

mp_restartgame 1 / round restart
→ Same JSON keeps updating
→ New round entry can be added inside the same JSON

New map / new server session
→ New JSON file is created
```

Example file:

```text
tf2_session_20260522_011353_live.json
```

Example JSON structure:

```json
{
  "exported_at": "2026-05-22T01:20:38",
  "session_id": "tf2_session_20260522_011353",
  "export_reason": "map_end",
  "day": 1,
  "matches": [
    {
      "match": {
        "match_id": "pl_goldrush_round_02",
        "label": "Round 2",
        "map_name": "pl_goldrush",
        "duration": "06:10",
        "winner": "BLU",
        "scores": { "RED": 0, "BLU": 1 }
      },
      "players": []
    }
  ]
}
```

---

## 8. Current Dashboard Features

### Overall

- Worthy Meter Overall
- 4 compact player cards per row on wide screens
- Class filter
- Compare up to 2 players
- Player hover updates Spider Card
- Overall does not show class breakdown expansion to keep the page clean

### Map Player Spider Card

Spider axes are stable:

```text
Aim
Damage
Survival
Teamwork
Objective
Consistency
```

Spider card supports:

- Hover preview from Overall cards
- Selected player view
- Two-player comparison view

### Daily Matches

- Day tabs show imported days and round counts
- Full-width round details
- Round Worthy Meter
- Role Impact Board
- Team Worthy Meter
- Side-by-side team tables
- Player class breakdown using `player.class_breakdown`
- `+ PlayerName` appears only when multiple meaningful class rows exist

### Tournament

- Create tournament with name, days, and start date
- Tournament team/player/scores/winner data comes from uploaded plugin JSON
- Tournament day JSON can be loaded from network paths or manual upload mode
- Tournament creation is saved locally and to available network root/data folders

### Settings

- Network Path A and Network Path B
- Auto-load available network roots on launch
- Sync JSON/data both ways if both paths are available
- Manual JSON Upload Mode
- Load `Winner: Unknown` rounds checkbox

---

## 9. Winner: Unknown Handling

`Winner: Unknown` often happens when:

- Map was restarted
- Round was too short
- Warmup/setup fragment was exported
- Server/session ended before a proper win event

Default behavior:

```text
Winner: Unknown rounds are hidden
```

Optional behavior:

1. Open **Settings**.
2. Enable **Load Winner: Unknown rounds**.
3. Click **Save Settings**.

Then unknown rounds show as:

```text
Unknown (Might be map restart)
```

Important: the dashboard does not copy the next known winner backward into an unknown round. If Round 1 is Unknown and Round 2 is BLU, Round 1 remains treated as a restart/warmup fragment and stays hidden unless the setting is enabled.

---

## 10. Worthy Meter Philosophy

Worthy Meter is not only K/D.

The system considers:

- Combat pressure
- Damage
- Survival
- Support
- Healing
- Objective actions
- Captures
- Defenses
- Precision
- Headshots
- Accuracy
- Engineer contribution
- Medic contribution
- Class role contribution

This avoids one unfair MVP based only on kills. Medic, Engineer, objective players, support players, and combat players can all have value.

---

## 11. Role Impact Board

The Role Impact Board highlights different contribution types:

- **Combat Impact** — kills/damage/combat pressure
- **Support Impact** — healing, assists, invulns, team utility
- **Objective Impact** — captures, defenses, payload/control point contribution
- **Precision Impact** — headshots, accuracy, sniper-style pressure

This is designed so every class can be meaningful.

---

## 12. Class Breakdown Rules

The plugin exports class breakdown per player:

```json
"class_breakdown": [
  {
    "class": "Sniper",
    "kills": 3,
    "damage": 931
  },
  {
    "class": "Demoman",
    "kills": 4,
    "damage": 918
  },
  {
    "class": "Heavy",
    "kills": 4,
    "damage": 1212
  }
]
```

Website behavior:

- Overall page uses total player stats only.
- Daily Matches page shows `+ PlayerName` when meaningful class breakdown exists.
- Empty class rows are hidden.
- Main class is selected from actual contribution, not only the last selected class.

---

## 13. Bot Handling

TF2 bots can report generic bot auth data, so the plugin creates unique bot IDs such as:

```text
BOT_13_C__
BOT_20_Crowbar
BOT_21_IvanTheSpaceBiker
```

This prevents all bots from merging into one fake player on the website.

---

## 14. Version / Phase Summary

### Phase 01 — Server Exporter

- SourceMod plugin scaffold for TF2.
- Daily JSON export from client-hosted/listen-server sessions.
- Tracks player/team/class/stat data from TF2 events.

### Phase 02 — Backend API

- FastAPI backend.
- Upload and parse Daily Matches JSON.
- Store local data under `data/`.
- Recalculate overall stats.

### Phase 03 — Web Dashboard

- Toon-style TF2-inspired UI.
- Overall, Daily Matches, Tournament, and Settings tabs.
- Worthy Meter, role impact, player cards, and spider chart.

### Phase 04 — Tournament System

- Create tournament with day count and start date.
- Upload/auto-load daily match JSON per tournament day.
- Team assignments come from JSON, not hardcoded RED/BLU setup.

### v8–v10 — Settings, Network Paths, Calendar

- Manual JSON upload mode.
- Network path auto-load.
- Toon-style calendar popup.
- Tournament upload slots.

### v11–v13 — Layout and Daily Rounds

- Fixed page clipping and calendar clipping.
- Daily Matches displays rounds properly.
- Team Worthy Meter added.
- Initial two-player comparison support.

### v17 — Network Root Sync

- Root-based network folder setup.
- Expected folders: `daily`, `tournament`, `data`.
- If both network paths are available, JSON/data can sync both ways.

### v18–v21 — Advanced Player Breakdown

- Player class breakdown concept.
- Daily class breakdown.
- Hovering Overall cards updates Spider Card.

### v22–v26 — JSON Publish Stability

- Fixed corrupted JSON writes.
- Fixed `.tmp` publish issues.
- Fixed client index errors on client-hosted sessions.
- Ensured valid JSON publishing.

### v27–v30 — Team/Class/Winner/Data Accuracy

- Improved team tracking after Spectator → RED/BLU changes.
- Improved winner fallback logic.
- Unique bot IDs.
- Class-at-event-time tracking.
- Accuracy, headshots, and 64-player support included in current plugin source.

### v31 — Web Daily Class Breakdown Fix

- Website reads nested `player.class_breakdown` directly.
- Daily Matches shows player class rows only where meaningful.
- Overall avoids double-counting class breakdown.

### v32 — Web Parse and Unknown Winner Handling

- Overall cards reduced for 4-per-row layout.
- Spider Card axis ordering fixed.
- Main class selected from contribution.
- Unknown winner rounds hidden by default.

### v33 — Unknown Winner Settings Fix

- Fixed `Load Winner: Unknown rounds` checkbox persistence.
- Unknown rounds stay hidden after manual upload when unchecked.
- Unknown rounds show as `Unknown (Might be map restart)` only when enabled.

---

## 15. Troubleshooting

### `Unknown command: sm`

SourceMod is not active in the current TF2 session.

Try:

```text
map cp_badlands
meta version
meta list
sm version
```

If `meta version` works but `sm version` fails, MetaMod is loaded but SourceMod is not.

### No JSON file appears

Check:

```text
sm plugins list
sm_statforge_status
```

Make sure the plugin appears as:

```text
TF2 StatForge Daily Matches Exporter
```

### JSON appears as `.tmp` only

The plugin did not complete/publish the file. Reload plugin, clear old broken files, and test with the latest included `.sp`.

### Website shows old data

Clear imported local daily data from:

```text
data\daily_events\
```

Then upload the latest JSON again.

### Winner is Unknown

This is usually a map restart/warmup fragment. Keep the setting disabled to hide these rounds.

### Bots merge into one player

Use the latest included plugin source. It exports unique bot IDs.

---

## 16. Safe Test Checklist

1. Install MetaMod:Source.
2. Install SourceMod.
3. Launch TF2 with:

```text
-insecure -console
```

4. Compile `tf2_statforge.sp` to `.smx`.
5. Place `.smx` in:

```text
tf\addons\sourcemod\plugins\
```

6. Load a map:

```text
map pl_goldrush
```

7. Verify:

```text
sm plugins list
sm_statforge_status
```

8. Add bots:

```text
tf_bot_quota 12
tf_bot_quota_mode fill
tf_bot_difficulty 2
mp_restartgame 1
```

9. Play, switch classes, get kills/damage/objective actions.
10. Upload the generated JSON from:

```text
tf\addons\sourcemod\data\tf2_statforge\daily\
```

