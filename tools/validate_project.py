#!/usr/bin/env python3
"""Static validator enforcing docs/standards.md and zero-hardcode contracts."""

import filecmp
import json
import math
import pathlib
import re
import sys

if __package__:
    from .art.image_size import image_size
    from .check_integrity import project_files
    from .validation import api, architecture, audio, cleanup, contracts, growth, lore, narrative, progression, quality, schema, tables
else:
    from art.image_size import image_size
    from check_integrity import project_files
    from validation import api, architecture, audio, cleanup, contracts, growth, lore, narrative, progression, quality, schema, tables

ROOT = pathlib.Path(__file__).resolve().parent.parent
ERRORS: list[str] = []

VALID_MOODS = schema.VALID_MOODS
VALID_ACTIONS = set(contracts.ACTION_FIELDS)


def strip_strings(line: str) -> str:
    return re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', '""', line)


def check_gd_files() -> None:
    gd_dirs = [ROOT / "autoload", ROOT / "scripts", ROOT / "tests", ROOT / "map_editor"]
    for d in gd_dirs:
        if not d.exists():
            continue
        for gd in sorted(d.rglob("*.gd")):
            rel = gd.relative_to(ROOT)
            text = gd.read_text(encoding="utf-8")
            for idx, line in enumerate(text.splitlines(), 1):
                cleaned = strip_strings(line)
                if "#" in cleaned:
                    ERRORS.append(f"[NoComments] {rel}:{idx} contains forbidden comment")
                if line.endswith(" ") or line.endswith("\t"):
                    ERRORS.append(f"[Lint] {rel}:{idx} trailing whitespace")
                if line and line[0] == " ":
                    ERRORS.append(f"[Lint] {rel}:{idx} leading spaces instead of tabs")
                if "get_parent().get_parent()" in cleaned:
                    ERRORS.append(f"[AntiAvalanche] {rel}:{idx} chained get_parent().get_parent() forbidden")
                if re.search(r"(/home/|/Users/|[A-Za-z]:\\\\)", line):
                    ERRORS.append(f"[NoHardcode] {rel}:{idx} absolute host path forbidden")
            for banned in ("Image.create", "ImageTexture.create_from_image", "StyleBoxFlat.new", "SystemFont.new"):
                if banned in text:
                    ERRORS.append(f"[NoHardcode] {rel} contains banned runtime builder '{banned}'")


def check_rotations(encounters: dict, rooms: dict, enemies: dict) -> None:
    regions = {}
    residents = {}
    for room in rooms.values():
        markers = room.get("encounters") if isinstance(room, dict) else None
        if not isinstance(markers, list):
            continue
        for marker in markers:
            key = str(marker.get("id")) if isinstance(marker, dict) else ""
            region = str(room.get("region"))
            regions[key] = region
            entry = encounters.get(key)
            if not isinstance(entry, dict) or "story" in entry or not isinstance(entry.get("enemies"), list):
                continue
            members = [i for i in entry["enemies"] if isinstance(i, str)]
            residents.setdefault(region, set()).update(members[1:] if "lure" in entry else members)

    for key, entry in encounters.items():
        if not isinstance(entry, dict):
            continue
        label = f"[Battle] Invalid {key}.rotation"
        if "respawn_minutes" not in entry:
            if "rotation" in entry:
                ERRORS.append(label + " on fixed encounter")
            continue
        pools = entry.get("rotation")
        if (not isinstance(pools, dict) or set(pools) != {"day", "night"}
                or not isinstance(pools["day"], list) or not isinstance(pools["night"], list)
                or len(pools["night"]) != len(pools["day"]) + 1 or len(pools["night"]) < 3):
            ERRORS.append(label + " day and night pool sizes")
            continue
        base = entry.get("enemies")
        if not isinstance(base, list) or not base:
            continue
        allowed = residents.get(regions.get(key), set())
        seen = set()
        for group in [base, *pools["day"], *pools["night"]]:
            if (not isinstance(group, list) or not 1 <= len(group) <= 3
                    or any(not isinstance(i, str) or i not in enemies for i in group)):
                ERRORS.append(label + " members")
                continue
            regular = group
            if "lure" in entry:
                if group[0] != base[0]:
                    ERRORS.append(label + " rare leader")
                regular = group[1:]
            if not allowed.issuperset(regular):
                ERRORS.append(label + " non-local or protected enemy")
            roster = tuple(sorted(group))
            if roster in seen:
                ERRORS.append(label + " repeated lineup")
            seen.add(roster)


