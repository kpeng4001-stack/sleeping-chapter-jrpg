"""Read project tables for validation, content tools and regression tests."""

from collections.abc import Iterable
import json
import re
from pathlib import Path

TABLES = (
    "journey",
    "characters", "shops", "audio", "town_life", "path_actions", "npcs",
    "rooms", "interactables", "dialogues", "books", "skits", "codex",
    "items", "skills", "enemies", "battle_rules", "encounters",
)
REGIONAL = ("rooms", "interactables", "dialogues")


def region_dirs(root: Path) -> dict[str, str]:
    regions = {}
    for folder in sorted((root / "data/regions").glob("*")):
        if folder.is_dir():
            if not re.fullmatch(r"[a-z][a-z0-9_]*", folder.name):
                raise ValueError(f"Invalid region ID: {folder}")
            regions[folder.name] = folder.relative_to(root).as_posix()
    if not regions:
        raise ValueError("No regional tables under data/regions")
    return regions


def _unique_fields(pairs: list[tuple[str, object]]) -> dict:
    record = {}
    for key, value in pairs:
        if key in record:
            raise ValueError(f"duplicate JSON key {key!r}")
        record[key] = value
    return record


def read_json(path: Path) -> dict:
    try:
        return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=_unique_fields)
    except (OSError, ValueError) as exc:
        raise ValueError(f"{path}: {exc}") from exc


def load_table(root: Path, name: str) -> dict:
    if name not in REGIONAL:
        return read_json(root / "data" / f"{name}.json")
    merged = {}
    origins = {}
    for region, directory in region_dirs(root).items():
        path = root / directory / f"{name}.json"
        document = read_json(path)
        if not isinstance(document, dict) or document.keys() != {name} or not isinstance(document[name], dict):
            raise ValueError(f"{path}: expected a single '{name}' object")
        for key, record in document[name].items():
            if key in merged:
                raise ValueError(f"{path}: duplicate {name} ID '{key}' also in {origins[key]}")
            if not isinstance(record, dict) or record.get("id") != key:
                raise ValueError(f"{path}: invalid record '{key}'")
            if name == "rooms" and record.get("region") != region:
                raise ValueError(f"{path}: room '{key}' must belong to '{region}'")
            merged[key] = record
            origins[key] = path
    return {name: merged}


def load_tables(root: Path, names: Iterable[str] = TABLES) -> dict[str, dict]:
    return {name: load_table(root, name) for name in names}
