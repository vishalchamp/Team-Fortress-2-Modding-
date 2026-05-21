from __future__ import annotations

from datetime import datetime
from pathlib import Path
from typing import Any

from fastapi import FastAPI, Body, UploadFile, File, Form
from fastapi.responses import FileResponse, JSONResponse, Response
from fastapi.staticfiles import StaticFiles
import json
import shutil
import uvicorn

from statforge.excel_export import build_match_excel
from statforge.worthy import enrich_players

ROOT = Path(__file__).resolve().parents[1]
FRONTEND = ROOT / "frontend"
DATA = ROOT / "data"
EXPORTS = ROOT / "exports"
DAILY_EVENTS = DATA / "daily_events"
EXPORTS.mkdir(exist_ok=True)
DAILY_EVENTS.mkdir(parents=True, exist_ok=True)

SAMPLE_DAILY = DATA / "sample_daily_event.json"
ACTIVE_TOURNAMENT = DATA / "active_tournament.json"
SETTINGS_FILE = DATA / "settings.json"
SCAN_STATE_FILE = DATA / "network_scan_state.json"

app = FastAPI(title="TF2 StatForge API", version="0.10.0")
app.mount("/static", StaticFiles(directory=str(FRONTEND)), name="static")


def now_iso() -> str:
    return datetime.now().isoformat(timespec="seconds")


def read_json(path: Path, default: Any = None) -> Any:
    if not path.exists():
        return default if default is not None else {}
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return default if default is not None else {}


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2), encoding="utf-8")


def safe_id(value: str) -> str:
    return "".join(ch for ch in str(value) if ch.isalnum() or ch in "-_") or "match"


def as_int(value: Any, default: int = 0) -> int:
    try:
        return int(float(value if value not in (None, "") else default))
    except Exception:
        return default


def as_float(value: Any, default: float = 0.0) -> float:
    try:
        return float(value if value not in (None, "") else default)
    except Exception:
        return default


def as_bool(value: Any, default: bool = False) -> bool:
    """Parse checkbox/settings values safely.

    FastAPI JSON booleans are already bools, but older saved settings or
    browser edge cases may arrive as strings like "false", "0", or "off".
    bool("false") is True in Python, so use this helper everywhere.
    """
    if isinstance(value, bool):
        return value
    if value is None:
        return default
    text = str(value).strip().lower()
    if text in {"1", "true", "yes", "on", "checked"}:
        return True
    if text in {"0", "false", "no", "off", "unchecked", ""}:
        return False
    return default


def default_settings() -> dict:
    return {
        "network_roots": ["", ""],
        "auto_load_on_launch": True,
        "manual_json_enabled": False,
        "sync_between_available_roots": True,
        "show_unknown_winner_rounds": False,
        "last_scan_at": "",
        "last_scan_summary": [],
    }


def _clean_paths(value: Any, legacy_value: str = "") -> list[str]:
    paths: list[str] = []
    if isinstance(value, list):
        paths = [str(item or "").strip() for item in value]
    elif isinstance(value, str):
        paths = [value.strip()]
    elif legacy_value:
        paths = [legacy_value.strip()]
    paths = [p for p in paths if p]
    while len(paths) < 2:
        paths.append("")
    return paths[:2]


def get_settings() -> dict:
    settings = default_settings()
    saved = read_json(SETTINGS_FILE, {}) or {}
    settings.update(saved)

    # Backward compatibility with old Daily/Tournament path settings.
    legacy_roots = []
    for key in ["daily_json_paths", "tournament_json_paths"]:
        for old in saved.get(key, []) or []:
            old = str(old or "").strip()
            if old:
                lower = old.replace("/", "\\").lower()
                if lower.endswith("\\daily") or lower.endswith("\\tournament"):
                    old = str(Path(old).parent)
                legacy_roots.append(old)
    settings["network_roots"] = _clean_paths(saved.get("network_roots"), legacy_roots[0] if legacy_roots else "")
    if len(legacy_roots) > 1 and not settings["network_roots"][1]:
        settings["network_roots"][1] = legacy_roots[1]
    settings["auto_load_on_launch"] = as_bool(settings.get("auto_load_on_launch"), True)
    settings["manual_json_enabled"] = as_bool(settings.get("manual_json_enabled"), False)
    settings["sync_between_available_roots"] = as_bool(settings.get("sync_between_available_roots"), True)
    settings["show_unknown_winner_rounds"] = as_bool(settings.get("show_unknown_winner_rounds"), False)
    return settings