def check_battle_data(data: dict) -> None:
    rules = data["battle_rules"]["battle_rules"]
    encounters = data["encounters"]["encounters"]
    skills = data["skills"]["skills"]
    enemies = data["enemies"]["enemies"]
    weapons = {"bow", "shield", "staff", "dagger", "sword", "axe", "none"}
    elements = {"wind", "fire", "ice", "lightning", "leaf", "light", "dark", "none"}
    enemy_targets = {"single_ally", "all_allies"}
    hero_targets = {"single_enemy", "all_enemies"}

    def fail(ctx: str, field: str) -> None:
        ERRORS.append(f"[Battle] Invalid {ctx}.{field}")

    def number(value: object) -> bool:
        return type(value) in (float, int) and math.isfinite(value)

    def integer_fields(obj: dict, ctx: str, fields: tuple, minimum: int) -> None:
        for key in fields:
            if type(obj.get(key)) is not int or obj[key] < minimum:
                fail(ctx, key)

    for section in ("skills", "enemies", "characters", "items"):
        for key, record in data[section][section].items():
            if not isinstance(record, dict) or record.get("id") != key:
                fail(section, f"{key}.id")
                return
            if section in ("characters", "enemies"):
                ids = record.get("skills")
                if not isinstance(ids, list) or not all(isinstance(i, str) for i in ids):
                    fail(key, "skills")
                    return
            if section == "characters" and not isinstance(record.get("stats"), dict):
                fail(key, "stats")
                return
            if section == "enemies":
                drops = record.get("drops")
                if not isinstance(drops, list) or any(not isinstance(d, dict) or not isinstance(d.get("id"), str) for d in drops):
                    fail(key, "drops")
                    return
    if not rules or not encounters:
        fail("battle", "rules or encounters missing")
        return
    check_rotations(encounters, data["rooms"]["rooms"], enemies)
    roaming = rules.get("roaming")
    if (not isinstance(roaming, dict) or set(roaming) != {"day", "night", "night_exp"}
            or not all(map(number, roaming.values())) or not 0 < roaming["day"] < 1
            or not 1 < roaming["night"] <= 2 or not 1 <= roaming["night_exp"] <= 2):
        fail("battle_rules", "roaming")
    for key in ("attack_factor", "defense_factor", "escape_speed_factor"):
        if not number(rules.get(key)) or rules[key] <= 0:
            fail("battle_rules", key)
    for key in ("weakness_multiplier", "break_multiplier", "critical_multiplier"):
        if not number(rules.get(key)) or rules[key] < 1:
            fail("battle_rules", key)
    if not number(rules.get("keepsake_resistance")) or not 0 < rules["keepsake_resistance"] < 1:
        fail("battle_rules", "keepsake_resistance")
    for key in ("variance", "critical_chance", "tie_jitter", "defend_multiplier",
                "escape_base", "escape_min", "escape_max"):
        if not number(rules.get(key)) or not 0 <= rules[key] <= 1:
            fail("battle_rules", key)
    bounds = [rules.get(k) for k in ("escape_min", "escape_base", "escape_max")]
    if all(map(number, bounds)) and bounds != sorted(bounds):
        fail("battle_rules", "escape bounds")
    integer_fields(rules, "battle_rules", ("bp_initial", "bp_cap", "bp_recovery"), 1)
    if all(type(rules.get(k)) is int for k in ("bp_initial", "bp_cap", "bp_recovery")):
        if rules["bp_cap"] < max(3, rules["bp_initial"], rules["bp_recovery"]):
            fail("battle_rules", "bp_cap")
    for key in ("damage_boost", "heal_boost"):
        curve = rules.get(key)
        if (not isinstance(curve, list) or len(curve) != 4 or not all(map(number, curve))
                or curve[0] != 1 or any(a >= b for a, b in zip(curve, curve[1:]))):
            fail("battle_rules", key)

    for key, entry in encounters.items():
        if not isinstance(entry, dict) or entry.get("id") != key or type(entry.get("can_escape")) is not bool:
            fail(key, "id/can_escape")
            continue
        ids = entry.get("enemies")
        if not isinstance(ids, list) or not 1 <= len(ids) <= 3 or any(not isinstance(i, str) or i not in enemies for i in ids):
            fail(key, "enemies")

    for key, skill in skills.items():
        integer_fields(skill, key, ("sp_cost", "hits"), 0)
        if skill.get("id") != key or str(skill.get("weapon_type")) not in weapons or str(skill.get("element")) not in elements:
            fail(key, "id/weapon_type/element")
        if str(skill.get("target")) not in hero_targets | enemy_targets:
            fail(key, "target")
        if not number(skill.get("power")) or skill["power"] < 0 or (skill["power"] > 0) != bool(skill.get("hits")):
            fail(key, "power/hits")
        if "heal_hp" in skill:
            integer_fields(skill, key, ("heal_hp",), 1)
            if skill.get("hits") or skill.get("target") not in ("all_allies", "single_ally"):
                fail(key, "heal_hp target/hits")
        if "reveal_weakness" in skill:
            if skill["reveal_weakness"] is not True or skill.get("hits") or skill.get("target") != "single_enemy":
                fail(key, "reveal_weakness")

    for key, hero in data["characters"]["characters"].items():
        stats = hero.get("stats", {})
        integer_fields(stats, key, ("level", "max_hp", "atk", "spd"), 1)
        integer_fields(stats, key, ("max_sp", "def"), 0)
        if str(hero.get("element")) not in elements - {"none"}:
            fail(key, "element")
        if str(hero.get("weapon_type")) not in weapons - {"none"}:
            fail(key, "weapon_type")
        for sid in hero.get("skills", []):
            skill = skills.get(sid, {})
            if skill.get("hits") and str(skill.get("target")) not in hero_targets:
                fail(key, f"skill target {sid}")
            if hero.get("initial_in_party") and not any(skill.get(k) for k in ("hits", "heal_hp", "reveal_weakness")):
                fail(key, f"unsupported starting skill {sid}")

    placed_foes = {foe for entry in encounters.values() if isinstance(entry.get("enemies"), list)
                   for foe in entry["enemies"] if isinstance(foe, str)}
    for key, foe in enemies.items():
        if key not in placed_foes:
            fail(key, "unreachable bestiary entry")
        integer_fields(foe, key, ("level", "max_hp", "max_shield", "atk", "spd"), 1)
        integer_fields(foe, key, ("def", "exp_reward", "gold_reward"), 0)
        tags = foe.get("weaknesses")
        if (not isinstance(tags, list) or not tags or any(not isinstance(t, str) or t not in (weapons | elements) - {"none"} for t in tags)
                or len(set(tags)) != len(tags)):
            fail(key, "weaknesses")
        if "assist" in foe:
            rule = foe["assist"]
            if rule != {"type": "guard"} and not (
                    isinstance(rule, dict) and set(rule) == {"type", "value"}
                    and rule["type"] in ("mend", "rally") and type(rule["value"]) is int
                    and 1 <= rule["value"] <= 100):
                fail(key, "assist")
        if not foe.get("skills"):
            fail(key, "skills")
        for sid in foe.get("skills", []):
            skill = skills.get(sid, {})
            if str(skill.get("target")) not in enemy_targets or not skill.get("hits") or skill.get("sp_cost") != 0:
                fail(key, f"enemy skill {sid}")
        if not any(drop.get("chance") == 1 and data["items"]["items"].get(drop["id"], {}).get("material") is True
                   for drop in foe["drops"]):
            fail(key, "guaranteed material drop")
        for drop in foe["drops"]:
            if not number(drop.get("chance")) or not 0 <= drop["chance"] <= 1:
                fail(key, "drop chance")

    items = data["items"]["items"]
    forge = rules.get("forge")
    if (not isinstance(forge, list) or len(forge) != 3
            or any(not isinstance(row, dict) or set(row) != {"price", "material"}
                   or any(type(v) is not int or v <= 0 for v in row.values()) for row in forge)
            or any(a[key] >= b[key] for a, b in zip(forge, forge[1:]) for key in ("material", "price"))):
        fail("battle_rules", "forge")
    loot = rules.get("field_loot")
    if not isinstance(loot, dict) or set(loot) != {"material", "salvage", "chance", "guarantee", "grades"}:
        fail("battle_rules", "field_loot fields")
    else:
        material = items.get(str(loot["material"]), {})
        if (material.get("material") is not True or material.get("catalyst_rate") or "passive" in material or "battle_effect" in material
                or not number(loot["chance"]) or not 0 < loot["chance"] < 1
                or type(loot["guarantee"]) is not int or loot["guarantee"] < 2
                or type(loot["salvage"]) is not int or loot["salvage"] <= 0):
            fail("battle_rules", "field_loot reward")
        grades = loot["grades"]
        if (not isinstance(grades, list) or len(grades) < 2
                or any(not isinstance(g, dict) or set(g) != {"weight", "name", "bonus"}
                       or not isinstance(g["name"], str) or not g["name"].strip()
                       or type(g["weight"]) is not int or g["weight"] <= 0
                       or type(g["bonus"]) is not int or g["bonus"] < 0 for g in grades)
                or sum(g["weight"] for g in grades) != 100 or grades[0]["bonus"] != 0
                or len({g["name"] for g in grades}) != len(grades)
                or any(a["bonus"] >= b["bonus"] for a, b in zip(grades, grades[1:]))):
            fail("battle_rules", "field_loot grades")
    for key, entry in encounters.items():
        if not isinstance(entry, dict) or "gear_drop" not in entry:
            continue
        passive = items.get(str(entry["gear_drop"]), {}).get("passive")
        if ("respawn_minutes" not in entry or not isinstance(entry["gear_drop"], str)
                or not isinstance(passive, dict) or passive.get("type") not in ("weapon", "town_craft")):
            fail(key, "gear_drop")
    specialties = rules.get("gear_specialties")
    limits = {"spell": 10, "ward": 10, "penetration": 5, "block": 5, "focus": 5,
              "healing": 20, "crit": 10, "crit_power": 20, "break_bonus": 10}
    if not isinstance(specialties, dict) or not specialties:
        fail("battle_rules", "gear_specialties")
    else:
        for accessory, bonus in specialties.items():
            passive = items.get(accessory, {}).get("passive")
            if (not isinstance(passive, dict) or passive.get("slot") != "accessory"
                    or not isinstance(bonus, dict) or set(bonus) != {"stat", "value"}
                    or not isinstance(bonus["stat"], str) or type(bonus["value"]) is not int
                    or not 1 <= bonus["value"] <= limits.get(bonus["stat"], 0)):
                fail(accessory, "gear_specialties accessory or bonus")
    pairs = rules.get("gear_pairs")
    if not isinstance(pairs, dict):
        fail("battle_rules", "gear_pairs")
    else:
        for key, item in items.items():
            if (isinstance(item.get("passive"), dict) and item["passive"].get("slot") == "weapon"
                    and item["passive"].get("weapon_type") in ("bow", "shield") and key not in pairs):
                fail(key, "gear_pairs missing weapon")
        used = set()
        for weapon, bonus in pairs.items():
            if not isinstance(bonus, dict) or set(bonus) != {"accessory", "stat", "value"}:
                fail(weapon, "gear_pairs fields")
                continue
            accessory = bonus["accessory"]
            primary = items.get(weapon, {}).get("passive")
            partner = items.get(accessory, {}).get("passive") if isinstance(accessory, str) else None
            if (not isinstance(primary, dict) or primary.get("slot") != "weapon"
                    or not isinstance(partner, dict) or partner.get("slot") != "accessory"
                    or accessory in used or bonus["stat"] not in ("atk", "def", "spd")
                    or type(bonus["value"]) is not int or not 1 <= bonus["value"] <= 2):
                fail(weapon, "gear_pairs combination or bonus")
                continue
            used.add(accessory)

    for key, item in items.items():
        slot = item["passive"].get("slot") if isinstance(item.get("passive"), dict) else None
        if slot == "weapon" or "affix" in item:
            affix = item.get("affix")
            allowed = {
                "bow": ("volley", "pierce", "opening", "chime"),
                "shield": ("hearth", "plate", "broth", "vent"),
                "staff": ("pierce", "opening", "chime"),
                "dagger": ("volley", "pierce", "opening"),
                "sword": ("opening", "pierce", "volley"),
                "axe": ("opening", "pierce", "vent"),
            }
            types = allowed.get(str(item["passive"].get("weapon_type")), ()) if slot == "weapon" else ("rivet", "echo", "haste")
            values = affix.get("values") if isinstance(affix, dict) else None
            if (slot not in ("accessory", "weapon") or not isinstance(affix, dict) or set(affix) != {"type", "values", "text"}
                    or affix["type"] not in types or not isinstance(affix["text"], str)
                    or not re.fullmatch(r"(?:[^%]|%%)*%d(?:[^%]|%%)*", affix["text"])
                    or not isinstance(values, list) or len(values) != (2 if slot == "weapon" else 1)
                    or not all(type(v) is int and 0 < v <= 45 for v in values)
                    or (len(values) == 2 and values[1] <= values[0])):
                fail(key, "affix")
        if "catalyst_rate" in item and (not number(item["catalyst_rate"]) or not 0 < item["catalyst_rate"] < 1
                                        or item.get("material") is not True):
            fail(key, "catalyst_rate")
        if "material" in item and (item["material"] is not True or "passive" in item or "battle_effect" in item):
            fail(key, "material")
        if "passive" in item:
            passive = item["passive"]
            if (not isinstance(passive, dict) or item.get("battle_effect") is not None
                    or item.get("initial_qty") != 0):
                fail(key, "passive")
            elif passive.get("type") == "break_priority" and passive.get("slot") == "resonance":
                integer_fields(passive, key, ("bp", "limit"), 1)
            elif passive.get("type") == "boost_blaze" and passive.get("slot") == "resonance":
                integer_fields(passive, key, ("min_bp", "damage_percent", "burn_turns"), 1)
                if (set(passive) != {"slot", "type", "min_bp", "damage_percent", "burn_turns"}
                        or (type(passive.get("min_bp")) is int and passive["min_bp"] > 3)
                        or (type(passive.get("damage_percent")) is int and passive["damage_percent"] > 45)):
                    fail(key, "boost_blaze")
            elif passive.get("type") == "frost_ward" and passive.get("slot") == "resonance":
                integer_fields(passive, key, ("sp_gain", "barrier_percent", "limit"), 1)
                if (set(passive) != {"slot", "type", "sp_gain", "barrier_percent", "limit"}
                        or (type(passive.get("barrier_percent")) is int and passive["barrier_percent"] > 35)):
                    fail(key, "frost_ward")
            elif passive.get("type") == "tide_flow" and passive.get("slot") == "resonance":
                integer_fields(passive, key, ("sp_gain", "bp_gain", "limit"), 1)
                if (set(passive) != {"slot", "type", "sp_gain", "bp_gain", "limit"}
                        or (type(passive.get("bp_gain")) is int and passive["bp_gain"] > 2)):
                    fail(key, "tide_flow")
            elif passive.get("type") == "forest_bloom" and passive.get("slot") == "resonance":
                integer_fields(passive, key, ("heal_percent", "sp_gain", "limit"), 1)
                if (set(passive) != {"slot", "type", "heal_percent", "sp_gain", "limit"}
                        or (type(passive.get("heal_percent")) is int and passive["heal_percent"] > 30)):
                    fail(key, "forest_bloom")
            elif passive.get("type") == "sand_gale" and passive.get("slot") == "resonance":
                integer_fields(passive, key, ("sp_gain", "barrier_percent", "limit"), 1)
                if (set(passive) != {"slot", "type", "sp_gain", "barrier_percent", "limit"}
                        or (type(passive.get("barrier_percent")) is int and passive["barrier_percent"] > 35)):
                    fail(key, "sand_gale")
            elif passive.get("type") == "swift_start" and passive.get("slot") == "accessory":
                integer_fields(passive, key, ("spd",), 1)
            elif passive.get("type") == "weapon" and passive.get("slot") == "weapon":
                integer_fields(passive, key, ("value",), 1)
                if str(passive.get("weapon_type")) not in weapons - {"none"} or passive.get("stat") not in ("atk", "def", "spd"):
                    fail(key, "weapon_type/stat")
            elif passive.get("type") == "town_craft" and passive.get("slot") == "accessory":
                integer_fields(passive, key, ("value",), 1)
                if passive.get("stat") not in ("atk", "def", "spd"):
                    fail(key, "unknown craft bonus")
            elif passive.get("type") != "opening_survey" or passive.get("slot") != "accessory":
                fail(key, "passive slot/type")
        effect = item.get("battle_effect")
        if effect is not None:
            if not isinstance(effect, dict) or effect.get("type") not in ("heal_hp", "heal_sp"):
                fail(key, "battle_effect")
            else:
                integer_fields(effect, key, ("value",), 1)


def valid_lure(lure: object, encounters: dict) -> bool:
    if not isinstance(lure, dict) or set(lure) != {"wins", "sources", "hint"}:
        return False
    sources = lure["sources"]
    return (type(lure["wins"]) is int and 1 <= lure["wins"] <= 99
            and isinstance(lure["hint"], str) and bool(lure["hint"].strip())
            and isinstance(sources, list) and bool(sources)
            and all(isinstance(key, str) and "respawn_minutes" in encounters.get(key, {})
                    and "lure" not in encounters[key] for key in sources)
            and len(sources) == len(set(sources)))


