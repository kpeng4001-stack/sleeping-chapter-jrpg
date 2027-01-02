"""Validate the progression tables and their links to combat and field guidance."""

import math
import re


def _valid_milestones(rows: object, cap: int) -> bool:
    if not isinstance(rows, list) or not rows:
        return False
    previous = 1
    for row in rows:
        if not isinstance(row, dict) or set(row) - {"study_points"} != {"name", "stat", "level", "value"}:
            return False
        if "study_points" in row and (type(row["study_points"]) is not int or not 1 <= row["study_points"] <= 99):
            return False
        if (type(row["level"]) is not int or not previous < row["level"] <= cap
                or not isinstance(row["name"], str) or not 1 <= len(row["name"].strip()) <= 6
                or row["stat"] not in ("max_hp", "max_sp", "atk", "def", "spd")
                or type(row["value"]) is not int or not 1 <= row["value"] <= 999):
            return False
        previous = row["level"]
    return True


def _valid_curve(rules: dict) -> bool:
    total = 0
    for level in range(1, rules["cap"]):
        try:
            cost = math.floor(float(rules["exp_factor"]) * math.pow(level, rules["exp_power"])
                              + float(rules["exp_linear"]) * level)
        except (OverflowError, ValueError):
            return False
        total += cost
        if cost < 1 or total > 2**53 - 1:
            return False
    return True


def check_medals(data: dict, theme: str) -> list[str]:
    expected = set(data["skills"]["skills"])
    for hero in data["characters"]["characters"].values():
        talents = hero.get("talents")
        if isinstance(talents, dict):
            expected.update(talents)
    bound = dict(re.findall(r'^Technique/icons/(\w+)\s*=\s*SubResource\("(.+?)"\)', theme, re.M))
    regions = {key: (sheet, rect) for key, sheet, rect in re.findall(
        r'^\[sub_resource type="AtlasTexture" id="(\w+)"\]\natlas = ExtResource\("(\w+)"\)\nregion = Rect2\(([^)]+)\)',
        theme, re.M)}
    errors = []
    used = {}
    for key in sorted(expected):
        cell = regions.get(bound.get(key))
        if cell is None:
            errors.append(f"[Growth] jrpg_theme.tres missing Technique/icons/{key}")
        elif cell in used:
            errors.append(f"[Growth] shared medal for Technique/icons/{key} and {used[cell]}")
        else:
            used[cell] = key
    seals = {"Command": ("ATTACK", "SKILL", "ITEM", "DEFEND", "ESCAPE"),
             "Quest": ("active", "tracked", "done", "offered", "ready")}
    for group, keys in seals.items():
        icons = dict(re.findall(rf'^{group}/icons/(\w+)\s*=\s*SubResource\("(.+?)"\)', theme, re.M))
        for key in keys:
            if key not in icons or list(icons.values()).count(icons[key]) != 1:
                errors.append(f"[Growth] jrpg_theme.tres missing or shared {group}/icons/{key}")
    return errors


