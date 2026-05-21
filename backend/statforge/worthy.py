from __future__ import annotations
from typing import Dict, List


def clamp(value: float, minimum: float = 0, maximum: float = 100) -> float:
    return max(minimum, min(maximum, value))


def class_weights(player_class: str) -> Dict[str, float]:
    cls = (player_class or "").lower()
    if cls == "medic":
        return {"damage": 0.06, "accuracy": 0.04, "headshots": 0.02, "objective": 0.13, "survival": 0.18, "support": 0.47, "consistency": 0.10}
    if cls == "engineer":
        return {"damage": 0.13, "accuracy": 0.06, "headshots": 0.03, "objective": 0.20, "survival": 0.14, "support": 0.34, "consistency": 0.10}
    if cls in {"scout", "spy"}:
        return {"damage": 0.20, "accuracy": 0.14, "headshots": 0.10, "objective": 0.25, "survival": 0.11, "support": 0.10, "consistency": 0.10}
    if cls == "sniper":
        return {"damage": 0.20, "accuracy": 0.22, "headshots": 0.25, "objective": 0.08, "survival": 0.12, "support": 0.03, "consistency": 0.10}
    return {"damage": 0.25, "accuracy": 0.15, "headshots": 0.15, "objective": 0.15, "survival": 0.10, "support": 0.10, "consistency": 0.10}


def worthy_title(score: float) -> str:
    if score >= 90: return "Absolute Legend"
    if score >= 80: return "Server Carry"
    if score >= 70: return "Worthy Warrior"
    if score >= 60: return "Decent Fighter"
    if score >= 50: return "Needs Warmup"
    if score >= 35: return "Panic Mode Player"
    return "Respawn Enjoyer"


def impact_title(player: Dict, scores: Dict[str, float]) -> str:
    cls = (player.get("class") or "").lower()
    if cls == "medic":
        if scores["support"] >= 75: return "Team Lifeline"
        return "Support Anchor"
    if cls == "engineer":
        if scores["objective"] >= 65 or scores["support"] >= 65: return "Base Builder"
        return "Utility Anchor"
    if cls == "sniper":
        if scores["headshots"] >= 65: return "Precision Threat"
        return "Sightline Pressure"
    if cls == "scout":
        if scores["objective"] >= 65: return "Objective Runner"
        return "Speed Pressure"
    if cls == "spy":
        return "Backline Disruptor"
    if scores["damage"] >= max(scores.values()) - 1: return "Damage Driver"
    if scores["objective"] >= max(scores.values()) - 1: return "Objective Worker"
    if scores["support"] >= max(scores.values()) - 1: return "Team Support"
    return worthy_title(sum(scores.values()) / max(1, len(scores)))


def impact_reason(player: Dict, scores: Dict[str, float], worthy_score: float) -> str:
    cls = player.get("class", "Unknown")
    if cls == "Medic":
        return f"Role-aware score: healing and assists matter more here. {player.get('healing',0)} healing, {player.get('assists',0)} assists, survival contribution included."
    if cls == "Engineer":
        return f"Role-aware score: utility, objective work, defenses, and team support are valued. {player.get('defenses',0)} defenses, {player.get('captures',0)} captures."
    if cls == "Sniper":
        return f"Role-aware score: precision is valued. {player.get('headshots',0)} headshots and {player.get('accuracy',0)}% accuracy."
    if cls in {"Scout", "Spy"}:
        return f"Role-aware score: pressure, objective work, and survival are valued, not only K/D."
    return f"Role-aware score: combat, objective, survival, support, and consistency all contributed to this {round(worthy_score,1)}/100 result."