def check_field_encounters(data: dict) -> None:
    rooms = data["rooms"]["rooms"]
    encounters = data["encounters"]["encounters"]
    foes = data["enemies"]["enemies"]
    registry = (ROOT / "docs/flag_registry.md").read_text(encoding="utf-8")
    registered = set(re.findall(r"^\| `(flag_[a-z0-9_]+)` \|", registry, re.MULTILINE))
    clear_flags: set[str] = set()
    placed: set[str] = set()
    writers: set[str] = set()

    def find_writers(obj: object) -> None:
        if isinstance(obj, dict):
            if obj.get("type") in ("set_flag", "handover") and obj.get("value", True) is True:
                writers.add(str(obj.get("key", "")))
            for value in obj.values():
                find_writers(value)
        elif isinstance(obj, list):
            for value in obj:
                find_writers(value)

    def valid_spawn(room_id: object, key: object) -> bool:
        return (isinstance(room_id, str) and isinstance(key, str)
                and schema.vector(rooms.get(room_id, {}).get("spawn_points", {}).get(key)))

    find_writers(data["interactables"])
    find_writers(data["dialogues"])
    find_writers(data["rooms"])
    for folder in ("scripts", "autoload"):
        for script in (ROOT / folder).rglob("*.gd"):
            for literal in re.findall(r"""\bset_flag\(\s*["'](flag_\w+)["']""", script.read_text(encoding="utf-8")):
                writers.add(literal)
    defeat = data["battle_rules"]["battle_rules"].get("defeat")
    if (not isinstance(defeat, dict) or not valid_spawn(defeat.get("room"), defeat.get("spawn"))
            or type(defeat.get("min_fee")) is not int or type(defeat.get("max_fee")) is not int
            or not 0 <= defeat["min_fee"] <= defeat["max_fee"]
            or type(defeat.get("gold_rate")) not in (int, float) or not 0 <= defeat["gold_rate"] <= 1):
        ERRORS.append("[Battle] Invalid battle_rules.defeat destination or fee")

    for eid, encounter in encounters.items():
        if "lure" in encounter and ("respawn_minutes" not in encounter or not valid_lure(encounter["lure"], encounters)):
            ERRORS.append(f"[Battle] Invalid lure on {eid}")
        if "respawn_minutes" in encounter:
            delay = encounter["respawn_minutes"]
            if (type(delay) is not int or delay <= 0 or not encounter.get("can_escape")
                    or "clear_flag" in encounter or "story" in encounter):
                ERRORS.append(f"[Battle] Invalid respawn_minutes or permanent reward on {eid}")
            continue
        flag = encounter.get("clear_flag")
        if not isinstance(flag, str) or flag not in registered or flag in clear_flags or flag in writers:
            ERRORS.append(f"[Battle] Missing, unregistered or reused clear_flag in {eid}")
        else:
            clear_flags.add(flag)

    for obj_id, obj in data["interactables"]["interactables"].items():
        for stage in obj.get("default", []):
            condition = stage.get("condition", {})
            if "flag" in condition:
                key = condition["flag"]
                if not isinstance(key, str) or key not in registered or key not in writers | clear_flags:
                    ERRORS.append(f"[Story] Unknown or unreachable flag {key} in {obj_id}")
                if type(condition.get("equals", True)) is not bool:
                    ERRORS.append(f"[Story] Non-boolean flag test in {obj_id}")

    for rid, room in rooms.items():
        markers = room.get("encounters", [])
        if not isinstance(markers, list):
            ERRORS.append(f"[Battle] Invalid encounters array in {rid}")
            continue
        for marker in markers:
            eid = marker.get("id") if isinstance(marker, dict) else None
            if not isinstance(eid, str) or eid not in encounters or eid in placed:
                ERRORS.append(f"[Battle] Unknown or repeated encounter {eid} in {rid}")
                continue
            placed.add(eid)
            pos, size, scale = marker.get("pos"), marker.get("size"), marker.get("scale")
            if (not schema.vector(pos) or not schema.positive_size(size)
                    or type(scale) not in (int, float) or not math.isfinite(scale) or scale <= 0
                    or not 0 <= pos[0] < room["width_tiles"] * room["tile_size"]
                    or not 0 <= pos[1] < room["height_tiles"] * room["tile_size"]):
                ERRORS.append(f"[Battle] Invalid bounds/scale for {eid} in {rid}")
            if "patrol" in marker or "respawn_minutes" in encounters[eid]:
                patrol = marker.get("patrol")
                if ("respawn_minutes" not in encounters[eid] or not isinstance(patrol, dict)
                        or set(patrol) != {"speed", "points"} or type(patrol["speed"]) is not int
                        or not 0 < patrol["speed"] <= 100 or not isinstance(patrol["points"], list)
                        or not patrol["points"] or not schema.vector(pos)
                        or not all(schema.vector(p) for p in patrol["points"])):
                    ERRORS.append(f"[Battle] Invalid patrol on {rid}/{eid}")
                    continue
                route = [pos, *patrol["points"], pos]
                for a, b in zip(route, route[1:]):
                    if (a == b or not 0 <= a[0] < room["width_tiles"] * room["tile_size"]
                            or not 0 <= a[1] < room["height_tiles"] * room["tile_size"]):
                        ERRORS.append(f"[Battle] Invalid patrol segment {rid}/{eid}: {a} -> {b}")
                        continue
                    dx, dy = b[0] - a[0], b[1] - a[1]
                    for spawn, xy in room["spawn_points"].items():
                        if not schema.vector(xy):
                            continue
                        t = ((xy[0] - a[0]) * dx + (xy[1] - a[1]) * dy) / (dx * dx + dy * dy)
                        t = min(1, max(0, t))
                        if math.dist(xy, (a[0] + t * dx, a[1] + t * dy)) < 48:
                            ERRORS.append(f"[Battle] Patrol crosses spawn {rid}/{eid}/{spawn}")
            for foe in encounters[eid]["enemies"]:
                if not foes[foe].get("sprite_path"):
                    ERRORS.append(f"[Battle] Missing enemy sprite for {foe} in {eid}")
        for target in room.get("npcs", []) + room.get("interactables", []):
            name = target.get("npc_id", target.get("id"))
            if "trigger_offset" in target and not schema.vector(target["trigger_offset"]):
                ERRORS.append(f"[Room] Invalid trigger_offset in {rid}/{name}")
            if "trigger_size" in target and not schema.positive_size(target["trigger_size"]):
                ERRORS.append(f"[Room] Invalid trigger_size in {rid}/{name}")
        for portal in room.get("portals", []):
            center, size = portal.get("pos"), portal.get("size")
            if not schema.vector(center) or not schema.positive_size(size):
                ERRORS.append(f"[Room] Invalid portal bounds in {rid}: {portal.get('id')}")
            else:
                for key, xy in room.get("spawn_points", {}).items():
                    if schema.vector(xy) and all(abs(x - c) * 2 <= extent for x, c, extent in zip(xy, center, size)):
                        ERRORS.append(f"[Room] Spawn {rid}/{key} inside portal {portal.get('id')}")
            if not valid_spawn(portal.get("target_room"), portal.get("target_spawn")):
                ERRORS.append(f"[Room] Invalid portal destination in {rid}: {portal.get('id')}")
            if type(portal.get("show_label", False)) is not bool or (portal.get("show_label") and not portal.get("label")):
                ERRORS.append(f"[Room] Invalid portal label in {rid}")
            if "requires_flag" in portal or "blocked_dialogue" in portal:
                flag = str(portal.get("requires_flag", ""))
                dialogue = data["dialogues"]["dialogues"].get(str(portal.get("blocked_dialogue", "")), {})
                if flag not in registered or flag not in writers | clear_flags or not dialogue.get("lines"):
                    ERRORS.append(f"[Room] Broken gate or missing hint in {rid}: {portal.get('id')}")
    for eid in encounters.keys() - placed:
        ERRORS.append(f"[Battle] Unplaced encounter {eid}")


def check_choice_detail(key: str, obj: dict, entry: dict) -> None:
    if "choice_detail" not in entry:
        return
    choices = entry.get("choices")
    if type(entry["choice_detail"]) is not bool or (entry["choice_detail"] and (
            not obj.get("sprite_path") or not isinstance(choices, list) or len(choices) < 2)):
        ERRORS.append(f"[Story] {key}: choice_detail requires a boolean, a prop sprite and at least two choices")


def check_bridge_survey(key: str, lines: list) -> None:
    def text(value: object, limit: int) -> bool:
        return isinstance(value, str) and bool(value.strip()) and len(value) <= limit

    for i, line in enumerate(lines):
        if "bridge_survey" not in line:
            continue
        field = f"[Story] {key}.lines[{i}].bridge_survey"
        survey = line["bridge_survey"]
        if not isinstance(survey, dict):
            ERRORS.append(f"{field} must be an object")
            continue
        if ("condition" in line or i + 1 >= len(lines) or "condition" in lines[i + 1]
                or "bridge_survey" in lines[i + 1]):
            ERRORS.append(f"{field} needs unconditional prompt and follow-up pages")
        if not text(survey.get("title"), 16) or not text(survey.get("hint"), 32):
            ERRORS.append(f"{field} needs a short title and hint")
        tracing = survey.get("tracing")
        if (i + 3 >= len(lines) or any("condition" in item or "bridge_survey" in item
                                      for item in lines[i+1:i+3])
                or not isinstance(tracing, list) or len(tracing) != 2 or not all(text(s, 32) for s in tracing)):
            ERRORS.append(f"{field} requires two tracing beats and a follow-up")
        sites = survey.get("sites")
        if not isinstance(sites, list) or len(sites) != 3:
            ERRORS.append(f"{field}.sites must match the three crossings on the chart")
            continue
        if (any(type(survey.get(k)) is not int or not 0 <= survey[k] < len(sites)
                for k in ("start", "answer")) or survey["start"] == survey["answer"]):
            ERRORS.append(f"{field} requires distinct start and answer indices")
        last_x = -240
        for j, site in enumerate(sites):
            if (not isinstance(site, dict) or not text(site.get("label"), 7)
                    or not text(site.get("note"), 32)
                    or any(type(site.get(k)) is not int for k in ("x", "north", "south"))
                    or not 120 <= site["x"] <= 776 or site["x"] - last_x <= 240
                    or not 12 <= site["north"] < site["south"] <= 340):
                ERRORS.append(f"{field}.sites[{j}] invalid text or overlapping/off-chart bounds")
                continue
            last_x = site["x"]


