#!/usr/bin/env python3
"""Static validator enforcing docs/standards.md and zero-hardcode contracts."""

import json
import math
import pathlib
import re
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ERRORS: list[str] = []

VALID_MOODS = {"neutral", "happy", "sweat", "surprise", "angry", "embarrassed", "sad", "serious"}
VALID_ACTIONS = {
    "add_item",
    "add_gold",
    "unlock_book",
    "unlock_codex",
    "unlock_skit",
    "add_map_progress",
    "set_flag",
    "toast",
}


def strip_strings(line: str) -> str:
    return re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', '""', line)


def check_gd_files() -> None:
    gd_dirs = [ROOT / "autoload", ROOT / "scripts", ROOT / "tests"]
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
                if str(rel) != "autoload/game_state.gd":
                    if re.search(r"GameState\.(inventory|flags|inspect_counts|path_action_used|region_progress|vitals|known_weaknesses)\s*\[[^\]]+\]\s*=", cleaned):
                        ERRORS.append(f"[AntiAvalanche] {rel}:{idx} direct mutation of GameState dict forbidden")
                    if re.search(r"GameState\.(unlocked_books|unlocked_codex|unlocked_skits|watched_skits|party_ids)\.(append|clear|erase)\b", cleaned):
                        ERRORS.append(f"[AntiAvalanche] {rel}:{idx} direct mutation of GameState array forbidden")
            for banned in ("Image.create", "ImageTexture.create_from_image", "StyleBoxFlat.new", "SystemFont.new"):
                if banned in text:
                    ERRORS.append(f"[NoHardcode] {rel} contains banned runtime builder '{banned}'")


def check_battle_data(data: dict) -> None:
    rules = data["battle_rules"]["battle_rules"]
    encounters = data["encounters"]["encounters"]
    skills = data["skills"]["skills"]
    enemies = data["enemies"]["enemies"]
    weapons = {"bow", "shield", "staff", "dagger", "sword", "axe", "none"}
    elements = {"wind", "fire", "ice", "lightning", "leaf", "dark", "none"}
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
    for key in ("attack_factor", "defense_factor", "escape_speed_factor"):
        if not number(rules.get(key)) or rules[key] <= 0:
            fail("battle_rules", key)
    for key in ("weakness_multiplier", "break_multiplier", "critical_multiplier"):
        if not number(rules.get(key)) or rules[key] < 1:
            fail("battle_rules", key)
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
        if not isinstance(ids, list) or not ids or any(not isinstance(i, str) or i not in enemies for i in ids):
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
            if skill.get("hits") or skill.get("target") != "all_allies":
                fail(key, "heal_hp target/hits")
        if "reveal_weakness" in skill:
            if skill["reveal_weakness"] is not True or skill.get("hits") or skill.get("target") != "single_enemy":
                fail(key, "reveal_weakness")

    for key, hero in data["characters"]["characters"].items():
        stats = hero.get("stats", {})
        integer_fields(stats, key, ("level", "max_hp", "atk", "spd"), 1)
        integer_fields(stats, key, ("max_sp", "def"), 0)
        if str(hero.get("weapon_type")) not in weapons:
            fail(key, "weapon_type")
        for sid in hero.get("skills", []):
            skill = skills.get(sid, {})
            if skill.get("hits") and str(skill.get("target")) not in hero_targets:
                fail(key, f"skill target {sid}")
            if hero.get("initial_in_party") and not any(skill.get(k) for k in ("hits", "heal_hp", "reveal_weakness")):
                fail(key, f"unsupported starting skill {sid}")

    for key, foe in enemies.items():
        integer_fields(foe, key, ("level", "max_hp", "max_shield", "atk", "spd"), 1)
        integer_fields(foe, key, ("def", "exp_reward", "gold_reward"), 0)
        tags = foe.get("weaknesses")
        if (not isinstance(tags, list) or not tags or any(not isinstance(t, str) or t not in (weapons | elements) - {"none"} for t in tags)
                or len(set(tags)) != len(tags)):
            fail(key, "weaknesses")
        if not foe.get("skills"):
            fail(key, "skills")
        for sid in foe.get("skills", []):
            skill = skills.get(sid, {})
            if str(skill.get("target")) not in enemy_targets or not skill.get("hits") or skill.get("sp_cost") != 0:
                fail(key, f"enemy skill {sid}")
        for drop in foe["drops"]:
            if not number(drop.get("chance")) or not 0 <= drop["chance"] <= 1:
                fail(key, "drop chance")

    for key, item in data["items"]["items"].items():
        effect = item.get("battle_effect")
        if effect is not None:
            if not isinstance(effect, dict) or effect.get("type") not in ("heal_hp", "heal_sp"):
                fail(key, "battle_effect")
            else:
                integer_fields(effect, key, ("value",), 1)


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
            if obj.get("type") == "set_flag" and obj.get("value", True) is True:
                writers.add(str(obj.get("key", "")))
            for value in obj.values():
                find_writers(value)
        elif isinstance(obj, list):
            for value in obj:
                find_writers(value)

    def point(pair: object) -> bool:
        return (isinstance(pair, list) and len(pair) == 2
                and all(type(n) in (int, float) and math.isfinite(n) for n in pair))

    def valid_spawn(room_id: object, key: object) -> bool:
        return (isinstance(room_id, str) and isinstance(key, str)
                and point(rooms.get(room_id, {}).get("spawn_points", {}).get(key)))

    find_writers(data["interactables"])
    find_writers(data["dialogues"])
    defeat = data["battle_rules"]["battle_rules"].get("defeat")
    if (not isinstance(defeat, dict) or not valid_spawn(defeat.get("room"), defeat.get("spawn"))
            or type(defeat.get("min_fee")) is not int or type(defeat.get("max_fee")) is not int
            or not 0 <= defeat["min_fee"] <= defeat["max_fee"]
            or type(defeat.get("gold_rate")) not in (int, float) or not 0 <= defeat["gold_rate"] <= 1):
        ERRORS.append("[Battle] Invalid battle_rules.defeat destination or fee")

    for eid, encounter in encounters.items():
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
            if (not point(pos) or not point(size) or min(size) <= 0
                    or type(scale) not in (int, float) or not math.isfinite(scale) or scale <= 0
                    or not 0 <= pos[0] < room["width_tiles"] * room["tile_size"]
                    or not 0 <= pos[1] < room["height_tiles"] * room["tile_size"]):
                ERRORS.append(f"[Battle] Invalid bounds/scale for {eid} in {rid}")
            for foe in encounters[eid]["enemies"]:
                if not foes[foe].get("sprite_path"):
                    ERRORS.append(f"[Battle] Missing enemy sprite for {foe} in {eid}")
        for portal in room.get("portals", []):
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