def check(data: dict) -> list[str]:
    errors = _weapon_trials(data) + _reforge(data)
    rules = data["battle_rules"]["battle_rules"].get("growth")
    if not isinstance(rules, dict):
        return ["[Growth] Missing growth rules"]

    def positive(value):
        return (type(value) is int and 0 < value < 2**63) or (type(value) is float and math.isfinite(value) and value > 0)

    def integer(value):
        return type(value) is int and value > 0

    for field in ("cap", "passive_slots"):
        if not integer(rules.get(field)):
            errors.append(f"[Growth] Invalid {field}")
    for field in ("exp_factor", "exp_power", "exp_linear"):
        if not positive(rules.get(field)):
            errors.append(f"[Growth] Invalid {field}")
    rewards = rules.get("quest_exp")
    if (not isinstance(rewards, dict) or not isinstance(rules.get("unlock_flag"), str)
            or rules["unlock_flag"] not in rewards or "unlock_exp" in rules
            or not all(isinstance(k, str) and k.startswith("flag_") and integer(v) for k, v in rewards.items())):
        errors.append("[Growth] Invalid quest_exp or missing unlock reward")
    flags = rules.get("point_flags")
    if (not isinstance(rules.get("unlock_flag"), str) or not isinstance(flags, list)
            or not all(isinstance(k, str) for k in flags) or len(set(flags)) != len(flags)):
        errors.append("[Growth] Invalid unlock_flag or duplicate point_flags")
    for field, base, valid in (("rank_levels", 1, integer), ("rank_costs", 0, integer), ("rank_bonus", 0, positive)):
        values = rules.get(field)
        if (not isinstance(values, list) or len(values) != 5 or type(values[0]) is not int
                or values[0] != base or not all(valid(v) for v in values[1:]) or any(a >= b for a, b in zip(values, values[1:]))):
            errors.append(f"[Growth] Invalid {field}")
    if errors:
        return errors
    if not _valid_milestones(rules.get("milestones"), rules["cap"]):
        errors.append("[Growth] Invalid milestones")
    if rules["cap"] > 1000 or rules["rank_levels"][-1] > rules["cap"]:
        errors.append("[Growth] Invalid level bounds")
    elif not _valid_curve(rules):
        errors.append("[Growth] Invalid exp_curve: each level must cost at least 1 EXP and total must fit JSON integer precision")

    if rules.get("active_slots") != 3 or rules["passive_slots"] != 2:
        errors.append("[Growth] Invalid loadout capacity")
    skills = data["skills"]["skills"]
    for key, skill in skills.items():
        if "self_heal" in skill and (not integer(skill["self_heal"]) or not skill.get("hits")):
            errors.append(f"[Growth] Invalid {key}.self_heal")
    objectives = set()
    companion_courses = {"noah": "skill_comet", "fina": "skill_silk", "amu": "skill_briar", "kasim": "skill_tack"}
    talents_by_hero = {
        "raine": {"ink", "co_draw", "familiar", "draw", "focus", "trail", "rangefinder", "relay"},
        "hilda": {"apron", "extra", "ember", "simmer", "wall", "rescue", "banked", "warmth"},
        "noah": {"zenith", "chart"}, "fina": {"bid", "change"},
        "amu": {"poultice", "dew"}, "kasim": {"ballast", "squall"},
    }
    signatures = {
        "mia": ("valve_watch", "pressure valve spikes", "spares siding"),
        "eve": ("hound", "snowtrail volley_track homing", "den heel"),
        "roland": ("duelist", "glove salute scabbard", "barehand courtesy"),
        "viola": ("bidding", "auction sold bad_lot", "reserve grand_guest"),
        "finn": ("patrol", "rollcall whistle relief", "sentry_meal alley"),
        "tov": ("bellsmith", "chime handrail redirect_chime", "overtone hush"),
        "mira": ("apiary", "swarm migrate nectar", "bloom hive_return"),
        "saen": ("porcelain", "inhale exhale fissure", "compress untie"),
        "moss": ("herbalist", "gather roast grind", "basket paper"),
        "postman_joe": ("courier", "post express last_run", "empty_bag return_post"),
        "miye": ("catbell", "pounce rebound prowl", "sunbath velvet"),
    }
    cast = data["characters"]["characters"]
    if set(cast) != set(talents_by_hero) | set(signatures):
        errors.append("[Growth] Missing or unexpected party member")
    for actor, (trait, moves, talents) in signatures.items():
        ids = ["skill_" + move for move in moves.split()]
        profile = cast.get(actor, {})
        if (profile.get("trait") != trait or profile.get("skills") != ids[:2]
                or not isinstance(profile.get("trait_text"), str) or not profile["trait_text"].strip()
                or profile.get("initial_in_party") is not False):
            errors.append(f"[Growth] Invalid signature for {actor}")
        companion_courses[actor] = ids[2]
        talents_by_hero[actor] = set(talents.split())
        for sid in ids:
            if skills.get(sid, {}).get("technique") != sid[6:]:
                errors.append(f"[Growth] Invalid signature move {sid}")
    techniques = {
        "raine": ["redirect", "ambush", "delay", "promise", "path", "tailwind", "skyline", "route"],
        "hilda": ["cover", "share", "flare", "soup", "counter", "stoke", "banquet", "bulwark"],
    }
    targets = {"single_enemy": {"redirect", "ambush", "delay", "bash", "tailwind", "stoke", "halfmoon_gavel"},
               "all_enemies": {"flare", "skyline", "polar_stars", "sandship_gale"},
               "single_ally": {"promise", "path", "share", "soup", "cover"},
               "all_allies": {"counter", "route", "bulwark", "banquet", "meal", "canopy_bloom"}}
    for move, group in (("pocket_check", "single_enemy"), ("lullaby_spore", "all_enemies"), ("captain_shanty", "all_allies")):
        targets[group].add(move)
        if skills.get("skill_" + move, {}).get("technique") != move:
            errors.append(f"[Growth] Invalid technique for {move}")
    supports = {"valve", "whistle", "handrail", "inhale", "post", "express"}
    targets["single_ally"].update({"inhale", "post"})
    targets["all_allies"].update({"handrail", "express"})
    for _, moves, _ in signatures.values():
        targets["single_enemy"].update(set(moves.split()) - targets["single_ally"] - targets["all_allies"])
    cooking = ("meal", "share", "soup", "banquet")
    healing_techniques = (*cooking, "canopy_bloom")
    for sid, skill in skills.items():
        kind = skill.get("technique")
        if kind is not None and (not isinstance(kind, str) or kind not in targets.get(skill.get("target"), set())
                                 or bool(skill["hits"]) != (kind not in supports and skill["target"] in {"single_enemy", "all_enemies"})
                                 or ("heal_hp" in skill) != (kind in healing_techniques)):
            errors.append(f"[Growth] Invalid technique {sid}")
        if ("line" in skill) != sid.startswith("ex_") or ("line" in skill and not str(skill["line"] or "").strip()):
            errors.append(f"[Growth] Invalid EX line {sid}")
    elements = {"light", "dark", "wind", "fire", "ice", "lightning", "leaf"}
    traits = data["battle_rules"]["battle_rules"].get("keepsake_traits")
    effects = {"relay", "siphon", "tailwind", "kindle", "frost", "charge", "herb", "guide", "serving", "stoke"}
    if (not isinstance(traits, dict) or set(traits) != effects
            or not all(isinstance(row, dict) and set(row) == {"name", "description"}
                       and isinstance(row["name"], str) and 1 <= len(row["name"].strip()) <= 5
                       and isinstance(row["description"], str) and 1 <= len(row["description"].strip()) <= 26
                       for row in traits.values())):
        errors.append("[Growth] Invalid keepsake_traits")
    special = {"guide": "raine", "serving": "hilda", "stoke": "hilda"}
    owned = set(data["items"]["items"])
    for key, hero in data["characters"]["characters"].items():
        keepsakes = hero.get("keepsakes")
        if (not isinstance(keepsakes, dict) or len(keepsakes) != len(elements) or owned.intersection(keepsakes)
                or not all(isinstance(k, str) and re.fullmatch(r"[a-z][a-z0-9_]*", k) for k in keepsakes)
                or not all(isinstance(row, dict) and set(row) == {"name", "element", "trait"}
                           and isinstance(row["name"], str) and 1 <= len(row["name"].strip()) <= 6
                           and isinstance(row["element"], str) and isinstance(row["trait"], str)
                           and row["trait"] in effects and special.get(row["trait"], key) == key
                           for row in keepsakes.values())
                or len({row["trait"] for row in keepsakes.values()}) != len(elements)
                or {row["element"] for row in keepsakes.values()} != elements):
            errors.append(f"[Growth] Invalid {key}.keepsakes")
        else:
            owned.update(keepsakes)
        stats = hero.get("stats")
        level = stats.get("level") if isinstance(stats, dict) else None
        rates = hero.get("per_level")
        attributes = {"strength", "agility", "vitality", "intelligence"}
        if hero.get("attack_attribute") not in ("strength", "agility", "intelligence"):
            errors.append(f"[Growth] Invalid {key}.attack_attribute")
        if (not isinstance(stats, dict) or set(stats) != attributes | {"level", "max_hp", "max_sp", "atk", "def", "spd"}
                or not all(integer(stats[a]) and stats[a] <= 999 for a in attributes)):
            errors.append(f"[Growth] Invalid {key}.stats")
        if (not isinstance(rates, dict) or set(rates) != attributes
                or not all(positive(v) and v <= 99 and round(v, 1) == v for v in rates.values()) or not integer(level) or level > rules["cap"]):
            errors.append(f"[Growth] Invalid {key}.per_level or level")
        if key not in signatures and "trait" in hero and (hero["trait"] not in ("red_mark", "embers") or not isinstance(hero.get("trait_text"), str)
                                or not hero["trait_text"].strip()):
            errors.append(f"[Growth] Invalid {key}.trait")
        if key != "hilda":
            for field in ("skills", "study_skill", "advanced", "ex_skills"):
                entries = hero.get(field, [])
                ids = entries if isinstance(entries, list) else [entries]
                if any(skills.get(s, {}).get("technique") in cooking for s in ids if isinstance(s, str)):
                    errors.append(f"[Growth] Only Hilda can learn cooking skills: {key}.{field}")
        companion_ex = {
            "noah": (["ex_polar_stars"], "polar_stars", "flag_ch2_completed"),
            "fina": (["ex_halfmoon_gavel"], "halfmoon_gavel", "flag_ch3_completed"),
            "amu": (["ex_canopy_bloom"], "canopy_bloom", "flag_ch4_completed"),
            "kasim": (["ex_sandship_gale"], "sandship_gale", "flag_ch5_completed"),
        }
        if key in companion_courses:
            expected_ex = companion_ex.get(key)
            if (hero.get("study_skill") != companion_courses[key] or "advanced" in hero
                    or (expected_ex is None and "ex_skills" in hero)):
                errors.append(f"[Growth] Invalid {key}.study_skill or unsupported additional pages")
            elif expected_ex is not None:
                ex_ids, ex_tech, ex_flag = expected_ex
                if (hero.get("ex_skills") != ex_ids or any(s not in skills for s in ex_ids)
                        or skills[ex_ids[0]].get("technique") != ex_tech
                        or skills[ex_ids[0]].get("unlock_flag") != ex_flag):
                    errors.append(f"[Growth] Invalid {key}.ex_skills")
        if "study_skill" in hero or hero.get("initial_in_party"):
            sid = hero.get("study_skill")
            skill = skills.get(sid, {}) if isinstance(sid, str) else {}
            if (sid in hero["skills"] or "unlock_flag" in skill or not integer(skill.get("learn_level")) or skill["learn_level"] > rules["cap"]
                    or not integer(skill.get("learn_cost")) or skill.get("target") not in ("single_enemy", "all_enemies")
                    or not skill.get("hits") or skill.get("weapon_type") != hero["weapon_type"]):
                errors.append(f"[Growth] Invalid {key}.study_skill")
        if key in techniques:
            advanced, ex = hero.get("advanced"), hero.get("ex_skills")
            chain = hero.get("ex_quest")
            if (not isinstance(chain, list) or len(chain) != 4 or not hero.get("quest_title")
                    or not all(isinstance(step, dict) and isinstance(step.get("object"), str)
                               and isinstance(step.get("complete_flag"), str) for step in chain)):
                errors.append(f"[Growth] Invalid {key}.ex_quest")
                continue
            flags = [step["complete_flag"] for step in chain]
            for step in chain:
                obj = step["object"]
                quest = data["interactables"]["interactables"].get(obj, {}).get("quest")
                choices = quest.get("choices") if isinstance(quest, dict) else None
                if (obj in objectives or not step.get("goal") or set(step) - {"object", "goal", "complete_flag", "requires_flag", "gate_hint"}
                        or ("requires_flag" in step) != bool(step.get("gate_hint"))
                        or not isinstance(choices, list) or len(choices) < 2 or not all(isinstance(c, dict) for c in choices)
                        or [c["actions"] for c in choices if "actions" in c] != [[{"type": "set_flag", "key": step["complete_flag"], "value": True}]]):
                    errors.append(f"[Growth] Invalid {key}.ex_quest at {obj}")
                objectives.add(obj)
            if (not isinstance(advanced, list) or len(advanced) != 6 or not isinstance(ex, list) or len(ex) != 2
                    or not all(isinstance(i, str) and i in skills for i in advanced + ex)
                    or [skills[i].get("technique") for i in advanced + ex] != techniques[key]
                    or any(not integer(skills[i].get("learn_level")) or skills[i]["learn_level"] > rules["cap"]
                           or not integer(skills[i].get("learn_cost")) for i in advanced)
                    or [skills[i].get("unlock_flag") for i in advanced + ex] != [None] * 3 + [flags[0], flags[2], None, flags[1], flags[3]]):
                errors.append(f"[Growth] Invalid {key}.advanced or ex_skills")
        talents = hero.get("talents", {})
        if not isinstance(talents, dict):
            errors.append(f"[Growth] Invalid {key}.talents")
            continue
        if set(talents) != talents_by_hero.get(key, set()):
            errors.append(f"[Growth] Invalid {key}.talents roster")
        if "study_skill" in hero:
            paths = hero.get("study_paths")
            valid = (isinstance(paths, list) and bool(paths)
                     and all(isinstance(row, list) and len(row) >= 2 and row[0] in hero["skills"]
                             and all(isinstance(s, str) for s in row) for row in paths))
            leaves = [sid for row in paths for sid in row[1:]] if valid else []
            if (not valid or not isinstance(hero["study_skill"], str)
                    or set(row[0] for row in paths) != set(hero["skills"])
                    or len(set(leaves)) != len(leaves) or set(leaves) != {hero["study_skill"]} | {t for t, v in talents.items() if isinstance(v, dict) and "learn_level" not in v}):
                errors.append(f"[Growth] Invalid {key}.study_paths")
        for name, talent in talents.items():
            values = talent.get("values") if isinstance(talent, dict) else None
            if (name in skills
                    or not isinstance(values, list) or len(values) != 2
                    or not integer(talent.get("learn_level", 1)) or talent.get("learn_level", 1) > rules["cap"]
                    or not all(integer(v) for v in values) or not isinstance(talent.get("name"), str)
                    or not talent["name"].strip() or not isinstance(talent.get("description"), str)
                    or not re.fullmatch(r"(?:[^%]|%%)*%d(?:[^%]|%%)*", talent["description"])):
                errors.append(f"[Growth] Invalid {key}.talents.{name}")
    for key, room in data["rooms"]["rooms"].items():
        if "hints" not in room:
            continue
        hints = room["hints"]
        if not isinstance(hints, list) or not hints:
            errors.append(f"[Room] Invalid {key}.hints")
            continue
        for i, hint in enumerate(hints):
            condition = hint.get("condition") if isinstance(hint, dict) else None
            if (not isinstance(condition, dict) or not isinstance(hint.get("text"), str) or not hint["text"].strip()
                    or ("pin" in hint and (not isinstance(hint["pin"], str)
                                           or hint["pin"] not in room.get("guide", {}).get("pins", {})))
                    or (condition != {} if i == len(hints) - 1 else set(condition) != {"flag"})):
                errors.append(f"[Room] Invalid {key}.hints[{i}] or missing final fallback")
    return errors