def check_staging(key: str, dialogue: dict, cast: dict) -> None:
    stage = dialogue.get("staging")
    if (not isinstance(stage, dict) or not schema.vector(stage.get("focus"))
            or not isinstance(stage.get("actors"), list) or not stage["actors"]
            or not isinstance(stage.get("props", []), list) or not dialogue.get("title")):
        ERRORS.append(f"[Story] Invalid staging in {key}")
        return
    seen: set[str] = set()
    for actor in stage["actors"]:
        if (not isinstance(actor, dict) or not isinstance(actor.get("id"), str)
                or not cast.get(actor["id"], {}).get("sprite_frames") or actor["id"] in seen
                or not schema.vector(actor.get("pos")) or actor.get("facing") not in ("left", "right", "up", "down")):
            ERRORS.append(f"[Story] Invalid or repeated actor in {key}")
        else:
            seen.add(actor["id"])
    targets = seen | {"camera"} | {f"prop{i}" for i in range(len(stage.get("props", [])))}
    if "railcar" in stage:
        car = stage["railcar"]
        riders = car.get("riders") if isinstance(car, dict) else None
        if (key != "dlg_track" or not isinstance(riders, list) or not riders
                or not all(isinstance(r, str) and r in seen for r in riders)
                or len(set(riders)) != len(riders) or not schema.vector(car.get("pos"))
                or set(car) != {"pos", "riders"}):
            ERRORS.append(f"[Story] Invalid railcar or passengers in {key}")
            return
        targets.difference_update(riders)
        targets.update(("railcar", "points"))
    for i, line in enumerate(dialogue.get("lines", [])):
        if "motion" in line:
            motion = line["motion"]
            if (not isinstance(motion, dict) or not motion or motion.keys() - targets
                    or not all(schema.vector(p) for p in motion.values())):
                ERRORS.append(f"[Story] Invalid motion in {key}.lines[{i}]")
    for prop in stage.get("props", []):
        path = prop.get("sprite_path") if isinstance(prop, dict) else None
        if (not isinstance(path, str) or not path.startswith("res://assets/") or ".." in path.split("/")
                or not (ROOT / path[6:]).is_file() or not schema.vector(prop.get("pos"))
                or type(prop.get("scale", 1)) not in (int, float) or not 0 < prop.get("scale", 1) < math.inf):
            ERRORS.append(f"[Story] Invalid prop in {key}")


def check_story(data: dict) -> None:
    registry = (ROOT / "docs/flag_registry.md").read_text(encoding="utf-8")
    active = registry.partition("### 2.1 ")[2].partition("### 2.2 ")[0]
    rows = re.findall(r"^\| `(flag_[a-z0-9_]+)` \| `(\w+)` \|", active, re.MULTILINE)
    registered = dict(rows)
    for block in re.findall(r"(?:^\|.*\|[ \t]*(?:\n|$))+", active, re.M):
        lines = block.splitlines()
        if "`flag_" in block and (len(lines) < 3 or not re.fullmatch(r"\|(?: *:?-+:? *\|){5}", lines[1])
                                 or any(line.count("|") != 6 for line in lines)):
            ERRORS.append("[Story] Flags outside a registry table: " + lines[0])
    if not rows or len(registered) != len(rows):
        ERRORS.append("[Story] Missing or duplicate active flag registrations")
    readers: set[str] = set()
    writers: set[str] = set()

    def note(key: object, target: set[str], context: str) -> None:
        if not isinstance(key, str) or key not in registered:
            ERRORS.append(f"[Story] Unregistered flag {key!r} in {context}")
        else:
            target.add(key)

    def visit(obj: object, path: str) -> None:
        if isinstance(obj, list):
            for i, child in enumerate(obj):
                visit(child, f"{path}[{i}]")
        elif isinstance(obj, dict):
            if obj.get("type") in ("set_flag", "handover"):
                if type(obj.get("value", True)) is not bool:
                    ERRORS.append(f"[Story] Invalid flag value in {path}")
                if obj.get("value", True) is True:
                    note(obj.get("key"), writers, path)
                elif obj.get("key") not in registered:
                    ERRORS.append(f"[Story] Unregistered flag in {path}")
            if "clear_flag" in obj:
                note(obj["clear_flag"], writers, path)
            if "flag" in obj and type(obj.get("equals", True)) is not bool:
                ERRORS.append(f"[Story] Invalid equals in {path}")
            if ("absent_after" in obj) != ("return_after" in obj):
                ERRORS.append(f"[Story] Incomplete NPC absence rule in {path}")
            for key, value in obj.items():
                if key == "quest_exp" and isinstance(value, dict):
                    for flag in value:
                        note(flag, readers, path)
                        if registered.get(flag) not in ("main_gate", "side_quest"):
                            ERRORS.append(f"[Growth] Expected quest completion flag: {flag}")
                if key == "point_flags" and isinstance(value, list):
                    for flag in value:
                        note(flag, readers, path)
                if key in ("flag", "unlock_flag", "requires_flag", "clear_flag", "intro_flag", "outro_flag",
                           "absent_after", "return_after", "complete_flag", "legacy_flag"):
                    note(value, readers, path)
                visit(value, f"{path}.{key}")

    visit(data, "data")
    steps = [step["flag"] for chapter in data["journey"]["journey"]["milestones"].values()
             for step in chapter["steps"]]
    positions = {key: i for i, key in enumerate(steps)}
    for key in steps:
        if registered.get(key) != "main_gate":
            ERRORS.append(f"[Story] optional milestone {key} cannot be inferred on load")

    def ordered(*keys: str) -> bool:
        return (all(isinstance(key, str) and key in positions for key in keys)
                and all(positions[a] < positions[b] for a, b in zip(keys, keys[1:])))

    for actor, hero in data["characters"]["characters"].items():
        if not ordered(*(note["flag"] for note in hero.get("bio_updates", []))):
            ERRORS.append(f"[Story] unordered or unknown milestones in characters.{actor}.bio_updates")

    for rid, room in data["rooms"]["rooms"].items():
        event = room.get("arrival", {})
        if isinstance(event, dict) and event and not ordered(event.get("requires_flag"), event.get("complete_flag")):
            ERRORS.append(f"[Story] unordered arrival checkpoints in {rid}")
        last = len(steps)
        hints = room.get("hints", [])
        for hint in hints if isinstance(hints, list) else []:
            condition = hint.get("condition") if isinstance(hint, dict) else None
            flag = condition.get("flag") if isinstance(condition, dict) else None
            if isinstance(flag, str) and flag in positions:
                if positions[flag] >= last:
                    ERRORS.append(f"[Story] shadowed hint in {rid}: {flag}")
                last = positions[flag]
    for key, quest in data.get("journey", {}).get("journey", {}).get("quests", {}).items():
        if "companion" in quest:
            for step in quest["steps"]:
                for scene in [step, *step.get("choices", [])]:
                    flag = scene["flag"]
                    if registered.get(flag) != "side_quest" or flag in writers:
                        ERRORS.append(f"[Story] Invalid or shared companion flag: {flag}")
                    note(flag, writers, key)
    constants = (ROOT / "scripts/core/constants.gd").read_text(encoding="utf-8")
    named = dict(re.findall(r'^const (\w+)\s*(?::=|=)\s*"(flag_\w+)"', constants, re.MULTILINE))
    for folder in ("scripts", "autoload"):
        for script in (ROOT / folder).rglob("*.gd"):
            text = script.read_text(encoding="utf-8")
            for name in re.findall(r"""["'](flag_\w+)["']""", text):
                if name not in registered:
                    ERRORS.append(f"[Story] Unregistered flag {name} in {script.name}")
            for method, literal, const in re.findall(
                    r"""\b(has_flag|set_flag)\(\s*(?:["']([^"']+)["']|GameConstants\.(\w+))""", text):
                note(literal or named.get(const), readers if method == "has_flag" else writers, script.name)

    for flag in sorted(readers - writers):
        ERRORS.append(f"[Story] Read without a writer: {flag}")
    for flag, kind in registered.items():
        if flag not in writers or (kind == "main_gate" and flag not in readers):
            ERRORS.append(f"[Story] Incomplete {kind}: {flag}")

    dialogues = data["dialogues"]["dialogues"]
    cast = {**data["characters"]["characters"], **data["npcs"]["npcs"]}
    for key, prop in data["interactables"]["interactables"].items():
        for i, entry in enumerate(prop.get("default", [])):
            if "staging" in entry:
                check_staging(f"{key}.default[{i}]", dict(entry, title=prop["display_name"]), cast)
    for key, dialogue in dialogues.items():
        check_bridge_survey(key, dialogue.get("lines", []))
        if "staging" in dialogue:
            check_staging(key, dialogue, cast)
        elif any("motion" in line for line in dialogue.get("lines", [])):
            ERRORS.append(f"[Story] Motion without staging: {key}")
    for eid, encounter in data["encounters"]["encounters"].items():
        if "story" not in encounter:
            continue
        story = encounter["story"]
        if not isinstance(story, dict) or not isinstance(story.get("outro"), list) or not story["outro"]:
            ERRORS.append(f"[Story] Invalid encounter story in {eid}")
            continue
        sequence = [story.get("intro"), *story["outro"]]
        if (any(not isinstance(k, str) or not dialogues.get(k, {}).get("lines") for k in sequence)
                or len(set(sequence)) != len(sequence)):
            ERRORS.append(f"[Story] Missing or repeated dialogue in {eid}")
            continue
        if (type(story.get("roadside", False)) is not bool or
                (story.get("roadside") and not dialogues[sequence[0]].get("staging"))):
            ERRORS.append(f"[Story] Invalid roadside staging in {eid}")
        if "first_break" in story and (not isinstance(story["first_break"], str)
                                      or not 1 <= len(story["first_break"].strip()) <= 32):
            ERRORS.append(f"[Story] Invalid first_break in {eid}")
        for key in sequence:
            lines = dialogues[key]["lines"]
            if not any(not line.get("condition") for line in lines):
                ERRORS.append(f"[Story] All lines conditional in {key}")
        for key, field in ((sequence[0], "intro_flag"), (sequence[-1], "outro_flag")):
            if not any(a.get("type") == "set_flag" and a.get("key") == story.get(field)
                       and a.get("value", True) is True for a in dialogues[key].get("actions", [])):
                ERRORS.append(f"[Story] {key} does not set {field} in {eid}")
        if story.get("intro_flag") == story.get("outro_flag"):
            ERRORS.append(f"[Story] Reused intro/outro flag in {eid}")
        if not ordered(story.get("intro_flag"), encounter.get("clear_flag"), story.get("outro_flag")):
            ERRORS.append(f"[Story] unordered story checkpoints in {eid}")


