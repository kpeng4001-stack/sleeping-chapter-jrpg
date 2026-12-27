"""Cross-check the runtime table registry and validate state-changing interaction data."""

from collections import Counter
from pathlib import Path
import re

from .tables import REGIONAL, region_dirs

ACTION_FIELDS = {
    "handover": {"id", "requires_flag", "key", "rewards"},
    "add_item": {"id", "qty"}, "add_gold": {"amount"}, "add_map_progress": {"region", "amount"},
    "recover_party": set(), "set_flag": {"key", "value"}, "toast": {"text"},
    "unlock_book": {"id"}, "unlock_skit": {"id"}, "unlock_codex": {"id"},
}
COUNTS = {"inspect_count_eq", "inspect_count_gte", "min_explored_objects"}


def check_registry(root: Path, tables: list[str] | tuple[str, ...]) -> list[str]:
    errors = []
    expected = {key: f"data/{key}.json" for key in tables if key not in REGIONAL}
    regional = [name for name in tables if name in REGIONAL]
    try:
        directories = region_dirs(root) if regional else {}
    except ValueError as exc:
        return [f"[Tables] {exc}"]
    shards = {f"{folder}/{name}.json" for folder in directories.values() for name in regional}
    actual = {p.relative_to(root).as_posix() for p in (root / "data").rglob("*.json")}
    for path in sorted(actual - set(expected.values()) - shards - {"data/asset_manifest.json"}):
        errors.append(f"[Tables] {path}: not registered for loading or validation")
    source = (root / "autoload/data_manager.gd").read_text(encoding="utf8")
    paths = Counter(re.findall(r'"(\w+)"\s*:\s*"res://(data/[^"]+\.json)"', source))
    folders = re.findall(r'"(\w+)"\s*:\s*"res://(data/regions/\w+)"', source)
    if folders != list(directories.items()):
        errors.append(f"[Tables] REGION_DIRS {folders} must match {list(directories.items())}")
    bindings = Counter(re.findall(r"^\s*(\w+) = regional\.(\w+)$", source, re.M))
    sections = Counter(re.findall(r'_load_section\(\s*"(\w+)"\s*,\s*"(\w+)"\s*\)', source))
    for label, found, wanted in (
        ("DATA_PATHS", paths, Counter(expected.items())),
        ("regional", bindings, Counter((k, k) for k in regional)),
        ("_load_section", sections, Counter((k, "entries" if k == "codex" else k) for k in expected)),
    ):
        for pair in sorted(found.keys() | wanted.keys()):
            if found[pair] != wanted[pair]:
                errors.append(f"[Tables] {label}{pair}: found {found[pair]}, expected {wanted[pair]}")
    return errors


def check_interactions(data: dict) -> list[str]:
    errors = []
    regions = {room["region"] for room in data["rooms"]["rooms"].values() if isinstance(room.get("region"), str)}

    items = data.get("items", {}).get("items", {})

    def fail(path: str, reason: str) -> None:
        errors.append(f"[Contract] {path}: {reason}")

    def condition(obj: object, path: str) -> None:
        if not isinstance(obj, dict) or obj.keys() - COUNTS - {"flag", "equals", "has_item"}:
            fail(path, f"unknown or invalid condition {obj!r}")
            return
        if "has_item" in obj and (not isinstance(obj["has_item"], str) or obj["has_item"] not in items):
            fail(path, "has_item must reference a known item")
        if "equals" in obj and ("flag" not in obj or type(obj["equals"]) is not bool):
            fail(path, "equals requires a flag and a boolean")
        for key in COUNTS & obj.keys():
            if type(obj[key]) is not int or obj[key] < 0:
                fail(path, f"{key} must be a nonnegative integer")
        if "inspect_count_eq" in obj and "inspect_count_gte" in obj:
            eq, minimum = obj["inspect_count_eq"], obj["inspect_count_gte"]
            if type(eq) is int and type(minimum) is int and eq < minimum:
                fail(path, "contradictory inspection counts")

    def action(obj: object, path: str) -> None:
        kind = obj.get("type") if isinstance(obj, dict) else None
        if not isinstance(kind, str) or kind not in ACTION_FIELDS:
            fail(path, f"unknown action {kind!r}")
            return
        extra = obj.keys() - ACTION_FIELDS[kind] - {"type"}
        if extra:
            fail(path, f"unexpected {kind} fields {sorted(extra)}")
        if kind == "handover":
            required = obj.get("requires_flag")
            if not isinstance(required, str) or not required or required == obj.get("key"):
                fail(path, "handover requires distinct prerequisite and completion flags")
            rewards = obj.get("rewards")
            if not isinstance(rewards, list) or not rewards:
                fail(path, "handover requires a nonempty reward list")
                return
            for i, reward in enumerate(rewards):
                where = f"{path}.rewards[{i}]"
                if not isinstance(reward, dict) or reward.get("type") not in ("add_item", "add_gold"):
                    fail(where, "handover only awards items or gold")
                else:
                    action(reward, where)
        if kind in ("handover", "add_item") and (not isinstance(obj.get("id"), str) or obj["id"] not in items):
            fail(path, "unknown item")
        if kind == "add_item" and (type(obj.get("qty", 1)) is not int or obj.get("qty", 1) < 1):
            fail(path, "qty must be a positive integer")
        if kind in {"add_gold", "add_map_progress"}:
            if type(obj.get("amount")) is not int or obj["amount"] <= 0:
                fail(path, "amount must be a positive integer")
        if kind == "add_map_progress" and ("region" in obj and str(obj["region"]) not in regions):
            fail(path, "unknown region")
        if kind == "toast" and (not isinstance(obj.get("text"), str) or not obj["text"].strip()):
            fail(path, "empty toast")
        for key in ("id", "key"):
            if key in ACTION_FIELDS[kind] and not isinstance(obj.get(key), str):
                fail(path, f"missing or invalid {key}")

    def visit(obj: object, path: str) -> None:
        if isinstance(obj, list):
            for i, child in enumerate(obj):
                visit(child, f"{path}[{i}]")
        elif isinstance(obj, dict):
            for key, child in obj.items():
                if key == "condition":
                    condition(child, path)
                elif key == "actions":
                    if not isinstance(child, list):
                        fail(path, "actions must be an array")
                    else:
                        for i, effect in enumerate(child):
                            action(effect, f"{path}.actions[{i}]")
                elif isinstance(child, (list, dict)):
                    visit(child, f"{path}.{key}")

    for table in ("rooms", "interactables", "dialogues", "skits", "path_actions"):
        visit(data[table][table], table)
    return errors