def save_settings(payload: dict) -> dict:
    settings = get_settings()
    if "network_roots" in payload:
        settings["network_roots"] = _clean_paths(payload.get("network_roots"))
    if "auto_load_on_launch" in payload:
        settings["auto_load_on_launch"] = as_bool(payload.get("auto_load_on_launch"), True)
    if "manual_json_enabled" in payload:
        settings["manual_json_enabled"] = as_bool(payload.get("manual_json_enabled"), False)
    if "sync_between_available_roots" in payload:
        settings["sync_between_available_roots"] = as_bool(payload.get("sync_between_available_roots"), True)
    if "show_unknown_winner_rounds" in payload:
        settings["show_unknown_winner_rounds"] = as_bool(payload.get("show_unknown_winner_rounds"), False)
    write_json(SETTINGS_FILE, settings)
    return settings


def root_subfolder(root_value: str, sub: str) -> Path:
    return Path(root_value) / sub

def unique_teams(players: list[dict]) -> list[str]:
    teams: list[str] = []
    for player in players:
        team = str(player.get("team") or player.get("round_team") or player.get("match_team") or "Unknown")
        if team not in teams:
            teams.append(team)
    return teams


def is_unknown_winner(match: dict) -> bool:
    winner = str((match or {}).get("winner") or "").strip().lower()
    return winner in {"", "-", "unknown", "none", "null"}


def mark_restart_round(match: dict) -> dict:
    m = dict(match or {})
    if is_unknown_winner(m):
        m["winner"] = "Unknown (Might be map restart)"
        m["possible_restart"] = True
    return m


def class_row_has_stats(row: dict) -> bool:
    keys = ["kills", "deaths", "assists", "headshots", "damage", "healing", "captures", "defenses", "destructions", "dominations", "revenges", "invulns", "teleports", "backstabs", "sentry_kills", "teleporter_uses", "sentry_builds", "dispenser_builds", "teleporter_builds"]
    return any(as_int((row or {}).get(k), 0) != 0 for k in keys)


def class_contribution_score(row: dict) -> int:
    return (
        as_int(row.get("kills"), 0) * 700
        + as_int(row.get("assists"), 0) * 250
        + as_int(row.get("headshots"), 0) * 300
        + as_int(row.get("damage"), 0)
        + as_int(row.get("healing"), 0)
        + as_int(row.get("captures"), 0) * 600
        + as_int(row.get("defenses"), 0) * 350
        + as_int(row.get("destructions"), 0) * 300
        + as_int(row.get("sentry_kills"), 0) * 500
        + as_int(row.get("teleporter_uses"), 0) * 150
        + as_int(row.get("backstabs"), 0) * 500
    )


def normalize_player(player: dict) -> dict:
    p = dict(player or {})
    p.setdefault("name", p.get("username") or p.get("player_name") or p.get("client_name") or "Unknown Player")
    p.setdefault("steam_id", p.get("steamId") or p.get("steamid") or p.get("id") or p["name"])
    p.setdefault("team", p.get("round_team") or p.get("match_team") or p.get("team_name") or "Unknown")
    p.setdefault("class", p.get("player_class") or p.get("tf_class") or p.get("class_name") or "Unknown")
    for key in ["kills", "deaths", "assists", "headshots", "damage", "healing", "captures", "defenses", "shots_fired", "shots_hit", "destruction", "destructions", "dominations", "revenges", "invulns", "teleports", "backstabs", "bonus", "support", "sentry_kills", "sentry_builds", "sentry_destroyed", "dispenser_builds", "teleporter_builds", "teleporter_uses"]:
        p[key] = as_int(p.get(key), 0)
    if "accuracy" not in p or p.get("accuracy") in (None, ""):
        p["accuracy"] = round((p["shots_hit"] / p["shots_fired"] * 100), 1) if p["shots_fired"] else 0
    else:
        p["accuracy"] = round(as_float(p.get("accuracy"), 0), 1)
    total_kills = max(1, p["kills"])
    p["headshot_rate"] = round((p["headshots"] / total_kills) * 100, 1)
    # Normalize aliases from plugin/game scoreboards.
    if not p.get("destructions") and p.get("destruction"):
        p["destructions"] = p.get("destruction", 0)
    # Per-class breakdown lets one player expand into Heavy/Sniper/Engineer etc.
    raw_breakdown = p.get("class_breakdown") or p.get("classes") or []
    normalized_breakdown = []
    if isinstance(raw_breakdown, list):
        for item in raw_breakdown:
            if not isinstance(item, dict):
                continue
            c = dict(item)
            c.setdefault("class", c.get("player_class") or c.get("tf_class") or c.get("class_name") or "Unknown")
            for stat in ["kills", "deaths", "assists", "headshots", "damage", "healing", "captures", "defenses", "destructions", "dominations", "revenges", "invulns", "teleports", "backstabs", "bonus", "support", "sentry_kills", "sentry_builds", "sentry_destroyed", "dispenser_builds", "teleporter_builds", "teleporter_uses"]:
                c[stat] = as_int(c.get(stat), 0)
            if class_row_has_stats(c):
                normalized_breakdown.append(c)
    p["class_breakdown"] = normalized_breakdown
    # If plugin provides meaningful class breakdown, choose main class by contribution,
    # not by last selected class or an empty warmup/restart round.
    if normalized_breakdown:
        p["class"] = max(normalized_breakdown, key=class_contribution_score).get("class", p.get("class", "Unknown"))
    return p