def check_save_contract(data: dict) -> None:
    rooms = data["rooms"]["rooms"]
    for rid, room in rooms.items():
        spawns = room.get("spawn_points")
        if not isinstance(spawns, dict) or "default" not in spawns:
            ERRORS.append(f"[Save] Missing default spawn in {rid}")
            continue
        for key, point in spawns.items():
            if (not schema.vector(point)
                    or not 0 <= point[0] < room["width_tiles"] * room["tile_size"]
                    or not 0 <= point[1] < room["height_tiles"] * room["tile_size"]):
                ERRORS.append(f"[Save] Invalid or out-of-bounds spawn in {rid}/{key}")

    guide = (ROOT / "docs/data_schema.md").read_text(encoding="utf-8")
    section = guide.partition("## 3. 存档 JSON")[2]
    try:
        example = json.loads(section.partition("```json")[2].partition("```")[0])
    except json.JSONDecodeError as exc:
        ERRORS.append(f"[Save] Invalid or missing save example: {exc}")
        return
    constants = (ROOT / "scripts/core/constants.gd").read_text(encoding="utf-8")
    version = re.search(r"^const SAVE_SCHEMA_VERSION := (\d+)", constants, re.MULTILINE)
    if not isinstance(example, dict) or not version or example.get("schema_version") != int(version[1]):
        ERRORS.append("[Save] Example must match GameConstants.SAVE_SCHEMA_VERSION")
        return
    source = (ROOT / "autoload/game_state.gd").read_text(encoding="utf-8")
    method = source.partition("func to_save_dict()")[2].partition("\nfunc ")[0]
    keys = set(re.findall(r'^\s*"([a-z_]+)":', method, re.MULTILINE)) | {"saved_at"}
    if keys != set(example):
        ERRORS.append(f"[Save] Snapshot fields differ from docs: {sorted(keys ^ set(example))}")
    if example.get("current_room_id") not in rooms:
        ERRORS.append("[Save] Example refers to an unknown room")


def valid_offer(offer: dict, items: dict, enemies: dict) -> bool:
    if not isinstance(offer, dict) or not isinstance(offer.get("name"), str) or not offer["name"].strip():
        return False
    fields = set(offer) - {"name", "price", "costs"}
    if (len(fields) != 1 or type(offer.get("price")) is not int or offer["price"] <= 0
            or not isinstance(offer.get("costs"), dict)):
        return False
    costs = offer["costs"]
    for key, qty in costs.items():
        ingredient = items.get(key, {})
        if type(qty) is not int or qty <= 0 or ingredient.get("catalyst_rate") or not (ingredient.get("material") or ingredient.get("meal_effect") or ingredient.get("battle_effect")):
            return False
    if "restore" in fields:
        heal = offer["restore"]
        return (isinstance(heal, dict) and set(heal) == {"hp", "sp"}
                and all(type(v) is int and v > 0 for v in heal.values()))
    if "survey" in fields:
        return isinstance(offer["survey"], str) and offer["survey"] in enemies
    if "items" not in fields or not isinstance(offer["items"], dict) or not offer["items"]:
        return False
    for key, qty in offer["items"].items():
        output = items.get(key, {})
        craft = output.get("passive")
        if type(qty) is not int or qty <= 0 or key in costs or output.get("catalyst_rate"):
            return False
        if not (output.get("material") or output.get("meal_effect") or output.get("battle_effect")
                or (isinstance(craft, dict) and craft.get("type") == "town_craft" and qty == 1)):
            return False
    return True


def check_alchemy(data: dict) -> None:
    rules = data["battle_rules"]["battle_rules"]
    items = data["items"]["items"]
    enemies = data["enemies"]["enemies"]
    sources = set()
    for encounter in data["encounters"]["encounters"].values():
        if "respawn_minutes" not in encounter:
            continue
        if not isinstance(encounter.get("enemies"), list):
            continue
        for enemy in encounter["enemies"]:
            drops = enemies.get(str(enemy), {}).get("drops")
            if not isinstance(drops, list):
                continue
            for drop in drops:
                if isinstance(drop, dict) and drop.get("chance") == 1:
                    sources.add(str(drop.get("id")))
    for key, item in items.items():
        if "source" in item and (item.get("material") is not True or not isinstance(item["source"], str)
                                 or not item["source"].strip()):
            ERRORS.append(f"[Alchemy] Invalid material source: {key}")
    grades = rules.get("field_loot", {})
    tiers = grades.get("grades", []) if isinstance(grades, dict) else []
    growth_rules = rules.get("growth")
    if not isinstance(tiers, list) or not isinstance(growth_rules, dict) or type(growth_rules.get("cap")) is not int:
        return
    for owner, shop in data["shops"]["shops"].items():
        if "alchemy" not in shop:
            continue
        recipes = shop["alchemy"]
        if shop["rest"] or not isinstance(recipes, dict) or not recipes:
            ERRORS.append(f"[Alchemy] Invalid station: {owner}")
            continue
        paths = {}
        for key, entry in recipes.items():
            if (not key.strip() or key in items or not isinstance(entry, dict)
                    or set(entry) - {"price", "costs", "required_level", "product", "tier", "catalyst"}
                    or type(entry.get("required_level")) is not int
                    or not 1 <= entry["required_level"] <= rules["growth"]["cap"]
                    or type(entry.get("price")) is not int or entry["price"] <= 0
                    or not isinstance(entry.get("costs"), dict) or not 1 <= len(entry["costs"]) <= 3
                    or not isinstance(entry.get("product"), str)):
                ERRORS.append(f"[Alchemy] Invalid recipe: {owner}/{key}")
                continue
            for ingredient, qty in entry["costs"].items():
                item = items.get(ingredient, {})
                if (ingredient not in sources or not item.get("source") or not item.get("material")
                        or item.get("catalyst_rate") or type(qty) is not int or qty <= 0):
                    ERRORS.append(f"[Alchemy] Invalid or nonrenewable material: {key}/{ingredient}")
            if "catalyst" in entry and not items.get(str(entry["catalyst"]), {}).get("catalyst_rate"):
                ERRORS.append(f"[Alchemy] Invalid catalyst: {key}")
            product = entry["product"]
            item = items.get(product, {})
            if "tier" in entry:
                rank = entry["tier"]
                path = paths.setdefault(product, {})
                if (type(rank) is not int or not 0 <= rank < len(tiers) or rank in path
                        or not isinstance(item.get("passive"), dict) or "stat" not in item["passive"]):
                    ERRORS.append(f"[Alchemy] Invalid equipment tier: {key}")
                    continue
                path[rank] = entry["required_level"]
            elif not item.get("battle_effect"):
                ERRORS.append(f"[Alchemy] Invalid consumable: {key}")
        for product, path in paths.items():
            if sorted(path) != list(range(len(path))) or any(path[i] <= path[i - 1] for i in range(1, len(path))):
                ERRORS.append(f"[Alchemy] Missing or unordered tier: {product}")


def check_shops(data: dict) -> None:
    shops = data["shops"]["shops"]
    rooms = data["rooms"]["rooms"]
    npcs = data["npcs"]["npcs"]
    props = data["interactables"]["interactables"]
    items = data["items"]["items"]
    for owner, shop in shops.items():
        room = props.get(owner, {}).get("room")
        if isinstance(shop, dict) and "wait_only" in shop:
            if (shop["wait_only"] is not True or shop.get("rest") is not True
                    or shop.keys() - {"name", "caption", "goods", "resale", "rest", "wait_only"}
                    or not any(obj.get("id") == owner for obj in rooms.get(room, {}).get("interactables", []))):
                ERRORS.append(f"[Shop] Invalid waiting point: {owner}")
        elif isinstance(shop, dict) and (shop.get("rest") is True or "lesson" in shop):
            if (shop.get("host") not in npcs or not any(
                    obj.get("id") == owner for obj in rooms.get(room, {}).get("interactables", []))):
                ERRORS.append(f"[Shop] Invalid rest point or host: {owner}")
        elif (owner not in npcs or npcs[owner].get("interactable_id") != owner
              or not any(n.get("npc_id") == owner for n in rooms.get(room, {}).get("npcs", []))):
            ERRORS.append(f"[Shop] Invalid keeper or location: {owner}")
        if (not isinstance(shop, dict) or not isinstance(shop.get("rest"), bool)
                or not all(isinstance(shop.get(key), str) and shop[key].strip() for key in ("name", "caption"))
                or type(shop.get("resale")) not in (float, int) or not 0 < shop["resale"] < 1):
            ERRORS.append(f"[Shop] Invalid service: {owner}")
            continue
        if "forge" in shop and (shop["forge"] is not True or shop["rest"]):
            ERRORS.append(f"[Shop] Invalid forge: {owner}")
        stock = shop.get("goods")
        if (not isinstance(stock, list) or not all(isinstance(k, str) for k in stock)
                or len(stock) > 3 or len(set(stock)) != len(stock) or shop["rest"] != (len(stock) == 0)):
            ERRORS.append(f"[Shop] Invalid stock: {owner}")
            continue
        if "shelves" in shop:
            shelves = shop["shelves"]
            if (shop["rest"] or not isinstance(shelves, list) or not shelves
                    or any(not isinstance(page, list) or not 1 <= len(page) <= 3
                           or not all(isinstance(k, str) for k in page) for page in shelves)):
                ERRORS.append(f"[Shop] Invalid shelves: {owner}")
                continue
            stock = stock + [k for page in shelves for k in page]
            if len(stock) != len(set(stock)):
                ERRORS.append(f"[Shop] Repeated merchandise: {owner}")
        if "service" in shop:
            service = shop["service"]
            if (shop["rest"] or shop.get("forge") or not isinstance(service, dict)
                    or set(service) != {"name", "offers"} or not isinstance(service["name"], str)
                    or not service["name"].strip() or not isinstance(service["offers"], dict)
                    or not service["offers"]):
                ERRORS.append(f"[Shop] Invalid service: {owner}")
            else:
                for key, offer in service["offers"].items():
                    if not key.strip() or key in items or not valid_offer(offer, items, data["enemies"]["enemies"]):
                        ERRORS.append(f"[Shop] Invalid offer: {owner}/{key}")
        if shop.get("forge") and not any(items.get(k, {}).get("passive", {}).get("slot") == "weapon" for k in stock):
            ERRORS.append(f"[Shop] Forge needs a weapon: {owner}")
        for key in stock:
            item = items.get(key, {})
            if (type(item.get("price")) is not int or item["price"] * shop["resale"] < 1
                    or item.get("catalyst_rate") or not (item.get("material") or item.get("meal_effect") or item.get("battle_effect") or item.get("passive", {}).get("type") in ("town_craft", "weapon"))):
                ERRORS.append(f"[Shop] Invalid merchandise: {owner}/{key}")
    for rid, room in rooms.items():
        for portal in room.get("portals", []):
            dest = rooms.get(portal.get("target_room"), {})
            if portal.get("target_spawn", "default") not in dest.get("spawn_points", {}):
                ERRORS.append(f"[Room] Unknown portal spawn: {rid}/{portal.get('id')}")
        if "guide" not in room:
            continue
        guide = room["guide"]
        places = {p["id"] for p in room["portals"] + room["interactables"]}
        places.update(p["npc_id"] for p in room["npcs"])
        if (not isinstance(guide, dict) or not isinstance(guide.get("pins"), dict)
                or not 1 <= len(guide["pins"]) <= 15 or set(guide["pins"]) - places
                or not all(isinstance(v, str) and v.strip() for v in guide["pins"].values())
                or not all(isinstance(guide.get(k), str) and set(guide[k]) <= set(room["legend"])
                           for k in ("roads", "water"))):
            ERRORS.append(f"[Room] Invalid map guide: {rid}")


