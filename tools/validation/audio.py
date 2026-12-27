"""Audio asset, routing and mix contracts for the main scene."""

import math
from pathlib import Path
import re

CHANNELS = {"music", "ambience", "effects", "dialogue"}
BUILTIN_CUES = set("""
    cursor confirm cancel page_turn toast type_raine type_hilda type_narrator
    shield_hit shield_break boost_up coin heal equip bridge wind_dial door
    guard impact swing step_grass victory save invalid forge alchemy quill
""".split())


def check(data: dict, root: Path) -> list[str]:
    cfg = data["audio"]["audio"]
    errors = []

    def require(ok, field):
        if not ok:
            errors.append(f"[Audio] Invalid or missing audio.{field}")

    def number(value, low, high):
        return type(value) in (int, float) and low <= value <= high and math.isfinite(value)

    for name in ("levels", "tracks", "ambience", "sfx", "zones", "rooms", "encounters", "story", "skills", "weapons"):
        require(isinstance(cfg.get(name), dict), name)
    if errors:
        return errors

    require(cfg["levels"].keys() == CHANNELS, "levels")
    for key, value in cfg["levels"].items():
        require(type(value) is int and 0 <= value <= 100, f"levels.{key}")
    require(number(cfg.get("fade_seconds"), 0.01, 10), "fade_seconds")
    require(number(cfg.get("duck_db"), -60, 0), "duck_db")
    require(number(cfg.get("victory_duck_db"), -60, 0), "victory_duck_db")
    require(number(cfg.get("typing_interval"), 0.05, 0.5), "typing_interval")
    require(number(cfg.get("clause_pause"), 0, 0.3), "clause_pause")
    for key in ("target_delay", "bridge_delay"):
        require(number(cfg.get(key), 0.01, 1), key)
    require(number(cfg.get("step_distance"), 1, 1024), "step_distance")

    for section, folder, ext in (("sfx", "sfx", "wav"), ("tracks", "bgm", "ogg"), ("ambience", "ambience", "ogg")):
        for key, entry in cfg[section].items():
            field = f"{section}.{key}"
            require(bool(key), field)
            if section != "sfx":
                if not isinstance(entry, dict):
                    require(False, field)
                    continue
                require(number(entry.get("gain_db"), -80, 0), field + ".gain_db")
                entry = entry.get("path")
            pattern = rf"res://assets/audio/{folder}/(?:[\w-]+/)*[\w-]+\.{ext}"
            if not isinstance(entry, str) or not re.fullmatch(pattern, entry):
                require(False, field + ".path")
                continue
            path = root / entry.removeprefix("res://")
            require(path.is_file() and path.stat().st_size > 0, field + ".path")
            if ext == "ogg":
                sidecar = Path(str(path) + ".import")
                require(sidecar.is_file() and "loop=true" in sidecar.read_text().splitlines(), field + ".loop")

    cues = cfg["sfx"]
    for key in sorted(BUILTIN_CUES - cues.keys()):
        require(False, f"sfx.{key}")
    for key, zone in cfg["zones"].items():
        field = f"zones.{key}"
        if not isinstance(zone, dict):
            require(False, field)
            continue
        for name, table in (("music", "tracks"), ("ambience", "ambience")):
            value = zone.get(name)
            require(isinstance(value, str) and (value in cfg[table] or (name == "ambience" and value == "")), field + "." + name)
        require(type(zone.get("indoor")) is bool, field + ".indoor")
        steps = zone.get("steps")
        require(isinstance(steps, list) and steps and all(isinstance(s, str) and s in cues for s in steps), field + ".steps")

    rooms = data["rooms"]["rooms"]
    for key in sorted(rooms.keys() - cfg["rooms"].keys()):
        require(False, f"rooms.{key}")
    weapons = {actor["weapon_type"] for actor in data["characters"]["characters"].values()}
    for name, source, target in (
        ("rooms", rooms, cfg["zones"]),
        ("story", data["dialogues"]["dialogues"], cfg["tracks"]),
        ("encounters", data["encounters"]["encounters"], cfg["tracks"]),
        ("skills", data["skills"]["skills"], cues),
        ("weapons", weapons, cues),
    ):
        for key, value in cfg[name].items():
            require(key in source and isinstance(value, str) and value in target, f"{name}.{key}")
    default = cfg.get("battle_default")
    require(isinstance(default, str) and default in cfg["tracks"], "battle_default")

    def check_lines(value, field):
        if isinstance(value, list):
            for i, child in enumerate(value):
                check_lines(child, f"{field}[{i}]")
        elif isinstance(value, dict):
            if "sfx" in value:
                require(isinstance(value["sfx"], str) and value["sfx"] in cues, field + ".sfx")
            if "sfx_at" in value:
                anchor = value["sfx_at"]
                text = value.get("text")
                visible = re.sub(r"\[/?[a-z][^\]\n]*\]", "", text) if isinstance(text, str) else ""
                require("sfx" in value and isinstance(anchor, str) and anchor.strip()
                        and visible.count(anchor) == 1, field + ".sfx_at")
            if "sfx_db" in value:
                require("sfx" in value and number(value["sfx_db"], -60, 0), field + ".sfx_db")
            for key, child in value.items():
                check_lines(child, field + "." + key)

    for section in ("dialogues", "skits", "npcs", "interactables", "path_actions"):
        check_lines(data[section][section], section)
    return errors