def first_available_datetime(payload: dict, source_file: Path | None = None) -> str:
    for key in ["exported_at", "created_at", "timestamp", "date", "match_date"]:
        if payload.get(key):
            return str(payload[key])
    if source_file and source_file.exists():
        return datetime.fromtimestamp(source_file.stat().st_mtime).isoformat(timespec="seconds")
    return now_iso()


def normalize_match_container(item: dict, day: int, index: int) -> dict:
    if not isinstance(item, dict):
        item = {}
    if "match" in item:
        match = dict(item.get("match") or {})
        players = [normalize_player(p) for p in item.get("players", [])]
    else:
        match = {k: v for k, v in item.items() if k != "players"}
        players = [normalize_player(p) for p in item.get("players", [])]

    match_id = str(match.get("match_id") or match.get("id") or f"day_{day}_round_{index}")
    match["match_id"] = safe_id(match_id)
    match.setdefault("label", match.get("round") or match.get("round_label") or f"Round {index}")
    match.setdefault("map_name", match.get("map") or match.get("mapName") or "Unknown Map")
    match.setdefault("duration", "-")
    match.setdefault("winner", "-")
    match["teams"] = match.get("teams") or unique_teams(players)

    if "scores" not in match or not isinstance(match.get("scores"), dict):
        score_obj = match.get("score") if isinstance(match.get("score"), dict) else None
        if score_obj:
            match["scores"] = score_obj
        elif match.get("team_a") or match.get("team_b"):
            match["scores"] = {
                str(match.get("team_a", "Team A")): as_int(match.get("team_a_score"), 0),
                str(match.get("team_b", "Team B")): as_int(match.get("team_b_score"), 0),
            }
        else:
            match["scores"] = {team: 0 for team in match["teams"]}
    return {"day": day, "match": match, "players": players}


def normalize_daily_event(payload: dict, source_file: Path | None = None, forced_day: int | None = None) -> dict:
    if not isinstance(payload, dict):
        raise ValueError("Daily Matches JSON root must be an object.")
    exported_at = first_available_datetime(payload, source_file)
    day = int(forced_day or payload.get("day") or 1)
    label = payload.get("label") or payload.get("day_label") or f"Day {day}"
    raw_matches = payload.get("matches")

    if raw_matches is None:
        if "match" in payload:
            raw_matches = [{"match": payload.get("match", {}), "players": payload.get("players", [])}]
        elif "players" in payload:
            raw_matches = [{"match": {k: v for k, v in payload.items() if k not in ("players", "day", "label")}, "players": payload.get("players", [])}]
        else:
            raise ValueError("Daily Matches JSON must contain a 'matches' list generated by the plugin.")
    if not isinstance(raw_matches, list):
        raise ValueError("'matches' must be a list.")
    matches = [normalize_match_container(item, day, i + 1) for i, item in enumerate(raw_matches)]
    return {
        "day": day,
        "label": label,
        "event_id": safe_id(payload.get("event_id") or payload.get("session_id") or f"day_{day}_{Path(source_file).stem if source_file else 'manual'}"),
        "exported_at": exported_at,
        "imported_at": payload.get("imported_at") or now_iso(),
        "source_file": str(source_file) if source_file else payload.get("source_file", "manual_upload"),
        "matches": matches,
    }