def check_households(config, rooms, plans):
    town = rooms["room_wheat_town"]
    families = config.get("households")
    doors = {p["id"]: p for p in town["interactables"] if p["id"].startswith("home_")}
    expected = set(doors) | {"portal_to_windbell_inn"}
    if not isinstance(families, dict) or set(families) != expected:
        ERRORS.append("[Town] Household directory must cover each home and the inn")
        return {}
    address = {}
    interiors = set()
    for door, family in families.items():
        if (not isinstance(family, dict) or not isinstance(family.get("members"), dict)
                or not family["members"] or not isinstance(family.get("area"), str) or not family["area"].strip()):
            ERRORS.append(f"[Town] Invalid household: {door}")
            continue
        for person, role in family["members"].items():
            if person in address or person not in plans or not isinstance(role, str) or not role.strip():
                ERRORS.append(f"[Town] Invalid household member: {person}")
            address[person] = family.get("room", town["id"])
        if "room" not in family:
            continue
        rid = family["room"]
        if (door not in doors or not isinstance(rid, str) or rid not in config["indoors"]
                or rid in interiors or not rid.startswith("room_home_")):
            ERRORS.append(f"[Town] Invalid household interior: {door}")
            continue
        interiors.add(rid)
        entrances = [p for p in town["portals"] if p["target_room"] == rid]
        exits = rooms[rid]["portals"]
        if (len(entrances) != 1 or len(exits) != 1 or exits[0]["target_room"] != town["id"]
                or math.dist(entrances[0]["pos"], doors[door]["pos"]) > 16
                or math.dist(town["spawn_points"].get(exits[0]["target_spawn"], [-100, -100]), doors[door]["pos"]) > 64):
            ERRORS.append(f"[Town] Misplaced family door: {door}")
    if set(address) != set(plans) or interiors != {rid for rid in rooms if rid.startswith("room_home_")}:
        ERRORS.append("[Town] Missing household assignment")
    for rid in config["indoors"]:
        for item in rooms[rid]["decorations"]:
            if "window_view" in item and (type(item["window_view"]) is not bool or item["layer"] != "back"):
                ERRORS.append(f"[Town] Invalid window view: {rid}")
    return address


def check_town_life(data: dict) -> None:
    config = data["town_life"]["town_life"]
    rooms = data["rooms"]["rooms"]
    shops = data["shops"]["shops"]
    town = rooms["room_wheat_town"]
    indoor = config.get("indoors")
    if (not isinstance(indoor, list) or not all(isinstance(k, str) and k in rooms for k in indoor)
            or len(set(indoor)) != len(indoor) or town["id"] in indoor):
        ERRORS.append("[Town] Invalid indoor rooms")
        return
    scope = {town["id"], *indoor}
    cast = {n["npc_id"]: rid for rid in scope for n in rooms[rid].get("npcs", [])}
    plans = config.get("residents")
    if not isinstance(plans, dict) or set(plans) != set(cast) or len(plans) > 20:
        ERRORS.append("[Town] Roster differs from town residents or does not fit guide")
        return

    def minute(v):
        return type(v) is int and 0 <= v < 1440

    def positive(v):
        return type(v) in (int, float) and math.isfinite(v) and v > 0

    outdoors = config.get("outdoors")
    if (not isinstance(outdoors, list) or not all(isinstance(r, str) and r in rooms and r not in scope for r in outdoors)
            or len(set(outdoors)) != len(outdoors)):
        ERRORS.append("[Town] Invalid outdoor rooms")
    day, night = config.get("day_start"), config.get("night_start")
    if not minute(day) or not minute(night) or day >= night:
        ERRORS.append("[Town] Invalid daylight interval")
    wake = config.get("wake_times")
    if (not minute(config.get("start_minute")) or not positive(config.get("minutes_per_second"))
            or not isinstance(wake, list) or not 1 <= len(wake) <= 3
            or not all(map(minute, wake)) or len(set(wake)) != len(wake)):
        ERRORS.append("[Town] Invalid clock or wake times")
    sky = config.get("sky")
    if (not isinstance(sky, list) or len(sky) < 2 or not all(
            isinstance(s, dict) and set(s) == {"at", "label", "tint", "light", "sun"}
            and minute(s["at"]) and isinstance(s["label"], str) and 1 <= len(s["label"].strip()) <= 2
            and type(s["light"]) in (int, float) and 0 <= s["light"] <= 1
            and type(s["sun"]) in (int, float) and -1 <= s["sun"] <= 1
            and isinstance(s.get("tint"), str) and re.fullmatch("[a-fA-F0-9]{6}", s["tint"]) for s in sky)
            or sky[0]["at"] != 0 or any(a["at"] >= b["at"] for a, b in zip(sky, sky[1:]))
            or not positive(config.get("indoor_tint")) or config["indoor_tint"] > 1
            or not positive(config.get("night_light_gain"))):
        ERRORS.append("[Town] Invalid sky or lighting")
    homes = check_households(config, rooms, plans)
    stalls = {id for id in shops if cast.get(id) == town["id"]}
    for part in ("lights", "decorations"):
        linked = [o["keeper"] for o in town[part] if "keeper" in o]
        if not all(isinstance(k, str) for k in linked) or set(linked) != stalls or len(linked) != len(stalls):
            ERRORS.append(f"[Town] Invalid booth {part}")
    for id, plan in plans.items():
        if (not isinstance(plan, dict) or not positive(plan.get("speed"))
                or not isinstance(plan.get("periods"), list) or not plan["periods"]):
            ERRORS.append(f"[Town] Invalid patrol: {id}")
            continue
        previous = None
        last_work = None
        at_home = False
        for shift in plan["periods"]:
            if (not isinstance(shift, dict) or not minute(shift.get("start"))
                    or type(shift.get("end")) is not int or not shift["start"] < shift["end"] <= 1440
                    or previous is not None and shift["start"] < previous
                    or not isinstance(shift.get("room"), str) or shift["room"] not in scope
                    or not isinstance(shift.get("task"), str) or not shift["task"].strip()
                    or shift["room"] == town["id"] and not isinstance(shift.get("area"), str)
                    or "remark" in shift and not isinstance(shift["remark"], str)):
                ERRORS.append(f"[Town] Invalid shift: {id}")
                continue
            if type(shift.get("home", False)) is not bool:
                ERRORS.append(f"[Town] Invalid home marker: {id}")
            if shift.get("home"):
                if shift["room"] != homes.get(id) or not shift.get("remark", "").strip():
                    ERRORS.append(f"[Town] Wrong address or missing home dialogue: {id}")
                at_home = True
            elif shift["room"].startswith("room_home_"):
                ERRORS.append(f"[Town] Unmarked home shift: {id}")
            elif id in shops:
                if shift["room"] != cast[id] or last_work is not None and last_work != shift["start"]:
                    ERRORS.append(f"[Town] Shop hours or location inconsistent: {id}")
                last_work = shift["end"]
            previous = shift["end"]
            room = rooms[shift["room"]]
            stops = shift.get("stops")
            if (not isinstance(stops, list) or len(stops) < 2 or not all(
                    isinstance(p, list) and len(p) == 4 and all(type(v) is int for v in p[:2])
                    and 0 <= p[0] < room["width_tiles"] * room["tile_size"]
                    and 0 <= p[1] < room["height_tiles"] * room["tile_size"]
                    and positive(p[2]) and p[3] in ("left", "right", "up", "down") for p in stops)):
                ERRORS.append(f"[Town] Invalid waypoints: {id}")
                continue
            for a, b in zip(stops, stops[1:] + stops[:1]):
                dx, dy = b[0] - a[0], b[1] - a[1]
                for key, xy in room["spawn_points"].items():
                    if not isinstance(xy, list) or len(xy) != 2 or not all(type(v) in (int, float) for v in xy):
                        continue
                    t = ((xy[0] - a[0]) * dx + (xy[1] - a[1]) * dy) / max(1, dx * dx + dy * dy)
                    t = min(1, max(0, t))
                    if math.hypot(a[0] + t * dx - xy[0], a[1] + t * dy - xy[1]) < 22:
                        ERRORS.append(f"[Town] Patrol crosses spawn: {id}/{key}")
        if id in shops and last_work is None:
            ERRORS.append(f"[Town] Missing shop shift: {id}")
        if homes.get(id, town["id"]) != town["id"] and not at_home:
            ERRORS.append(f"[Town] Missing home shift: {id}")


def check_json_data() -> dict | None:
    ERRORS.extend(contracts.check_registry(ROOT, tables.TABLES))
    try:
        data = tables.load_tables(ROOT)
    except ValueError as exc:
        ERRORS.append(f"[Data] {exc}")
        return

    check_loaded_data(data)
    return data