def compute_worthy(player: Dict) -> Dict:
    kills = player.get("kills", 0)
    deaths = max(1, player.get("deaths", 0))
    damage = player.get("damage", 0)
    healing = player.get("healing", 0)
    assists = player.get("assists", 0)
    captures = player.get("captures", 0)
    defenses = player.get("defenses", 0)
    destructions = player.get("destructions", player.get("destruction", 0))
    dominations = player.get("dominations", 0)
    revenges = player.get("revenges", 0)
    invulns = player.get("invulns", 0)
    teleports = player.get("teleports", player.get("teleporter_uses", 0))
    backstabs = player.get("backstabs", 0)
    sentry_kills = player.get("sentry_kills", 0)
    sentry_builds = player.get("sentry_builds", 0)
    accuracy = player.get("accuracy", 0)
    headshot_rate = player.get("headshot_rate", 0)

    scores = {
        "damage": clamp((kills * 5) + (damage / 150) + destructions * 4 + dominations * 3 + backstabs * 5 + sentry_kills * 4),
        "accuracy": clamp(accuracy * 1.8),
        "headshots": clamp(headshot_rate * 2.2),
        "objective": clamp((captures * 18) + (defenses * 12) + destructions * 6 + revenges * 3),
        "survival": clamp((kills / deaths) * 45),
        "support": clamp((healing / 250) + (assists * 7) + teleports * 3 + invulns * 8 + sentry_builds * 5),
        "consistency": clamp(60 + ((kills + assists) - deaths) * 2),
    }
    weights = class_weights(player.get("class", ""))
    worthy_score = sum(scores[key] * weights[key] for key in scores)
    player["radar"] = {
        "Aim": round(scores["accuracy"]),
        "Damage": round(scores["damage"]),
        "Survival": round(scores["survival"]),
        "Teamwork": round(scores["support"]),
        "Objective": round(scores["objective"]),
        "Consistency": round(scores["consistency"]),
    }
    player["worthy_score"] = round(clamp(worthy_score), 1)
    player["worthy_title"] = worthy_title(worthy_score)
    player["impact_title"] = impact_title(player, scores)
    player["impact_reason"] = impact_reason(player, scores, worthy_score)
    player["funny_verdict"] = player["impact_reason"]
    # Also compute role scores for each class the player used during the round/session.
    breakdown = []
    for item in player.get("class_breakdown", []) or []:
        c = dict(item)
        c.setdefault("name", player.get("name", ""))
        c.setdefault("steam_id", player.get("steam_id", ""))
        c.setdefault("accuracy", 0)
        c.setdefault("shots_fired", 0)
        c.setdefault("shots_hit", 0)
        if not c.get("accuracy") and c.get("shots_fired"):
            c["accuracy"] = round((c.get("shots_hit", 0) / max(1, c.get("shots_fired", 0))) * 100, 1)
        total_k = max(1, c.get("kills", 0))
        c["headshot_rate"] = round((c.get("headshots", 0) / total_k) * 100, 1)
        breakdown.append(compute_worthy(c) if c is not player else c)
    player["class_breakdown"] = sorted(breakdown, key=lambda row: row.get("worthy_score", 0), reverse=True)
    return player


def enrich_players(players: List[Dict]) -> List[Dict]:
    return sorted([compute_worthy(dict(p)) for p in players], key=lambda p: p["worthy_score"], reverse=True)


def build_worthy_comparison(players: List[Dict]) -> Dict:
    enriched = enrich_players(players)
    if not enriched:
        return {"average": 0, "top_player": None, "players": []}
    avg = round(sum(p["worthy_score"] for p in enriched) / len(enriched), 1)
    top = enriched[0]
    compared = []
    for p in enriched:
        compared.append({
            "steam_id": p["steam_id"], "name": p["name"], "team": p["team"], "class": p["class"],
            "worthy_score": p["worthy_score"], "impact_title": p.get("impact_title"),
            "vs_average": round(p["worthy_score"] - avg, 1), "vs_top": round(p["worthy_score"] - top["worthy_score"], 1),
            "verdict": "Above lobby average" if p["worthy_score"] >= avg else "Below lobby average",
        })
    return {"average": avg, "top_player": top, "players": compared}