def save_daily_event(payload: dict) -> Path:
    day = int(payload.get("day") or 1)
    event_id = safe_id(payload.get("event_id") or f"day_{day}")
    saved_path = DAILY_EVENTS / f"day_{day}_{event_id}.json"
    write_json(saved_path, payload)
    return saved_path


def get_all_daily_events() -> tuple[list[dict], list[str]]:
    files = sorted(DAILY_EVENTS.glob("day_*.json"))
    events: list[dict] = []
    warnings: list[str] = []
    for path in files:
        try:
            events.append(normalize_daily_event(read_json(path, {}), source_file=path))
        except Exception as error:
            warnings.append(f"Skipped {path.name}: {error}")
    if not events and SAMPLE_DAILY.exists():
        try:
            events.append(normalize_daily_event(read_json(SAMPLE_DAILY, {}), source_file=SAMPLE_DAILY))
        except Exception as error:
            warnings.append(f"Sample data skipped: {error}")
    return events, warnings


def get_all_matches() -> tuple[list[dict], list[str]]:
    rows = []
    settings = get_settings()
    show_unknown = as_bool(settings.get("show_unknown_winner_rounds"), False)
    events, warnings = get_all_daily_events()
    for event in events:
        for item in event.get("matches", []):
            raw_match = dict(item["match"])
            if is_unknown_winner(raw_match) and not show_unknown:
                continue
            match = mark_restart_round(raw_match) if show_unknown else raw_match
            players = enrich_players(item.get("players", []))
            rows.append({
                "day": event["day"],
                "event_label": event["label"],
                "exported_at": event.get("exported_at", ""),
                "source_file": event.get("source_file", ""),
                "match": match,
                "players": players,
            })
    rows.sort(key=lambda r: (int(r.get("day") or 0), str(r.get("exported_at") or ""), str(r.get("source_file") or ""), str(r.get("match", {}).get("match_id", ""))))
    return rows, warnings


def group_days(matches: list[dict]) -> list[dict]:
    groups: dict[int, dict] = {}
    for row in matches:
        day = int(row.get("day") or 1)
        if day not in groups:
            groups[day] = {"day": day, "rounds": 0, "maps": [], "winners": [], "matches": []}
        g = groups[day]
        g["matches"].append(row)
        g["rounds"] += 1
        map_name = row["match"].get("map_name", "Unknown")
        winner = row["match"].get("winner", "-")
        if map_name not in g["maps"]:
            g["maps"].append(map_name)
        if winner and winner != "-" and winner not in g["winners"]:
            g["winners"].append(winner)
    return [groups[k] for k in sorted(groups)]