def check_loaded_data(data: dict) -> None:
    for name, table in data.items():
        section = "entries" if name == "codex" else name
        if not isinstance(table, dict) or not isinstance(table.get(section), dict):
            ERRORS.append(f"[Data] Missing object {name}.{section}")
            return
    previous_errors = len(ERRORS)
    for name, table in data.items():
        if name in {"battle_rules", "town_life", "shops", "audio", "journey"}:
            continue
        section = "entries" if name == "codex" else name
        for key, record in table[section].items():
            if not isinstance(record, dict) or record.get("id") != key:
                ERRORS.append(f"[Data] {name}.{key}: record id must match key")
    if len(ERRORS) > previous_errors:
        return
    ERRORS.extend(schema.check(data, ROOT))
    if len(ERRORS) > previous_errors:
        return
    ERRORS.extend(contracts.check_interactions(data))
    ERRORS.extend(contracts.check_tutorials(data["tutorials"]["tutorials"], ROOT))
    check_battle_data(data)
    if len(ERRORS) > previous_errors:
        return

    ERRORS.extend(audio.check(data, ROOT))
    ERRORS.extend(growth.check(data))
    ERRORS.extend(lore.check(data))
    theme = ROOT / "assets/themes/jrpg_theme.tres"
    ERRORS.extend(growth.check_medals(data, theme.read_text(encoding="utf8") if theme.is_file() else ""))
    check_shops(data)
    check_alchemy(data)
    check_town_life(data)
    check_field_encounters(data)
    check_story(data)
    check_save_contract(data)
    characters = data["characters"]["characters"]
    path_actions = data["path_actions"]["path_actions"]
    npcs = data["npcs"]["npcs"]
    rooms = data["rooms"]["rooms"]
    interactables = data["interactables"]["interactables"]
    dialogues = data["dialogues"]["dialogues"]
    books = data["books"]["books"]
    skits = data["skits"]["skits"]
    codex = data["codex"]["entries"]
    items = data["items"]["items"]
    skills = data["skills"]["skills"]
    enemies = data["enemies"]["enemies"]

    def check_res_path(path_str: str, ctx: str) -> None:
        if path_str and path_str.startswith("res://"):
            target = ROOT / path_str.replace("res://", "")
            if not target.exists():
                ERRORS.append(f"[Resource] Missing '{path_str}' referenced in {ctx}")

    def check_lines(lines: list, ctx: str) -> None:
        for i, line in enumerate(lines):
            if not isinstance(line.get("text"), str) or not line["text"].strip():
                ERRORS.append(f"[Data] Expected nonempty dialogue text at {ctx}[{i}]")
            mood = line.get("mood", "neutral")
            if mood not in VALID_MOODS:
                ERRORS.append(f"[Data] Invalid mood '{mood}' at {ctx}[{i}]")

    for cid, ch in characters.items():
        if ch.get("path_action_id") not in path_actions:
            ERRORS.append(f"[FK] Character '{cid}' unknown path_action_id '{ch.get('path_action_id')}'")
        check_res_path(ch.get("sprite_frames", ""), f"character:{cid}")
        check_res_path(ch.get("portrait", ""), f"character:{cid}")
        for sid in ch.get("skills", []):
            if sid not in skills:
                ERRORS.append(f"[FK] Character '{cid}' unknown skill '{sid}'")

    for pid, pa in path_actions.items():
        if pa.get("actor_id") not in characters:
            ERRORS.append(f"[FK] PathAction '{pid}' unknown actor_id '{pa.get('actor_id')}'")
        check_lines(pa.get("fallback_lines", []), f"path_action:{pid}")

    for nid, npc in npcs.items():
        check_res_path(npc.get("sprite_frames", ""), f"npc:{nid}")
        check_res_path(npc.get("portrait", ""), f"npc:{nid}")
        if npc.get("interactable_id") not in interactables:
            ERRORS.append(f"[FK] NPC '{nid}' unknown interactable_id '{npc.get('interactable_id')}'")

    def check_wind(rid: str, room: dict, ids: set[str]) -> None:
        puzzle = room.get("wind_puzzle")
        dials = {k: interactables[k]["wind_dial"] for k in ids if k in interactables and "wind_dial" in interactables[k]}
        if "wind_puzzle" not in room and not dials:
            return
        if (not isinstance(puzzle, dict) or not isinstance(puzzle.get("bridge"), dict)
                or not isinstance(puzzle.get("rules"), list) or len(dials) != 2
                or puzzle.get("labels") != ["北", "东", "南", "西"]):
            ERRORS.append(f"[Wind] Missing dual dials, directions, rules or bridge in {rid}")
            return
        headings = ("up", "right", "down", "left")
        for k, dial in dials.items():
            if (not isinstance(dial, dict) or dial.get("initial") not in headings
                    or interactables[k].get("room") != rid):
                ERRORS.append(f"[Wind] Invalid dial {k}")
        bridge = puzzle["bridge"]
        rect = bridge.get("rect")
        if (not isinstance(rect, list) or len(rect) != 4 or not all(type(v) is int for v in rect)
                or min(rect[:2]) < 0 or min(rect[2:]) < 1 or rect[0] + rect[2] > room["width_tiles"]
                or rect[1] + rect[3] > room["height_tiles"]
                or any(len(row) < rect[0] + rect[2] or "." in row[rect[0]:rect[0]+rect[2]]
                       for row in room.get("wall_grid", [])[rect[1]:rect[1]+rect[3]])
                or len(room.get("wall_grid", [])) != room["height_tiles"]):
            ERRORS.append(f"[Wind] Invalid bridge footprint in {rid}")
        if not str(bridge.get("sprite_path", "")).startswith("res://assets/"):
            ERRORS.append(f"[Wind] Invalid deck texture in {rid}")
        else:
            check_res_path(bridge["sprite_path"], rid)
        outputs = set()
        for rule in puzzle["rules"]:
            target = rule.get("directions") if isinstance(rule, dict) else None
            if (not isinstance(target, dict) or not target or not target.keys() <= dials.keys()
                    or any(v not in headings for v in target.values()) or not isinstance(rule.get("actions"), list)
                    or not rule["actions"] or not all(isinstance(a, dict) for a in rule["actions"])):
                ERRORS.append(f"[Wind] Invalid trigger in {rid}")
                continue
            first = rule["actions"][0]
            key = first.get("key")
            if (first.get("type") != "set_flag" or first.get("value", True) is not True
                    or not isinstance(key, str) or key in outputs
                    or (key == bridge.get("flag") and target.keys() != dials.keys())):
                ERRORS.append(f"[Wind] Missing or duplicate latch in {rid}")
            else:
                outputs.add(key)
        markers = room.get("encounters", [])
        if (bridge.get("flag") not in outputs or not any(
                m.get("requires_flag") == bridge.get("flag") and
                data["encounters"]["encounters"].get(m.get("id"), {}).get("clear_flag") == bridge.get("legacy_flag")
                for m in markers if isinstance(m, dict))):
            ERRORS.append(f"[Wind] Disconnected bridge and encounter in {rid}")

    spawned_ids: set[str] = set()
    for rid, room in rooms.items():
        for light in room.get("lights", []):
            pulse = light.get("pulse", 0)
            if type(pulse) not in (int, float) or not 0 <= pulse < 1:
                ERRORS.append(f"[Room] Invalid light pulse in {rid}")
        check_res_path(room.get("tileset", ""), f"room:{rid}")
        check_res_path(room.get("backdrop_path", ""), f"room:{rid}")
        w = int(room.get("width_tiles", 0))
        h = int(room.get("height_tiles", 0))
        for grid_key in ("ground_grid", "wall_grid", "overhead_grid"):
            grid = room.get(grid_key, [])
            if grid and len(grid) != h:
                ERRORS.append(f"[Room] {rid}.{grid_key} row count {len(grid)} != {h}")
            for r_i, row in enumerate(grid):
                if len(row) != w:
                    ERRORS.append(f"[Room] {rid}.{grid_key}[{r_i}] width {len(row)} != {w}")
        for obj in room.get("interactables", []):
            oid = obj.get("id", "")
            spawned_ids.add(oid)
            if oid not in interactables:
                ERRORS.append(f"[FK] Room '{rid}' references unknown interactable '{oid}'")
        check_wind(rid, room, {o.get("id") for o in room.get("interactables", [])})
        if "arrival" in room:
            arrival = room["arrival"]
            dialogue = dialogues.get(arrival.get("dialogue"), {}) if isinstance(arrival, dict) else {}
            incoming = [p for source in rooms.values() for p in source.get("portals", []) if p.get("target_room") == rid]
            reachable_gate = any(p.get("requires_flag") == arrival.get("requires_flag") or not p.get("requires_flag") for p in incoming)
            if (not dialogue.get("lines") or not any(not line.get("condition") for line in dialogue["lines"])
                    or not arrival.get("requires_flag") or not arrival.get("complete_flag")
                    or arrival["requires_flag"] == arrival["complete_flag"]
                    or not any(a.get("type") == "set_flag" and a.get("key") == arrival["complete_flag"]
                               and a.get("value", True) is True for a in dialogue.get("actions", []))
                    or not reachable_gate):
                ERRORS.append(f"[Story] Missing arrival gate, dialogue or completion in {rid}")
        offset = room.get("encounter_stage_offset", [0, 0])
        if not isinstance(offset, list) or len(offset) != 2 or not all(type(v) is int for v in offset):
            ERRORS.append(f"[Story] Invalid staging offset in {rid}")
        recovery = room.get("resume_encounters", [])
        if not isinstance(recovery, list) or any(not isinstance(k, str) or not data["encounters"]["encounters"].get(k, {}).get("story") for k in recovery):
            ERRORS.append(f"[Story] Invalid recovery encounter in {rid}")
        for npc_ref in room.get("npcs", []):
            nid = npc_ref.get("npc_id", "")
            if nid not in npcs:
                ERRORS.append(f"[FK] Room '{rid}' references unknown npc '{nid}'")
            else:
                spawned_ids.add(npcs[nid]["interactable_id"])
        for portal in room.get("portals", []):
            check_res_path(portal.get("sprite_path", ""), f"room:{rid}:portal")
            tr = portal.get("target_room", "")
            if tr not in rooms:
                ERRORS.append(f"[FK] Portal in '{rid}' targets unknown room '{tr}'")
        for dec in room.get("decorations", []):
            check_res_path(dec.get("sprite_path", ""), f"room:{rid}:decor")

    for oid, obj in interactables.items():
        if obj.get("room") not in rooms:
            ERRORS.append(f"[FK] Interactable '{oid}' references unknown room '{obj.get('room')}'")
        if oid not in spawned_ids:
            ERRORS.append(f"[Room] Interactable '{oid}' is defined in interactables.json but not placed in rooms.json")
        check_res_path(obj.get("sprite_path", ""), f"interactable:{oid}")
        if "sprite_variant" in obj:
            variant = obj["sprite_variant"]
            if (not isinstance(variant, dict) or not variant.get("flag")
                    or not str(variant.get("path", "")).startswith("res://assets/")):
                ERRORS.append(f"[Story] Invalid sprite variant for {oid}")
            else:
                check_res_path(variant["path"], f"interactable:{oid}:variant")
        for idx, entry in enumerate(obj.get("default", [])):
            check_choice_detail(oid, obj, entry)
            check_lines(entry.get("lines", []), f"interactable:{oid}:default[{idx}]")
            for c_i, ch in enumerate(entry.get("choices", [])):
                check_lines(ch.get("lines", []), f"interactable:{oid}:choice[{c_i}]")
        for pa_id, pa_spec in obj.get("path_actions", {}).items():
            if pa_id not in path_actions:
                ERRORS.append(f"[FK] Interactable '{oid}' unknown path_action '{pa_id}'")
            check_lines(pa_spec.get("lines", []), f"interactable:{oid}:pa:{pa_id}")

    for did, dlg in dialogues.items():
        check_lines(dlg.get("lines", []), f"dialogue:{did}")

    for bid, book in books.items():
        pages = book.get("pages", [])
        if not pages:
            ERRORS.append(f"[Data] Book '{bid}' has no pages")
        for p_i, page in enumerate(pages):
            if not str(page.get("body", "")).strip():
                ERRORS.append(f"[Data] Book '{bid}' page {p_i} has empty body")

    for key, quest in data["journey"]["journey"]["quests"].items():
        if "companion" in quest:
            for step in quest["steps"]:
                for scene in [step, *step.get("choices", [])]:
                    check_lines(scene["lines"], f"quest:{key}:{scene['flag']}")
    for jid, job in data["journey"]["journey"]["commissions"]["jobs"].items():
        if "scene" in job:
            check_lines(job["scene"], f"commission:{jid}")

    for sid, skit in skits.items():
        for pid in skit.get("participants", []):
            if pid not in characters:
                ERRORS.append(f"[FK] Skit '{sid}' unknown participant '{pid}'")
        check_lines(skit.get("lines", []), f"skit:{sid}")

    for eid, en in enemies.items():
        check_res_path(en.get("sprite_path", ""), f"enemy:{eid}")
        cid = en.get("codex_id", "")
        if cid and cid not in codex:
            ERRORS.append(f"[FK] Enemy '{eid}' unknown codex_id '{cid}'")
        for sk in en.get("skills", []):
            if sk not in skills:
                ERRORS.append(f"[FK] Enemy '{eid}' unknown skill '{sk}'")
        for dr in en.get("drops", []):
            if dr.get("id") not in items:
                ERRORS.append(f"[FK] Enemy '{eid}' unknown drop '{dr.get('id')}'")

    if len(ERRORS) == previous_errors:
        ERRORS.extend(progression.check(data, ROOT))