def check_save_contract(data: dict) -> None:
    rooms = data["rooms"]["rooms"]
    for rid, room in rooms.items():
        spawns = room.get("spawn_points")
        point = spawns.get("default") if isinstance(spawns, dict) else None
        if (not isinstance(point, list) or len(point) != 2
                or not all(type(n) in (int, float) and math.isfinite(n) for n in point)
                or not 0 <= point[0] < room["width_tiles"] * room["tile_size"]
                or not 0 <= point[1] < room["height_tiles"] * room["tile_size"]):
            ERRORS.append(f"[Save] Missing or out-of-bounds default spawn in {rid}")

    schema = (ROOT / "docs/data_schema.md").read_text(encoding="utf-8")
    section = schema.partition("## 3. 存档 JSON")[2]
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


def check_json_data() -> None:
    required_files = [
        "characters",
        "path_actions",
        "npcs",
        "rooms",
        "interactables",
        "dialogues",
        "books",
        "skits",
        "codex",
        "items",
        "skills",
        "enemies",
        "battle_rules",
        "encounters",
    ]
    data: dict[str, dict] = {}
    for name in required_files:
        p = ROOT / "data" / f"{name}.json"
        if not p.exists():
            ERRORS.append(f"[Data] Missing data/{name}.json")
            return
        try:
            data[name] = json.loads(p.read_text(encoding="utf-8"))
        except Exception as exc:
            ERRORS.append(f"[Data] Invalid JSON in data/{name}.json: {exc}")
            return

    for name, table in data.items():
        section = "entries" if name == "codex" else name
        if not isinstance(table, dict) or not isinstance(table.get(section), dict):
            ERRORS.append(f"[Data] Missing object {name}.{section}")
            return
    previous_errors = len(ERRORS)
    check_battle_data(data)
    if len(ERRORS) > previous_errors:
        return

    check_field_encounters(data)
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
            if not str(line.get("text", "")).strip():
                ERRORS.append(f"[Data] Empty dialogue text at {ctx}[{i}]")
            mood = line.get("mood", "neutral")
            if mood not in VALID_MOODS:
                ERRORS.append(f"[Data] Invalid mood '{mood}' at {ctx}[{i}]")

    def check_actions(actions: list, ctx: str) -> None:
        for act in actions or []:
            t = act.get("type", "")
            if t not in VALID_ACTIONS:
                ERRORS.append(f"[Data] Invalid action type '{t}' at {ctx}")
            elif t == "add_item" and act.get("id") not in items:
                ERRORS.append(f"[FK] Unknown item '{act.get('id')}' at {ctx}")
            elif t == "unlock_book" and act.get("id") not in books:
                ERRORS.append(f"[FK] Unknown book '{act.get('id')}' at {ctx}")
            elif t == "unlock_codex" and act.get("id") not in codex:
                ERRORS.append(f"[FK] Unknown codex '{act.get('id')}' at {ctx}")
            elif t == "unlock_skit" and act.get("id") not in skits:
                ERRORS.append(f"[FK] Unknown skit '{act.get('id')}' at {ctx}")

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

    spawned_ids: set[str] = set()
    for rid, room in rooms.items():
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
        for idx, entry in enumerate(obj.get("default", [])):
            check_lines(entry.get("lines", []), f"interactable:{oid}:default[{idx}]")
            check_actions(entry.get("actions", []), f"interactable:{oid}:default[{idx}]")
            for c_i, ch in enumerate(entry.get("choices", [])):
                check_lines(ch.get("lines", []), f"interactable:{oid}:choice[{c_i}]")
                check_actions(ch.get("actions", []), f"interactable:{oid}:choice[{c_i}]")
        for pa_id, pa_spec in obj.get("path_actions", {}).items():
            if pa_id not in path_actions:
                ERRORS.append(f"[FK] Interactable '{oid}' unknown path_action '{pa_id}'")
            cost_item = pa_spec.get("cost_item", "")
            if cost_item and cost_item not in items:
                ERRORS.append(f"[FK] Interactable '{oid}' path_action '{pa_id}' unknown cost_item '{cost_item}'")
            check_lines(pa_spec.get("lines", []), f"interactable:{oid}:pa:{pa_id}")
            check_actions(pa_spec.get("actions", []), f"interactable:{oid}:pa:{pa_id}")

    for did, dlg in dialogues.items():
        check_lines(dlg.get("lines", []), f"dialogue:{did}")
        check_actions(dlg.get("actions", []), f"dialogue:{did}")

    for bid, book in books.items():
        pages = book.get("pages", [])
        if not pages:
            ERRORS.append(f"[Data] Book '{bid}' has no pages")
        for p_i, page in enumerate(pages):
            if not str(page.get("body", "")).strip():
                ERRORS.append(f"[Data] Book '{bid}' page {p_i} has empty body")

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