def aggregate_overall(matches: list[dict]) -> dict:
    grouped: dict[str, dict] = {}
    maps: list[str] = []
    for row in matches:
        map_name = row["match"].get("map_name", "Unknown Map")
        if map_name not in maps:
            maps.append(map_name)
        for player in row.get("players", []):
            key = player.get("steam_id") or player.get("name")
            if key not in grouped:
                grouped[key] = {
                    "name": player.get("name", "Unknown Player"),
                    "steam_id": key,
                    "team": "JSON Based",
                    "teams_played": set(),
                    "class": player.get("class", "Unknown"),
                    "classes_played": {},
                    "matches_played": 0,
                    "kills": 0, "deaths": 0, "assists": 0, "headshots": 0,
                    "damage": 0, "healing": 0, "captures": 0, "defenses": 0,
                    "destructions": 0, "dominations": 0, "revenges": 0, "invulns": 0, "teleports": 0, "backstabs": 0, "bonus": 0, "support": 0, "sentry_kills": 0, "sentry_builds": 0, "sentry_destroyed": 0, "dispenser_builds": 0, "teleporter_builds": 0, "teleporter_uses": 0,
                    "class_breakdown": {},
                    "shots_fired": 0, "shots_hit": 0,
                    "accuracy_sum": 0.0, "accuracy_count": 0,
                }
            g = grouped[key]
            g["matches_played"] += 1
            g["teams_played"].add(str(player.get("team", "Unknown")))
            cls = player.get("class", "Unknown")
            g["classes_played"][cls] = g["classes_played"].get(cls, 0) + 1
            for stat in ["kills", "deaths", "assists", "headshots", "damage", "healing", "captures", "defenses", "destructions", "dominations", "revenges", "invulns", "teleports", "backstabs", "bonus", "support", "sentry_kills", "sentry_builds", "sentry_destroyed", "dispenser_builds", "teleporter_builds", "teleporter_uses", "shots_fired", "shots_hit"]:
                g[stat] += int(player.get(stat, 0) or 0)
            for c in player.get("class_breakdown", []) or []:
                cls_name = str(c.get("class") or "Unknown")
                if cls_name not in g["class_breakdown"]:
                    g["class_breakdown"][cls_name] = {"class": cls_name, "kills": 0, "deaths": 0, "assists": 0, "headshots": 0, "damage": 0, "healing": 0, "captures": 0, "defenses": 0, "destructions": 0, "dominations": 0, "revenges": 0, "invulns": 0, "teleports": 0, "backstabs": 0, "bonus": 0, "support": 0, "sentry_kills": 0, "sentry_builds": 0, "sentry_destroyed": 0, "dispenser_builds": 0, "teleporter_builds": 0, "teleporter_uses": 0}
                cg = g["class_breakdown"][cls_name]
                for stat in ["kills", "deaths", "assists", "headshots", "damage", "healing", "captures", "defenses", "destructions", "dominations", "revenges", "invulns", "teleports", "backstabs", "bonus", "support", "sentry_kills", "sentry_builds", "sentry_destroyed", "dispenser_builds", "teleporter_builds", "teleporter_uses"]:
                    cg[stat] += int(c.get(stat, 0) or 0)
            g["accuracy_sum"] += float(player.get("accuracy", 0) or 0)
            g["accuracy_count"] += 1
    players = []
    for g in grouped.values():
        g["teams_played"] = ", ".join(sorted(g["teams_played"])) or "Unknown"
        if g.get("class_breakdown"):
            g["class"] = max(g["class_breakdown"].values(), key=class_contribution_score).get("class", g.get("class", "Unknown"))
        else:
            g["class"] = max(g["classes_played"], key=g["classes_played"].get) if g["classes_played"] else g["class"]
        g["accuracy"] = round((g["shots_hit"] / g["shots_fired"] * 100), 1) if g["shots_fired"] else round(g["accuracy_sum"] / max(1, g["accuracy_count"]), 1)
        g["headshot_rate"] = round((g["headshots"] / max(1, g["kills"])) * 100, 1)
        g["class_breakdown"] = list(g.get("class_breakdown", {}).values())
        for remove in ("classes_played", "accuracy_sum", "accuracy_count"):
            g.pop(remove, None)
        players.append(g)
    enriched = enrich_players(players)
    summary = {
        "total_matches": len(matches),
        "total_players": len(enriched),
        "maps": maps,
        "top_player": enriched[0]["name"] if enriched else "-",
        "top_worthy_score": enriched[0]["worthy_score"] if enriched else 0,
    }
    return {"summary": summary, "players": enriched}


def get_tournament() -> dict:
    load_tournament_from_network_if_newer()
    if not ACTIVE_TOURNAMENT.exists():
        write_json(ACTIVE_TOURNAMENT, {
            "name": "New Tournament",
            "status": "Draft",
            "format": "Daily Match Uploads",
            "days": []
        })
    return read_json(ACTIVE_TOURNAMENT, {}) or {}


def update_tournament_day(payload: dict) -> dict:
    tournament = get_tournament()
    for day_slot in tournament.get("days", []):
        if int(day_slot.get("day", -1)) == int(payload["day"]):
            day_slot["status"] = "Daily Matches JSON Uploaded"
            day_slot["exported_at"] = payload.get("exported_at", "")
            day_slot["source_file"] = payload.get("source_file", "")
            show_unknown = as_bool(get_settings().get("show_unknown_winner_rounds"), False)
            day_slot["events"] = [
                {
                    "match_id": item["match"].get("match_id"),
                    "label": item["match"].get("label", item["match"].get("match_id")),
                    "map_name": item["match"].get("map_name", "-"),
                    "winner": mark_restart_round(item["match"]).get("winner", "-") if show_unknown else item["match"].get("winner", "-"),
                    "teams": item["match"].get("teams", []),
                    "scores": item["match"].get("scores", {}),
                }
                for item in payload.get("matches", [])
                if show_unknown or not is_unknown_winner(item.get("match", {}))
            ]
            write_json(ACTIVE_TOURNAMENT, tournament)
            save_tournament_to_network(tournament)
            break
    return tournament


