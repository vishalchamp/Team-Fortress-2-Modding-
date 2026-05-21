import json
from pathlib import Path
from typing import Any


def load_json(path: Path) -> Any:
    with path.open("r", encoding="utf-8") as f:
        return json.load(f)


def load_players(path: Path):
    return load_json(path)["players"]


def load_match(path: Path):
    return load_json(path)


def load_tournament(path: Path):
    return load_json(path)