def check_scenes_and_resources() -> None:
    files = list(ROOT.rglob("*.tscn")) + list(ROOT.rglob("*.tres")) + list(ROOT.rglob("*.gd")) + [ROOT / "project.godot"]
    for p in files:
        if ".godot" in p.parts:
            continue
        txt = p.read_text(encoding="utf-8")
        for m in re.finditer(r'"\*?res://([^"]+)"', txt):
            rel = m.group(1)
            if "%" in rel:
                continue
            if not (ROOT / rel).exists():
                ERRORS.append(f"[ResPath] Missing 'res://{rel}' referenced in {p.relative_to(ROOT)}")

    for tscn in sorted(ROOT.rglob("*.tscn")):
        if ".godot" in tscn.parts:
            continue
        txt = tscn.read_text(encoding="utf-8")
        m = re.search(r"\[gd_scene load_steps=(\d+) format=3\]", txt)
        ext_ids = re.findall(r'\[ext_resource [^\]]*id="([^"]+)"\]', txt)
        sub_ids = re.findall(r'\[sub_resource [^\]]*id="([^"]+)"\]', txt)
        expected = len(ext_ids) + len(sub_ids) + 1
        if m and int(m.group(1)) != expected:
            ERRORS.append(f"[Scene] {tscn.relative_to(ROOT)} load_steps={m.group(1)} != {expected}")
        for ref in re.findall(r'ExtResource\("([^"]+)"\)', txt):
            if ref not in ext_ids:
                ERRORS.append(f"[Scene] {tscn.relative_to(ROOT)} missing ExtResource '{ref}'")
        for ref in re.findall(r'SubResource\("([^"]+)"\)', txt):
            if ref not in sub_ids:
                ERRORS.append(f"[Scene] {tscn.relative_to(ROOT)} missing SubResource '{ref}'")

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
            if gd_path.exists():
                gd_txt = gd_path.read_text(encoding="utf-8")
                for pm in re.finditer(r"\$([A-Za-z0-9_/]+)", gd_txt):
                    np = pm.group(1)
                    if np not in nodes:
                        ERRORS.append(f"[Scene] {gd_path.relative_to(ROOT)} uses '${np}' missing in {tscn.relative_to(ROOT)}")

    proj_txt = (ROOT / "project.godot").read_text(encoding="utf-8")
    for am in re.finditer(r'^([A-Za-z0-9_]+)="\*res://([^"]+)"', proj_txt, re.M):
        sname, spath = am.group(1), am.group(2)
        stxt = (ROOT / spath).read_text(encoding="utf-8")
        if re.search(rf"^\s*class_name\s+{sname}\b", stxt, re.M):
            ERRORS.append(f"[Autoload] Singleton '{sname}' shadowed by class_name in {spath}")

    for uid_file in ROOT.rglob("*.uid"):
        if ".godot" in uid_file.parts:
            continue
        target = uid_file.with_suffix("")
        if not target.exists():
            ERRORS.append(f"[UID] Orphan uid file: {uid_file.relative_to(ROOT)}")


