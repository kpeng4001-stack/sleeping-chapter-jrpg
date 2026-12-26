"""Read project tables for validation, content tools and regression tests."""

from collections.abc import Iterable
import json
from pathlib import Path

TABLES = (
    "characters", "shops", "audio", "town_life", "path_actions", "npcs",
    "rooms", "interactables", "dialogues", "books", "skits", "codex",
    "items", "skills", "enemies", "battle_rules", "encounters",
)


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
    return read_json(root / "data" / f"{name}.json")


def load_tables(root: Path, names: Iterable[str] = TABLES) -> dict[str, dict]:
    return {name: load_table(root, name) for name in names}