def save_tournament_to_network(tournament: dict) -> None:
    """Save active tournament to local data and any available network root/data folders."""
    settings = get_settings()
    for root in settings.get("network_roots", []):
        if not root:
            continue
        data_dir = root_subfolder(root, "data")
        try:
            if Path(root).exists():
                data_dir.mkdir(parents=True, exist_ok=True)
                write_json(data_dir / "active_tournament.json", tournament)
        except Exception:
            pass


def load_tournament_from_network_if_newer() -> None:
    """If a network copy exists and is newer than the local tournament, pull it."""
    settings = get_settings()
    candidates = []
    if ACTIVE_TOURNAMENT.exists():
        candidates.append(ACTIVE_TOURNAMENT)
    for root in settings.get("network_roots", []):
        if root:
            p = root_subfolder(root, "data") / "active_tournament.json"
            if p.exists():
                candidates.append(p)
    if not candidates:
        return
    newest = max(candidates, key=lambda p: p.stat().st_mtime)
    if newest != ACTIVE_TOURNAMENT:
        try:
            shutil.copy2(newest, ACTIVE_TOURNAMENT)
        except Exception:
            pass


def copy_newer_json_files(src: Path, dst: Path) -> tuple[int, int]:
    copied = 0
    skipped = 0
    if not src.exists() or not src.is_dir():
        return copied, skipped
    try:
        dst.mkdir(parents=True, exist_ok=True)
    except Exception:
        return copied, skipped
    for src_file in src.glob("*.json"):
        dst_file = dst / src_file.name
        try:
            if (not dst_file.exists()) or src_file.stat().st_mtime > dst_file.stat().st_mtime + 1:
                shutil.copy2(src_file, dst_file)
                copied += 1
            else:
                skipped += 1
        except Exception:
            skipped += 1
    return copied, skipped


def sync_available_network_roots() -> list[dict]:
    """Two-way sync daily/tournament/data JSON files between available network roots."""
    settings = get_settings()
    roots = [Path(r) for r in settings.get("network_roots", []) if r and Path(r).exists() and Path(r).is_dir()]
    results = []
    if len(roots) < 2 or not settings.get("sync_between_available_roots", True):
        return results
    for a in roots:
        for b in roots:
            if a == b:
                continue
            for sub in ["daily", "tournament", "data"]:
                copied, skipped = copy_newer_json_files(a / sub, b / sub)
                results.append({"kind": f"Sync {a.name}/{sub} → {b.name}/{sub}", "path": str(b / sub), "available": True, "imported": copied, "skipped": skipped, "message": f"Copied {copied}, skipped {skipped}."})
    return results


def scan_json_folder(folder_value: str, folder_kind: str) -> dict:
    result = {"path": folder_value, "kind": folder_kind, "available": False, "imported": 0, "skipped": 0, "message": ""}
    if not folder_value:
        result["message"] = "Path is empty."
        return result
    folder = Path(folder_value)
    if not folder.exists() or not folder.is_dir():
        result["message"] = "Path is not available on this machine."
        return result
    result["available"] = True
    json_files = sorted(folder.glob("*.json"), key=lambda p: p.stat().st_mtime)
    for path in json_files:
        try:
            payload = normalize_daily_event(read_json(path, {}), source_file=path)
            save_daily_event(payload)
            update_tournament_day(payload)
            result["imported"] += 1
        except Exception:
            result["skipped"] += 1
    result["message"] = f"Imported {result['imported']} JSON file(s), skipped {result['skipped']}."
    return result


