"""Audio asset, routing and mix contracts for the main scene."""

import math
from pathlib import Path
import re

CHANNELS = {"music", "ambience", "effects", "dialogue"}
BUILTIN_CUES = set("""
    cursor confirm cancel page_turn toast type_raine type_hilda type_narrator
    shield_hit shield_break boost_up coin heal equip bridge wind_dial door
    guard impact swing step_grass victory save invalid forge alchemy quill pipe_call pipe_last lid_reply
""".split())


def check(data: dict, root: Path) -> list[str]:
    cfg = data["audio"]["audio"]
    errors = []

    def require(ok, field):
        if not ok:
            errors.append(f"[Audio] Invalid or missing audio.{field}")

    def number(value, low, high):
        return type(value) in (int, float) and low <= value <= high and math.isfinite(value)

    for name in ("levels", "tracks", "score", "ambience", "sfx", "night", "zones", "rooms", "battle_rooms", "encounters", "story", "skills", "weapons"):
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
                allowed = {"path", "gain_db"}
                if section == "tracks":
                    allowed.update(("bpm", "downbeat"))
                require(entry.keys() <= allowed, field)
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

    night = cfg["night"]
    require(night.keys() == {"start", "end", "fade_seconds", "music", "ambience"}, "night")
    start, end = night.get("start"), night.get("end")
    require(type(start) is int and type(end) is int and 0 < end < start < 1440, "night.hours")
    clock = data["town_life"]["town_life"]
    require((start, end) == (clock.get("night_start"), clock.get("day_start")), "night.clock")
    require(number(night.get("fade_seconds"), 0.01, 10), "night.fade_seconds")
    for name, library in (("music", cfg["tracks"]), ("ambience", cfg["ambience"])):
        routes = night.get(name)
        if not isinstance(routes, dict):
            require(False, f"night.{name}")
            continue
        for source, target in routes.items():
            require(source in library and isinstance(target, str) and target in library and source != target,
                    f"night.{name}.{source}")

    cues = cfg["sfx"]
    environments = set()
    for key in sorted(BUILTIN_CUES - cues.keys()):
        require(False, f"sfx.{key}")
    for key, zone in cfg["zones"].items():
        field = f"zones.{key}"
        if not isinstance(zone, dict):
            require(False, field)
            continue
        require(zone.keys() == {"music", "ambience", "steps", "indoor"}, field)
        if isinstance(zone.get("ambience"), str):
            environments.add(zone["ambience"])
        for name, table in (("music", "tracks"), ("ambience", "ambience")):
            value = zone.get(name)
            require(isinstance(value, str) and (value in cfg[table] or (name == "ambience" and value == "")), field + "." + name)
        require(type(zone.get("indoor")) is bool, field + ".indoor")
        steps = zone.get("steps")
        require(isinstance(steps, list) and steps and all(isinstance(s, str) and s in cues for s in steps), field + ".steps")

    prelude = cfg.get("prelude_zone")
    require(isinstance(prelude, str) and prelude in cfg["zones"], "prelude_zone")
    if isinstance(night.get("ambience"), dict):
        environments.update(k for k in night["ambience"].values() if isinstance(k, str))
    for key in sorted(cfg["ambience"].keys() - environments):
        require(False, f"ambience.{key}.route")
    rooms = data["rooms"]["rooms"]
    for key in sorted(rooms.keys() - cfg["rooms"].keys()):
        require(False, f"rooms.{key}")
    for key in sorted(data["skills"]["skills"].keys() - cfg["skills"].keys()):
        require(False, f"skills.{key}")
    weapons = {actor["weapon_type"] for actor in data["characters"]["characters"].values()}
    for name, source, target in (
        ("rooms", rooms, cfg["zones"]),
        ("battle_rooms", rooms, cfg["tracks"]),
        ("story", data["dialogues"]["dialogues"], cfg["tracks"]),
        ("encounters", data["encounters"]["encounters"], cfg["tracks"]),
        ("skills", data["skills"]["skills"], cues),
        ("weapons", weapons, cues),
    ):
        for key, value in cfg[name].items():
            require(key in source and isinstance(value, str) and value in target, f"{name}.{key}")
    default = cfg.get("battle_default")
    require(isinstance(default, str) and default in cfg["tracks"], "battle_default")

    regional = cfg["battle_rooms"]
    encounters = data["encounters"]["encounters"]
    for key, room in rooms.items():
        if isinstance(room, dict) and room.get("encounters"):
            require(key in regional, f"battle_rooms.{key}")

    shared = [default, *regional.values(), *cfg["story"].values()]
    paths = {key: track.get("path") for key, track in cfg["tracks"].items() if isinstance(track, dict)}
    recordings = list(paths.values())
    for key, path in paths.items():
        require(recordings.count(path) == 1, f"tracks.{key}.path")
    overrides = list(cfg["encounters"].values())
    for key, encounter in encounters.items():
        if isinstance(encounter, dict) and ("story" in encounter or encounter.get("can_escape") is False):
            theme = cfg["encounters"].get(key)
            require(isinstance(theme, str) and theme in paths and theme not in shared
                    and overrides.count(theme) == 1 and recordings.count(paths[theme]) == 1, f"encounters.{key}")

    registry = (root / "docs/flag_registry.md").read_text()
    flags = set(re.findall(r"^\| `(flag_[a-z0-9_]+)` \|", registry, re.MULTILINE))
    leads = {z["music"] for key, z in cfg["zones"].items() if key != prelude
             and isinstance(z, dict) and isinstance(z.get("music"), str)}
    routes = night.get("music")
    if isinstance(routes, dict):
        leads.update(k for k in routes.values() if isinstance(k, str))
    battles = {k for k in [default, *regional.values(), *cfg["encounters"].values()] if isinstance(k, str)}
    tracks = cfg["tracks"]
    stems = set()
    for key, entry in tracks.items():
        if not isinstance(entry, dict):
            continue
        if "bpm" in entry:
            stems.add(key)
            require(number(entry["bpm"], 40, 240), f"tracks.{key}.bpm")
        if "downbeat" in entry:
            require(number(entry["downbeat"], 0, 6), f"tracks.{key}.downbeat")
    used = leads | battles | {k for k in cfg["story"].values() if isinstance(k, str)}
    if isinstance(prelude, str) and isinstance(cfg["zones"].get(prelude), dict):
        theme = cfg["zones"][prelude].get("music")
        if isinstance(theme, str):
            used.add(theme)
    overture = cfg.get("opening_track")
    if isinstance(overture, str) and overture in tracks and overture not in used | stems:
        used.add(overture)
    else:
        require(False, "opening_track")
    for key in sorted(leads | battles | cfg["score"].keys()):
        field = "score." + key
        score = cfg["score"].get(key)
        if not isinstance(score, dict):
            require(False, field)
            continue
        exploration = key in leads
        fields = {"bpm", "bar", "parts"} | ({"flag", "alternates"} if exploration else set())
        require(key in tracks and key not in stems and exploration != (key in battles)
                and score.keys() == fields, field)
        require(number(score.get("bpm"), 40, 240), field + ".bpm")
        require(type(score.get("bar")) is int and score["bar"] in (3, 4), field + ".bar")
        parts = score.get("parts")
        valid_parts = (isinstance(parts, list) and len(parts) == (1 if exploration else 2)
                       and all(isinstance(k, str) and k in stems for k in parts)
                       and len(set(parts)) == len(parts))
        require(valid_parts, field + ".parts")
        if valid_parts:
            used.update(parts)
        if exploration:
            flag = score.get("flag")
            require(isinstance(flag, str) and flag in flags, field + ".flag")
            pool = score.get("alternates")
            valid = (isinstance(pool, list) and bool(pool)
                     and all(isinstance(k, str) and k in tracks and k not in used and k not in stems for k in pool)
                     and len(pool) == len(set(pool)))
            require(valid, field + ".alternates")
            if valid:
                used.update(pool)
    for key in sorted(tracks.keys() - used):
        require(False, f"tracks.{key}.route")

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

    for section in ("dialogues", "skits", "npcs", "interactables", "path_actions", "journey"):
        check_lines(data[section][section], section)
    return errors