def _read_png_size(path: pathlib.Path) -> tuple[int, int] | None:
    try:
        header = path.read_bytes()[:24]
        if len(header) < 24 or header[:8] != b"\x89PNG\r\n\x1a\n":
            return None
        w, h = struct.unpack(">II", header[16:24])
        return (w, h)
    except Exception:
        return None


def check_asset_manifest() -> None:
    manifest_path = ROOT / "data" / "asset_manifest.json"
    if not manifest_path.exists():
        ERRORS.append("[AssetManifest] Missing data/asset_manifest.json")
        return
    try:
        doc = json.loads(manifest_path.read_text(encoding="utf-8"))
    except Exception as exc:
        ERRORS.append(f"[AssetManifest] Invalid JSON: {exc}")
        return

    assets = doc.get("assets", {})
    valid_tiers = {"procedural", "ai_processed", "final"}
    registered_paths: set[str] = set()

    for key, entry in assets.items():
        rel = str(entry.get("path", "")).replace("\\", "/")
        tier = str(entry.get("tier", ""))
        if not rel:
            ERRORS.append(f"[AssetManifest] Entry '{key}' missing path")
            continue
        registered_paths.add(rel)
        if tier not in valid_tiers:
            ERRORS.append(f"[AssetManifest] Entry '{key}' invalid tier '{tier}'")
        target = ROOT / rel
        if not target.exists():
            ERRORS.append(f"[AssetManifest] Entry '{key}' missing file '{rel}'")
            continue
        if target.suffix.lower() == ".png":
            expected = entry.get("expected_size")
            actual = _read_png_size(target)
            if actual is None:
                ERRORS.append(f"[AssetManifest] Invalid PNG header: {rel}")
            elif not isinstance(expected, list) or len(expected) != 2 or (int(expected[0]), int(expected[1])) != actual:
                ERRORS.append(f"[AssetManifest] {rel} size {actual} != expected {expected}")

    assets_root = ROOT / "assets"
    for p in sorted(list(assets_root.rglob("*.png")) + list(assets_root.rglob("*.wav")) + list(assets_root.rglob("*.ogg"))):
        rel = str(p.relative_to(ROOT)).replace("\\", "/")
        if rel not in registered_paths:
            ERRORS.append(f"[AssetManifest] Untracked asset '{rel}' not in data/asset_manifest.json")

    for imp in sorted(assets_root.rglob("*.png.import")):
        txt = imp.read_text(encoding="utf-8")
        if "mipmaps/generate=true" in txt:
            ERRORS.append(f"[Import] {imp.relative_to(ROOT)} has mipmaps enabled (must be false for pixel art)")
        if "compress/mode=0" not in txt:
            ERRORS.append(f"[Import] {imp.relative_to(ROOT)} must use Lossless compress/mode=0")


def main() -> None:
    check_gd_files()
    check_json_data()
    check_scenes_and_resources()
    check_asset_manifest()
    if ERRORS:
        print(f"VALIDATION FAILED ({len(ERRORS)} issues):")
        for e in ERRORS:
            print(" -", e)
        sys.exit(1)
    print("STATIC VALIDATION PASSED (zero comments, zero hardcoding, all data/scenes/assets verified)!")


if __name__ == "__main__":
    main()