def _weapon_trials(data: dict) -> list[str]:
    errors = []
    regions = {hero.get("region") for hero in data["characters"]["characters"].values()}
    routes = {
        "hive": ("shield", "inspect", "cover"),
        "kiln": ("shield", "full_heat", "ignite"),
        "supper": ("shield", "soup", "overflow"),
        "messenger": ("bow", "break", "marked_gale"),
        "patience": ("bow", "delay", "broken_hit"),
        "echo_arrow": ("bow", "survey", "skyline"),
    }
    finishes = set()
    effects = set()
    rooms = data["rooms"]["rooms"]
    for key, item in data["items"]["items"].items():
        passive = item.get("passive")
        if not isinstance(passive, dict) or passive.get("slot") != "weapon":
            if "awakening" in item:
                errors.append(f"[Growth] {key} awakening needs a weapon")
            continue
        if "native" in item:
            if "awakening" in item:
                errors.append(f"[Growth] {key} workshop weapon cannot inherit awakening")
            continue
        trial = item.get("awakening")
        fields = {"title", "name", "effect", "description", "note"}
        if (not isinstance(trial, dict) or set(trial) != fields | {"steps"}
                or not all(isinstance(trial[k], str) and trial[k].strip() for k in fields)
                or trial["effect"] not in routes or trial["effect"] in effects
                or not isinstance(trial["steps"], list) or len(trial["steps"]) != 2):
            errors.append(f"[Growth] {key} invalid awakening")
            continue
        effect = trial["effect"]
        effects.add(effect)
        weapon_type, *feats = routes[effect]
        if passive.get("weapon_type") != weapon_type:
            errors.append(f"[Growth] {key} incompatible awakening")
        for index, step in enumerate(trial["steps"]):
            feat = feats[index]
            required = {"region", "feat", "goal"}
            if feat == "inspect":
                required.add("object")
            elif feat == "cover":
                required.add("encounter")
            if (not isinstance(step, dict) or set(step) != required
                    or not all(isinstance(step[k], str) and step[k].strip() for k in required)
                    or step["region"] not in regions or step["feat"] != feat):
                errors.append(f"[Growth] {key} invalid awakening step {index}")
                continue
            region = step["region"]
            if index == 1:
                if region in finishes:
                    errors.append(f"[Growth] duplicate awakening ending in {region}")
                finishes.add(region)
            if feat == "inspect":
                obj = data["interactables"]["interactables"].get(step["object"], {})
                if rooms.get(obj.get("room"), {}).get("region") != region or "quest" in obj:
                    errors.append(f"[Growth] {key} invalid awakening object")
            if feat == "cover":
                encounter = data["encounters"]["encounters"].get(step["encounter"], {})
                if "respawn_minutes" not in encounter or not any(
                        spawn["id"] == step["encounter"] for room in rooms.values()
                        if room.get("region") == region for spawn in room.get("encounters", [])):
                    errors.append(f"[Growth] {key} invalid awakening encounter")
    return errors