def check_scenes_and_resources() -> None:
    files = list(ROOT.rglob("*.tscn")) + list(ROOT.rglob("*.tres")) + list(ROOT.rglob("*.gd")) + [ROOT / "project.godot"]
    for p in files:
        if ".godot" in p.parts:
            continue
        txt = p.read_text(encoding="utf-8")
        for m in re.finditer(r"""["']\*?res://([^"'\n]+)["']""", txt):
            rel = m.group(1)
            if "%" in rel:
                continue
            if ".." in pathlib.Path(rel).parts or not (ROOT / rel).resolve().is_relative_to(ROOT):
                ERRORS.append(f"[ResPath] Invalid 'res://{rel}' referenced in {p.relative_to(ROOT)}")
            elif not (ROOT / rel).exists():
                ERRORS.append(f"[ResPath] Missing 'res://{rel}' referenced in {p.relative_to(ROOT)}")

        if p.suffix not in (".tscn", ".tres"):
            continue
        for kind in ("Ext", "Sub"):
            ids = re.findall(rf'^\[{kind.lower()}_resource [^\]\n]*\bid="([^"]+)"', txt, re.M)
            if len(ids) != len(set(ids)):
                ERRORS.append(f"[Scene] {p.relative_to(ROOT)} duplicate {kind}Resource ID")
            for ref in set(re.findall(rf'{kind}Resource\("([^"]+)"\)', txt)) - set(ids):
                ERRORS.append(f"[Scene] {p.relative_to(ROOT)} missing {kind}Resource '{ref}'")
        if p.suffix != ".tscn":
            continue
        tscn = p
        m = re.search(r"^\[gd_scene [^\]\n]*\bload_steps=(\d+)", txt)
        expected = len(re.findall(r"^\[(?:ext|sub)_resource ", txt, re.M)) + 1
        if m and int(m.group(1)) != expected:
            ERRORS.append(f"[Scene] {tscn.relative_to(ROOT)} load_steps={m.group(1)} != {expected}")

        nodes: set[str] = set()
        root_script = None
        ext_map = {
            eid: path
            for path, eid in re.findall(r'\[ext_resource [^\]]*path="([^"]+)"[^\]]*id="([^"]+)"\]', txt)
        }
        for block in re.split(r"\n(?=\[)", txt):
            header = block.splitlines()[0] if block.splitlines() else ""
            if header.startswith("[node "):
                nm = re.search(r'name="([^"]+)"', header)
                pm = re.search(r'parent="([^"]+)"', header)
                if pm is None:
                    sm = re.search(r'script = ExtResource\("([^"]+)"\)', block)
                    if sm:
                        root_script = ext_map.get(sm.group(1))
                elif nm is not None:
                    parent = pm.group(1)
                    name = nm.group(1)
                    nodes.add(name if parent == "." else f"{parent}/{name}")
            if "anchor_right = 1.0" in block:
                om = re.search(r"offset_right = ([0-9.]+)", block)
                if om and float(om.group(1)) > 0:
                    ERRORS.append(f"[Scene] {tscn.relative_to(ROOT)} positive offset_right with anchor_right=1.0")

        if root_script and root_script.startswith("res://"):
            gd_path = ROOT / root_script.replace("res://", "")
            if gd_path.is_file() and gd_path.resolve().is_relative_to(ROOT):
                gd_txt = gd_path.read_text(encoding="utf-8")
                for pm in re.finditer(r"\$([A-Za-z0-9_/]+)", gd_txt):
                    np = pm.group(1)
                    if np not in nodes:
                        ERRORS.append(f"[Scene] {gd_path.relative_to(ROOT)} uses '${np}' missing in {tscn.relative_to(ROOT)}")

    proj_txt = (ROOT / "project.godot").read_text(encoding="utf-8")
    for am in re.finditer(r'^([A-Za-z0-9_]+)="\*res://([^"]+)"', proj_txt, re.M):
        sname, spath = am.group(1), am.group(2)
        if not (ROOT / spath).is_file() or not (ROOT / spath).resolve().is_relative_to(ROOT):
            ERRORS.append(f"[Autoload] Missing or invalid path {spath}")
            continue
        stxt = (ROOT / spath).read_text(encoding="utf-8")
        if re.search(rf"^\s*class_name\s+{sname}\b", stxt, re.M):
            ERRORS.append(f"[Autoload] Singleton '{sname}' shadowed by class_name in {spath}")

    for uid_file in ROOT.rglob("*.uid"):
        if ".godot" in uid_file.parts:
            continue
        target = uid_file.with_suffix("")
        if not target.exists():
            ERRORS.append(f"[UID] Orphan uid file: {uid_file.relative_to(ROOT)}")


def check_duplicate_art() -> None:
    by_size: dict[int, list[pathlib.Path]] = {}
    for folder in ("assets", "docs", "tools/art"):
        for path in sorted((ROOT / folder).rglob("*")):
            if path.suffix.lower() not in cleanup.MEDIA or not path.is_file():
                continue
            candidates = by_size.setdefault(path.stat().st_size, [])
            for other in candidates:
                if filecmp.cmp(other, path, shallow=False):
                    ERRORS.append(f"[Art] Duplicate files: {other.relative_to(ROOT)} and {path.relative_to(ROOT)}")
                    break
            else:
                candidates.append(path)


def check_asset_manifest() -> None:
    manifest_path = ROOT / "data" / "asset_manifest.json"
    if not manifest_path.exists():
        ERRORS.append("[AssetManifest] Missing data/asset_manifest.json")
        return
    try:
        doc = tables.read_json(manifest_path)
    except Exception as exc:
        ERRORS.append(f"[AssetManifest] Invalid JSON: {exc}")
        return

    if not isinstance(doc, dict) or not isinstance(doc.get("assets"), dict):
        ERRORS.append("[AssetManifest] Expected an assets object")
        return
    if set(doc) != {"schema_version", "assets"} or type(doc.get("schema_version")) is not int or doc["schema_version"] != 1:
        ERRORS.append("[AssetManifest] Expected schema_version 1 and assets only")
    assets = doc["assets"]
    valid_tiers = {"procedural", "ai_processed", "final"}
    registered_paths: set[str] = set()

    for key, entry in assets.items():
        if not isinstance(entry, dict):
            ERRORS.append(f"[AssetManifest] Entry '{key}' must be an object")
            continue
        required = {"path", "tier", "category", "region", "protected"}
        if (not required <= entry.keys() or entry.keys() - required - {"expected_size"}
                or type(entry.get("protected")) is not bool
                or any(not isinstance(entry.get(k), str) or not entry[k].strip() for k in ("category", "region"))):
            ERRORS.append(f"[AssetManifest] Entry '{key}' invalid metadata")
        rel = entry.get("path")
        tier = entry.get("tier")
        if (not isinstance(rel, str) or not rel.startswith("assets/") or "\\" in rel
                or pathlib.Path(rel).as_posix() != rel or ".." in pathlib.Path(rel).parts
                or not (ROOT / rel).resolve().is_relative_to(ROOT / "assets")):
            ERRORS.append(f"[AssetManifest] Entry '{key}' invalid path {rel!r}")
            continue
        if rel in registered_paths:
            ERRORS.append(f"[AssetManifest] Duplicate path '{rel}' at '{key}'")
        registered_paths.add(rel)
        if not isinstance(tier, str) or tier not in valid_tiers:
            ERRORS.append(f"[AssetManifest] Entry '{key}' invalid tier '{tier}'")
        target = ROOT / rel
        if not target.is_file():
            ERRORS.append(f"[AssetManifest] Entry '{key}' missing file '{rel}'")
            continue
        if target.suffix.lower() in (".png", ".svg"):
            expected = entry.get("expected_size")
            actual = image_size(target)
            if actual is None:
                ERRORS.append(f"[AssetManifest] Invalid image or dimensions: {rel}")
            elif (not isinstance(expected, list) or len(expected) != 2
                  or any(type(n) is not int for n in expected) or tuple(expected) != actual):
                ERRORS.append(f"[AssetManifest] {rel} size {actual} != expected {expected}")
            elif entry.get("category") == "battlefield" and abs(actual[0] * 313 - actual[1] * 540) >= actual[1] * 540 * 0.05:
                ERRORS.append(f"[AssetManifest] {rel} battlefield {actual} must fit 540×313 within 5%")

    assets_root = ROOT / "assets"
    for p in sorted(assets_root.rglob("*")):
        if p.suffix.lower() not in (".png", ".svg", ".wav", ".ogg"):
            continue
        rel = str(p.relative_to(ROOT)).replace("\\", "/")
        if rel not in registered_paths:
            ERRORS.append(f"[AssetManifest] Untracked asset '{rel}' not in data/asset_manifest.json")

    for imp in sorted(assets_root.rglob("*.import")):
        if imp.with_suffix("").suffix.lower() not in (".png", ".svg"):
            continue
        txt = imp.read_text(encoding="utf-8")
        if re.findall(r"^mipmaps/generate=(.*)$", txt, re.M) != ["false"]:
            ERRORS.append(f"[Import] {imp.relative_to(ROOT)} must set mipmaps/generate=false exactly once")
        if re.findall(r"^compress/mode=(.*)$", txt, re.M) != ["0"]:
            ERRORS.append(f"[Import] {imp.relative_to(ROOT)} must use Lossless compress/mode=0")


def main() -> None:
    check_gd_files()
    files = project_files(ROOT)
    ERRORS.extend(architecture.check_project(ROOT, files))
    ERRORS.extend(quality.check_project(ROOT, files))
    ERRORS.extend(api.check(ROOT))
    before_data = len(ERRORS)
    data = check_json_data()
    if len(ERRORS) > before_data:
        data = None
        print("[Review] Runtime reachability requires valid data. Fix data errors and rerun lint.")
    if data is not None:
        ERRORS.extend(narrative.check(data, ROOT))
    ERRORS.extend(cleanup.check(ROOT, files, data, VALID_MOODS))
    cleanup.review_changes(ROOT)
    narrative.review_changes(ROOT)
    check_scenes_and_resources()
    check_asset_manifest()
    check_duplicate_art()
    if ERRORS:
        print(f"VALIDATION FAILED ({len(ERRORS)} issues):")
        for e in ERRORS:
            print(" -", e)
        sys.exit(1)
    print("STATIC VALIDATION PASSED (zero comments, zero hardcoding, all data/scenes/assets verified)!")


if __name__ == "__main__":
    main()
