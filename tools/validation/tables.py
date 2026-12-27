"""Read project tables for validation, content tools and regression tests."""

from collections.abc import Iterable
import json
import math
import re
from pathlib import Path

TABLES = (
    "journey", "tutorials",
    "characters", "shops", "audio", "town_life", "path_actions", "npcs",
    "rooms", "interactables", "dialogues", "books", "skits", "codex",
    "items", "skills", "enemies", "battle_rules", "encounters",
)
REGIONAL = ("rooms", "interactables", "dialogues")
MAX_EXACT_INTEGER = (1 << 53) - 1
MAX_JSON_DEPTH = 512
INVALID_TEXT = re.compile(r"[\x00\ud800-\udfff]")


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


def _integer(token: str) -> int:
    value = int(token)
    if abs(value) > MAX_EXACT_INTEGER:
        raise ValueError("integer outside the exact Godot JSON range")
    return value


def _decimal(token: str) -> float:
    value = float(token)
    if not math.isfinite(value) or abs(value) > MAX_EXACT_INTEGER:
        raise ValueError("non-finite or out-of-range JSON number")
    if value == 0 and re.search("[1-9]", token.lower().partition("e")[0]):
        raise ValueError("JSON number underflows to zero")
    return value


def _check_tree(root: object, escapes: bool) -> None:
    pending = [(root, 1)]
    while pending:
        value, depth = pending.pop()
        if depth > MAX_JSON_DEPTH:
            raise ValueError("JSON exceeds the nesting limit")
        if isinstance(value, dict):
            if escapes and any(map(INVALID_TEXT.search, value)):
                raise ValueError("NUL or unpaired surrogate in JSON key")
            value = value.values()
        elif not isinstance(value, list):
            value = (value,)
        for child in value:
            if isinstance(child, (dict, list)):
                pending.append((child, depth + 1))
            elif escapes and isinstance(child, str) and INVALID_TEXT.search(child):
                raise ValueError("NUL or unpaired surrogate in JSON string")


def read_json(path: Path) -> dict:
    try:
        source = path.read_text(encoding="utf-8")
        data = json.loads(source, object_pairs_hook=_unique_fields,
                          parse_int=_integer, parse_float=_decimal, parse_constant=_decimal)
        # Strict UTF-8 and JSON already reject raw surrogates and NUL. Escapes need a decoded check.
        _check_tree(data, r"\u" in source)
        return data
    except (OSError, ValueError, RecursionError) as exc:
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