def _reforge(data: dict) -> list[str]:
    stages = data["battle_rules"]["battle_rules"].get("reforge")
    order = ["red_canyon", "frost_mirror", "coral_port", "emerald_forest", "white_sand"]
    weapon_types = ("bow", "shield", "staff", "dagger", "sword", "axe")
    if not isinstance(stages, list) or len(stages) != len(order):
        return ["[Growth] Invalid reforge stages"]
    errors = []
    items = data["items"]["items"]
    rooms = data["rooms"]["rooms"]
    props = data["interactables"]["interactables"]
    shops = data["shops"]["shops"]
    previous = {"bow": 4, "shield": 5, "staff": 4, "dagger": 4, "sword": 5, "axe": 5, "price": 0}
    for region, row in zip(order, stages):
        if (not isinstance(row, dict) or set(row) != {"region", "name", "price", "costs", *weapon_types}
                or row["region"] != region or not isinstance(row["name"], str) or not row["name"].strip()
                or any(type(row[k]) is not int or row[k] <= previous[k] for k in (*weapon_types, "price"))
                or row["shield"] != row["bow"] + 1
                or not isinstance(row["costs"], dict) or not 1 <= len(row["costs"]) <= 2
                or any(not items.get(k, {}).get("material") or type(qty) is not int or qty <= 0
                       for k, qty in row["costs"].items())):
            errors.append(f"[Growth] Invalid reforge stage {region}")
            continue
        previous = row
    if errors:
        return errors
    expected_affix = {
        "bow": ("opening",),
        "shield": ("vent",),
        "staff": ("opening", "pierce"),
        "dagger": ("volley",),
        "sword": ("opening",),
        "axe": ("pierce",),
    }
    for key, item in items.items():
        if "native" not in item:
            continue
        region = item["native"]
        passive = item.get("passive", {})
        kind = passive.get("weapon_type") if isinstance(passive, dict) else None
        if (region not in order or kind not in weapon_types or passive.get("slot") != "weapon"
                or passive.get("value") != stages[order.index(region)][kind] + 1
                or not isinstance(item.get("affix"), dict)
                or item["affix"].get("type") not in expected_affix[kind]
                or not any((key in shop.get("goods", []) or any(key in shelf for shelf in shop.get("shelves", [])))
                           and rooms.get(props.get(owner, {}).get("room"), {}).get("region") == region
                           for owner, shop in shops.items() if isinstance(shop, dict) and "lesson" in shop)):
            errors.append(f"[Growth] Invalid native reforge weapon {key}")
    for key, shop in shops.items():
        if not isinstance(shop, dict) or "lesson" not in shop:
            continue
        room = props.get(key, {}).get("room")
        region = rooms.get(room, {}).get("region")
        lesson = shop["lesson"]
        if (not shop.get("forge") or region not in order or not isinstance(lesson, str) or key == lesson
                or props.get(lesson, {}).get("room") != room
                or not any(obj.get("id") == lesson for obj in rooms[room]["interactables"])):
            errors.append(f"[Growth] Invalid reforge lesson {key}")
    return errors