def scan_network_paths() -> list[dict]:
    settings = get_settings()
    results: list[dict] = []
    if settings.get("sync_between_available_roots", True):
        results.extend(sync_available_network_roots())
    for index, root_value in enumerate(settings.get("network_roots", []), start=1):
        if not root_value:
            results.append({"path": "", "kind": f"Network Root {index}", "available": False, "imported": 0, "skipped": 0, "message": "Path is empty."})
            continue
        root = Path(root_value)
        if not root.exists() or not root.is_dir():
            results.append({"path": root_value, "kind": f"Network Root {index}", "available": False, "imported": 0, "skipped": 0, "message": "Root path is not available on this machine."})
            continue
        # Expected structure: <root>/daily, <root>/tournament, <root>/data
        results.append(scan_json_folder(str(root / "daily"), f"Root {index} / daily"))
        results.append(scan_json_folder(str(root / "tournament"), f"Root {index} / tournament"))
        data_tournament = root / "data" / "active_tournament.json"
        if data_tournament.exists():
            try:
                shutil.copy2(data_tournament, ACTIVE_TOURNAMENT)
                results.append({"path": str(data_tournament), "kind": f"Root {index} / data", "available": True, "imported": 1, "skipped": 0, "message": "Loaded tournament data."})
            except Exception as error:
                results.append({"path": str(data_tournament), "kind": f"Root {index} / data", "available": True, "imported": 0, "skipped": 1, "message": str(error)})
    settings["last_scan_at"] = now_iso()
    settings["last_scan_summary"] = results
    write_json(SETTINGS_FILE, settings)
    write_json(SCAN_STATE_FILE, {"last_scan_at": settings["last_scan_at"], "results": results})
    return results


@app.get("/")
def index():
    return FileResponse(FRONTEND / "index.html")


@app.get("/favicon.ico")
def favicon():
    return Response(status_code=204)


@app.get("/api/dashboard")
def dashboard():
    settings = get_settings()
    scan_results: list[dict] = []
    if settings.get("auto_load_on_launch"):
        scan_results = scan_network_paths()
    matches, warnings = get_all_matches()
    overall = aggregate_overall(matches)
    return {
        "overall": overall,
        "matches": matches,
        "days": group_days(matches),
        "tournament": get_tournament(),
        "settings": get_settings(),
        "scan_results": scan_results,
        "warnings": warnings,
    }


@app.post("/api/daily/upload")
async def upload_daily_json(file: UploadFile = File(...), day: int = Form(1)):
    if not file.filename.lower().endswith(".json"):
        return JSONResponse({"error": "Please upload a .json file."}, status_code=400)
    raw = await file.read()
    try:
        payload = normalize_daily_event(json.loads(raw.decode("utf-8")), forced_day=int(day or 1))
    except Exception as error:
        return JSONResponse({"error": f"Invalid Daily Matches JSON: {error}"}, status_code=400)

    save_daily_event(payload)
    tournament = update_tournament_day(payload)
    matches, warnings = get_all_matches()
    overall = aggregate_overall(matches)
    return {"ok": True, "uploaded_day": payload["day"], "matches": matches, "days": group_days(matches), "overall": overall, "tournament": tournament, "settings": get_settings(), "warnings": warnings}


@app.post("/api/tournament/create")
def create_tournament(payload: dict = Body(...)):
    name = (payload.get("name") or "New Tournament").strip()
    days_count = int(payload.get("days_count") or 1)
    start_date = payload.get("start_date", "")
    tournament = {
        "name": name,
        "status": "Created",
        "format": "Daily Match Uploads",
        "start_date": start_date,
        "days": [
            {"day": index + 1, "label": f"Day {index + 1}", "date": "", "status": "Waiting for Daily Matches JSON", "events": []}
            for index in range(days_count)
        ],
    }
    write_json(ACTIVE_TOURNAMENT, tournament)
    save_tournament_to_network(tournament)
    return {"ok": True, "tournament": tournament}


@app.get("/api/tournament")
def tournament():
    return get_tournament()


@app.get("/api/settings")
def settings():
    return get_settings()


@app.post("/api/settings")
def update_settings(payload: dict = Body(...)):
    settings = save_settings(payload)
    return {"ok": True, "settings": settings}


@app.post("/api/settings/scan")
def scan_settings_paths():
    results = scan_network_paths()
    matches, warnings = get_all_matches()
    overall = aggregate_overall(matches)
    return {"ok": True, "scan_results": results, "matches": matches, "days": group_days(matches), "overall": overall, "tournament": get_tournament(), "settings": get_settings(), "warnings": warnings}


@app.get("/api/export/excel")
def export_excel():
    matches, _warnings = get_all_matches()
    overall = aggregate_overall(matches)
    summary = overall["summary"]
    out_path = EXPORTS / "tf2_statforge_overall_report.xlsx"
    build_match_excel(out_path, {"map_name": "Overall", "summary": summary}, overall["players"])
    return FileResponse(
        out_path,
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        filename=out_path.name,
    )


if __name__ == "__main__":
    uvicorn.run("app:app", host="127.0.0.1", port=8000, reload=False, app_dir=str(Path(__file__).parent))
