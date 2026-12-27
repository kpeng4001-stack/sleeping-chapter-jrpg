"""Reject unknown JSON fields before runtime defaults can hide a typo."""

from collections import Counter, defaultdict
from pathlib import Path
import re

# Each pair lists required and optional fields. Dynamic maps keep their own key space.
RECORDS = {
    "books": ("id title author publisher category pages", ""),
    "characters": ("id name english_name age title region region_name role weapon_type element path_action_id "
                   "sprite_frames portrait initial_in_party stats skills bio per_level",
                   "study_paths study_skill talents trait trait_text quest_title ex_quest advanced ex_skills"),
    "codex": ("id title category description roast_note subtitle", ""),
    "dialogues": ("id lines actions", "staging title"),
    "encounters": ("id can_escape enemies", "clear_flag story respawn_minutes gear_drop lure"),
    "enemies": ("id name level max_hp atk def spd max_shield weaknesses exp_reward gold_reward drops skills "
                "sprite_path family trail_name trace codex_note", "codex_id faces_left field_walk"),
    "interactables": ("id default display_name room path_actions", "sprite_path sprite_variant wind_dial quest"),
    "items": ("id name category description roast price initial_qty", "battle_effect passive material catalyst_rate source affix awakening native"),
    "npcs": ("id name title sprite_frames portrait default_facing interactable_id", ""),
    "path_actions": ("id name actor_id description fallback_lines", ""),
    "rooms": ("id name region subtitle tile_size width_tiles height_tiles origin player_spawn spawn_points "
              "interactables npcs portals ground_grid wall_grid overhead_grid",
              "tileset legend ambience ambient_color arrival cloud_shadows collision_rects decorations "
              "encounter_stage_offset encounters guide hints lights resume_encounters wind_puzzle "
              "backdrop_path backdrop_scale backdrop_offset"),
    "shops": ("name caption goods resale rest", "host forge lesson shelves service alchemy"),
    "skills": ("id name description element hits power sp_cost target weapon_type",
               "heal_hp learn_cost learn_level reveal_weakness self_heal technique unlock_flag line"),
    "skits": ("id title participants lines", "unlock"),
}
CONFIGS = {
    "journey": "prelude inscription address register route milestones quests commissions",
    "audio": "levels fade_seconds duck_db victory_duck_db typing_interval clause_pause target_delay bridge_delay "
             "step_distance tracks ambience sfx zones rooms battle_default encounters story weapons skills",
    "battle_rules": "attack_factor defense_factor weakness_multiplier break_multiplier defend_multiplier variance "
                    "critical_chance critical_multiplier tie_jitter bp_initial bp_cap bp_recovery damage_boost "
                    "heal_boost escape_base escape_speed_factor escape_min escape_max forge reforge field_loot gear_pairs growth defeat",
    "town_life": "start_minute minutes_per_second wake_times sky indoors residents indoor_tint night_light_gain households",
}
PLACEMENTS = {
    "decorations": ("sprite_path pos layer", "anchor_bottom anchor_pad flip_h keeper rotate_speed solid_rect "
                    "sway sway_speed sway_strength window_view z_index"),
    "lights": ("pos color energy scale", "keeper pulse"),
    "interactables": ("id pos", "anchor_bottom collider_offset collider_size gentle_breathe hotspot_only "
                       "indicator_offset solid sprite_path trigger_offset trigger_size z_index"),
    "npcs": ("npc_id pos", "pace_x absent_after collider_offset collider_size indicator_offset return_after trigger_offset trigger_size"),
    "portals": ("id pos size target_room target_spawn", "blocked_dialogue label requires_flag show_label sprite_path"),
    "encounters": ("id pos size scale", "requires_flag patrol"),
}
PREFIX = {"books": "book_", "codex": "codex_", "dialogues": "dlg_", "rooms": "room_", "npcs": "npc_", "skits": "skit_"}


class Schema:
    def __init__(self, root: Path):
        self.root = root
        self.errors: list[str] = []

    def fail(self, path: str, reason: str) -> None:
        self.errors.append(f"[Schema] {path}: {reason}")

    def fields(self, obj: object, path: str, required: str, optional: str = "") -> bool:
        if not isinstance(obj, dict):
            self.fail(path, "expected object")
            return False
        missing = set(required.split()) - obj.keys()
        extra = obj.keys() - set(required.split()) - set(optional.split())
        if missing:
            self.fail(path, f"missing fields {sorted(missing)}")
        if extra:
            self.fail(path, f"unknown fields {sorted(extra)}")
        return not missing

    def children(self, obj, path, key, spec):
        array = obj.get(key, [])
        if not isinstance(array, list):
            self.fail(f"{path}.{key}", "expected array")
            return
        for i, child in enumerate(array):
            where = f"{path}.{key}[{i}]"
            if self.fields(child, where, *spec):
                yield child, where

    def asset(self, value, path, suffixes=(".png", ".svg")):
        if isinstance(value, str) and value.startswith("res://assets/"):
            target = self.root / value[6:]
            if (target.suffix in suffixes and target.is_file() and target.resolve().is_relative_to(self.root / "assets")
                    and target.relative_to(self.root).as_posix() == value[6:] and ".." not in target.parts):
                return
        self.fail(path, f"expected existing res://assets/ file {suffixes}, got {value!r}")

    def lines(self, obj, path, key="lines", choice=False):
        guaranteed = False
        alternatives = defaultdict(set)
        extra = " motion paper" if path.startswith("dialogues.") else ""
        if path.startswith("journey.quests.") and not choice:
            extra = " paper"
        spec = ("text", "speaker portrait mood sfx sfx_at sfx_db bridge_survey register" + extra + ("" if choice else " condition"))
        for line, where in self.children(obj, path, key, spec):
            for field in ("speaker", "mood", "text"):
                if field in line and not isinstance(line[field], str):
                    self.fail(where + "." + field, "expected string")
            if "register" in line:
                section = line["register"]
                if (section not in ("address", "sign", "title", "read") or "condition" in line
                        or "bridge_survey" in line or "paper" in line
                        or (section == "read" and not path.startswith("interactables.gate_milestone."))
                        or (section != "read" and path != "dialogues.dlg_west_farewell")):
                    self.fail(where + ".register", "invalid passbook section or location")
            if "paper" in line:
                paper = line["paper"]
                if (not isinstance(paper, list) or len(paper) != 3
                        or not all(isinstance(s, str) and s.strip() and len(s) <= 24 for s in paper)):
                    self.fail(where + ".paper", "expected three short lines")
            portrait = line.get("portrait", "")
            if portrait != "":
                if isinstance(portrait, str) and re.fullmatch(r"[a-z][a-z0-9_]*", portrait):
                    portrait = f"res://assets/sprites/portraits/{portrait}.png"
                self.asset(portrait, where + ".portrait")
            cond = line.get("condition", {})
            if cond == {}:
                guaranteed = True
            elif (isinstance(cond, dict) and isinstance(cond.get("flag"), str)
                  and cond.keys() <= {"flag", "equals"} and type(cond.get("equals", True)) is bool):
                alternatives[cond["flag"]].add(cond.get("equals", True))
        if not choice and not guaranteed and not any(len(values) == 2 for values in alternatives.values()):
            self.fail(f"{path}.{key}", "dialogue may have no visible lines")

    def tables(self, data: dict) -> dict:
        tables = {}
        for missing in sorted((RECORDS.keys() | CONFIGS.keys()) - data.keys()):
            self.fail(missing, "missing table")
        for name, document in data.items():
            section = "entries" if name == "codex" else name
            if not self.fields(document, name, section):
                continue
            table = document[section]
            if not isinstance(table, dict) or not table:
                self.fail(name, "expected nonempty object")
            elif name in CONFIGS:
                self.fields(table, name, CONFIGS[name])
            elif name in RECORDS:
                tables[name] = table
                for key, obj in table.items():
                    if not re.fullmatch(r"[a-z][a-z0-9]*(?:_[a-z0-9]+)*", key) or not key.startswith(PREFIX.get(name, "")):
                        self.fail(f"{name}.{key}", "invalid ID or prefix")
                    self.fields(obj, f"{name}.{key}", *RECORDS[name])
            else:
                self.fail(name, "missing schema")
        return tables

    def milestones(self, config: dict) -> None:
        marks, route = config["milestones"], config["route"]
        if (not isinstance(route, list) or len(route) != 8 or not all(isinstance(k, str)
                and re.fullmatch("[a-z][a-z0-9_]*", k) for k in route) or len(set(route)) != len(route)
                or not isinstance(marks, dict) or len(marks) < 2 or list(marks) != route[:len(marks)]):
            self.fail("journey.route", "expected eight distinct milestones and a contiguous playable prefix")
            return
        flags, ids = set(), set()
        for key, mark in marks.items():
            path = "journey.milestones." + key
            if not self.fields(mark, path, "title start steps", "on_arrival"):
                continue
            if type(mark.get("on_arrival", False)) is not bool:
                self.fail(path, "on_arrival must be boolean")
            if not all(isinstance(mark[k], str) and mark[k].strip() for k in ("title", "start")) or not mark["steps"]:
                self.fail(path, "empty title, objective or steps")
            for step, where in self.children(mark, path, "steps", ("flag goal papers", "")):
                if (not isinstance(step["flag"], str) or step["flag"] in flags or not isinstance(step["goal"], str)
                        or not 1 <= len(step["goal"].strip()) <= 31):
                    self.fail(where, "invalid goal or repeated flag")
                else:
                    flags.add(step["flag"])
                for paper, loc in self.children(step, where, "papers", ("id title note waiting", "")):
                    if (not all(isinstance(v, str) and v.strip() for v in paper.values())
                            or not re.fullmatch("[a-z][a-z0-9_]*", paper["id"]) or paper["id"] in ids | {"goal"}):
                        self.fail(loc, "invalid or duplicate story object")
                    else:
                        ids.add(paper["id"])
            if isinstance(mark["steps"], list) and mark["steps"] and not self.errors and not mark["steps"][-1]["papers"]:
                self.fail(path, "final step needs a keepsake")

    def tale(self, quest, path, tables, used, history):
        actor = quest["companion"]
        if not isinstance(actor, str) or actor not in tables["characters"]:
            self.fail(path + ".companion", "unknown companion")
            return
        prior = history.setdefault(actor, set())

        def scene(record, where, choice):
            flag = record["flag"]
            if not isinstance(flag, str) or not flag.startswith(f"flag_tale_{actor}_") or flag in used:
                self.fail(where + ".flag", "expected a unique companion flag")
            else:
                used.add(flag)
            label = record["label" if choice else "goal"]
            if not isinstance(label, str) or not 0 < len(label.strip()) <= 24:
                self.fail(where, "invalid objective or choice")
            if not isinstance(record["journal"], str) or not 0 < len(record["journal"].strip()) <= 64:
                self.fail(where + ".journal", "expected short journal entry")
            self.lines(record, where, choice=choice)
            if not isinstance(record["lines"], list) or not record["lines"]:
                self.fail(where, "empty scene")
                return
            for line in record["lines"]:
                if not isinstance(line, dict):
                    continue
                cond = line.get("condition", {})
                if cond and (not isinstance(cond, dict) or set(cond) != {"flag"}
                             or not isinstance(cond["flag"], str) or cond["flag"] not in prior):
                    self.fail(where, "callback must refer to an earlier choice")
                if "bridge_survey" in line:
                    self.fail(where, "bridge survey is not a companion scene")

        for step, where in self.children(quest, path, "steps", ("flag goal object journal lines", "choices")):
            target = step["object"]
            if (not isinstance(target, str) or target not in tables["interactables"]
                    or target in tables["npcs"] or "wind_dial" in tables["interactables"][target]):
                self.fail(where + ".object", "expected an inspectable prop")
            scene(step, where, False)
            if "choices" not in step:
                continue
            if not isinstance(step["choices"], list) or len(step["choices"]) != 2:
                self.fail(where, "expected two choices")
                continue
            for choice, branch in self.children(step, where, "choices", ("flag label journal lines", "")):
                scene(choice, branch, True)
                if isinstance(choice["flag"], str):
                    prior.add(choice["flag"])

    def quests(self, quests, tables):
        items = tables["items"]
        tale_flags = set()
        history = {}
        if not isinstance(quests, dict) or not quests:
            self.fail("journey.quests", "expected side quests")
            return
        for key, quest in quests.items():
            path = "journey.quests." + key
            if not re.fullmatch("[a-z][a-z0-9_]*", key) or key == "main":
                self.fail(path, "invalid quest ID")
            if not self.fields(quest, path, "title note reward reward_icons unlock_flag steps", "companion"):
                continue
            for name, limit in (("title", 12), ("note", 120), ("reward", 46), ("unlock_flag", 80)):
                value = quest[name]
                if not isinstance(value, str) or not 0 < len(value.strip()) <= limit:
                    self.fail(path + "." + name, "invalid quest field")
            icons = quest["reward_icons"]
            labels = quest["reward"].split("、") if isinstance(quest["reward"], str) else []
            if (not isinstance(icons, list) or not 1 <= len(icons) <= 4 or len(icons) != len(labels)
                    or any(not label.strip() for label in labels)
                    or any(not isinstance(icon, str) or icon not in items and icon not in
                           {"gold", "exp", "point", "book", "codex", "skit"} for icon in icons)):
                self.fail(path + ".reward_icons", "expected one known reward icon per displayed entry")
            steps = quest["steps"]
            if not isinstance(steps, list) or not steps or not isinstance(steps[-1], dict) or "flag" not in steps[-1]:
                self.fail(path, "last step needs a completion flag")
                continue
            if "companion" in quest:
                self.tale(quest, path, tables, tale_flags, history)
                continue
            seen = set()
            for step, where in self.children(quest, path, "steps", ("goal", "flag has_item")):
                goal = step["goal"]
                test = step.get("flag", step.get("has_item"))
                if (len(step) != 2 or not isinstance(test, str) or test in seen
                        or "has_item" in step and test not in items
                        or not isinstance(goal, str) or not 0 < len(goal.strip()) <= 24):
                    self.fail(where, "invalid quest step")
                else:
                    seen.add(test)

    def commissions(self, journey, tables):
        path = "journey.commissions"
        board = journey["commissions"]
        if not self.fields(board, path, "board contacts rotations chain jobs"):
            return
        contacts = board["contacts"]
        if (not isinstance(contacts, list) or not contacts
                or not all(isinstance(i, str) and i in tables["interactables"] for i in [board["board"], *contacts])
                or len(set(contacts + [board["board"]])) != len(contacts) + 1):
            self.fail(path, "invalid commission contacts")
        pools, jobs = board["rotations"], board["jobs"]
        if (not isinstance(jobs, dict) or not isinstance(pools, list) or not 3 <= len(pools) <= 5
                or not all(isinstance(g, list) and g and all(isinstance(i, str) for i in g)
                           for g in [*pools, board["chain"]])):
            self.fail(path, "invalid commission groups")
            return
        if Counter(i for g in [*pools, board["chain"]] for i in g) != Counter(jobs.keys()):
            self.fail(path, "each job must appear exactly once")
        products = {r["product"] for shop in tables["shops"].values() if isinstance(shop.get("alchemy"), dict)
                    for r in shop["alchemy"].values() if isinstance(r, dict) and isinstance(r.get("product"), str)}
        goods = {i for i, item in tables["items"].items()
                 if (item.get("material") or item["category"] == "料理") and not {"catalyst_rate", "passive"} & item.keys()}
        targets = {"inspect": tables["interactables"], "delivery": goods, "craft": products,
                   "hunt": {i for i, e in tables["encounters"].items() if "respawn_minutes" in e}}
        for key, job in jobs.items():
            where = path + ".jobs." + key
            if key == "main" or key in (journey["quests"] or {}) or not re.fullmatch("[a-z][a-z0-9_]*", key):
                self.fail(where, "invalid or duplicate quest ID")
            if not self.fields(job, where, "title note goal kind target qty gold issuer reply after", "scene replace_flavor"):
                continue
            if (not isinstance(job["kind"], str) or not isinstance(job["target"], str)
                    or job["target"] not in targets.get(job["kind"], ())):
                self.fail(where, "invalid commission target")
            issuer = job["issuer"]
            if (not isinstance(issuer, str) or issuer not in tables["npcs"] or issuer not in tables["interactables"]
                    or tables["npcs"][issuer]["interactable_id"] != issuer):
                self.fail(where, "invalid commission issuer")
            if job["kind"] == "inspect":
                scene = job.get("scene")
                if not isinstance(scene, list) or not 1 <= len(scene) <= 5:
                    self.fail(where, "expected inspection scene")
                else:
                    self.lines(job, where, "scene")
                    for line, loc in self.children(job, where, "scene", ("speaker portrait mood text",)):
                        if not isinstance(line["text"], str) or not 18 <= len(line["text"].strip()) <= 55:
                            self.fail(loc, "invalid investigation text")
                if type(job.get("replace_flavor", False)) is not bool:
                    self.fail(where, "invalid replace_flavor")
            elif "scene" in job or "replace_flavor" in job:
                self.fail(where, "only inspection jobs can have a scene")
            for field, limit in (("title", 12), ("note", 120), ("goal", 26), ("reply", 80), ("after", 55)):
                if not isinstance(job[field], str) or not 0 < len(job[field].strip()) <= limit:
                    self.fail(where, "invalid " + field)
            for field in ("qty", "gold"):
                if type(job[field]) is not int or job[field] < 1:
                    self.fail(where, "invalid " + field)

    def journey(self, config: dict) -> None:
        self.milestones(config)
        book = config["register"]
        if self.fields(book, "journey.register", "home inn town place band year report names columns retry prompts"):
            for name, value in book.items():
                count = {"names": 2, "columns": 2, "prompts": 10}.get(name)
                parts = value if count else [value]
                if (not isinstance(parts, list) or len(parts) != (count or 1)
                        or not all(isinstance(s, str) and s.strip() and len(s) <= 32 for s in parts)):
                    self.fail("journey.register." + name, "invalid register text")
            if [book[k] for k in ("band", "town", "place", "names")] != ["风信旅团", "红烟堡", "井口食堂", ["莱恩", "希尔达"]]:
                self.fail("journey.register", "unexpected signature or destination")
        beats = "boots back pencil lead wait boot sock paper place wrong look trace turn chase lamp late away promise crease post stove stars copy buns tear"
        if self.fields(config["prelude"], "journey.prelude", beats):
            for name, lines in config["prelude"].items():
                if (not isinstance(lines, list) or not 2 <= len(lines) <= 3
                        or not all(isinstance(s, str) and s.strip() and len(s) <= 34 for s in lines)):
                    self.fail(f"journey.prelude.{name}", "expected speaker and one or two short lines")
        for key in ("inscription", "address"):
            if not isinstance(config[key], str) or not config[key].strip():
                self.fail(f"journey.{key}", "empty text")
        if config["inscription"] != "重登星岛，改写风向":
            self.fail("journey.inscription", "missing decree")

    def skits(self, tables):
        for key, skit in tables["skits"].items():
            path = "skits." + key
            if not isinstance(skit["lines"], list) or not 4 <= len(skit["lines"]) <= 7:
                self.fail(path, "expected 4 to 7 lines")
            if "unlock" not in skit:
                continue
            gate = skit["unlock"]
            if not isinstance(gate, dict) or set(gate) not in ({"flag"}, {"inspect"}, {"inspect", "requires_flag"}, {"trade"}):
                self.fail(path, "expected one camp story trigger")
                continue
            if ("trade" in gate and gate["trade"] not in ("rest", "food_pair")
                    or "inspect" in gate and (not isinstance(gate["inspect"], str) or gate["inspect"] not in tables["interactables"])
                    or any(not isinstance(gate[f], str) or not gate[f].startswith("flag_") for f in ("flag", "requires_flag") if f in gate)):
                self.fail(path, "invalid camp story trigger")

    def records(self, tables: dict) -> None:
        for name in ("characters", "npcs"):
            for key, obj in tables[name].items():
                self.asset(obj["portrait"], f"{name}.{key}.portrait")
                path = f"{name}.{key}.sprite_frames"
                before = len(self.errors)
                self.asset(obj["sprite_frames"], path, (".tres",))
                if name == "npcs" and len(self.errors) == before:
                    source = (self.root / obj["sprite_frames"][6:]).read_text(encoding="utf8")
                    tracks = set(re.findall(r'"name"\s*:\s*&?"(\w+)"', source))
                    expected = {f"{gait}_{d}" for gait in ("idle", "walk") for d in ("up", "down", "left", "right")}
                    if expected - tracks:
                        self.fail(path, f"missing NPC animations {sorted(expected - tracks)}")
        for key, obj in tables["path_actions"].items():
            actor = obj["actor_id"]
            if not isinstance(actor, str) or tables["characters"].get(actor, {}).get("path_action_id") != key:
                self.fail(f"path_actions.{key}.actor_id", "actor must point back to this action")
            self.lines(obj, f"path_actions.{key}", "fallback_lines")
        farewell = tables["dialogues"].get("dlg_west_farewell", {}).get("lines", [])
        if (not farewell or [l["register"] for l in farewell if "register" in l] != ["address", "sign", "title"]
                or farewell[-1].get("register") != "title"):
            self.fail("dlg_west_farewell.register", "expected address, signatures and final title")
        for name in ("dialogues", "skits"):
            for key, obj in tables[name].items():
                self.lines(obj, f"{name}.{key}")
        for key, obj in tables["characters"].items():
            action = obj["path_action_id"]
            if not isinstance(action, str) or tables["path_actions"].get(action, {}).get("actor_id") != key:
                self.fail(f"characters.{key}.path_action_id", "action must point back to this actor")
        for key, obj in tables["enemies"].items():
            self.asset(obj["sprite_path"], f"enemies.{key}.sprite_path")
            if type(obj.get("faces_left", False)) is not bool:
                self.fail(f"enemies.{key}.faces_left", "expected a boolean")
            for field in ("name", "family", "trail_name", "trace", "codex_note"):
                value = obj[field]
                if not isinstance(value, str) or not value.strip():
                    self.fail(f"enemies.{key}.{field}", "expected nonempty bestiary text")
            if "field_walk" in obj:
                motion = obj["field_walk"]
                path = f"enemies.{key}.field_walk"
                if self.fields(motion, path, "sheet gait period_ms stride"):
                    self.asset(motion["sheet"], path + ".sheet", (".png",))
                    if motion["sheet"] != f"res://assets/sprites/gaits/{key}.png":
                        self.fail(path + ".sheet", "expected the matching enemy sheet")
                    if motion["gait"] not in ("step", "hop", "fly"):
                        self.fail(path + ".gait", "expected step, hop or fly")
                    if type(motion["period_ms"]) is not int or motion["period_ms"] <= 0:
                        self.fail(path + ".period_ms", "expected a positive duration")
                    stride = motion["stride"]
                    if type(stride) is not int or stride < 0 or (stride == 0) != (motion["gait"] == "fly"):
                        self.fail(path + ".stride", "use zero only for flight and a positive distance otherwise")
            for drop, where in self.children(obj, f"enemies.{key}", "drops", ("id chance", "")):
                if not isinstance(drop["id"], str):
                    self.fail(where + ".id", "expected item ID")
        for key, obj in tables["books"].items():
            for page, where in self.children(obj, f"books.{key}", "pages", ("body", "footnotes")):
                notes = page.get("footnotes", [])
                if not isinstance(notes, list) or not all(isinstance(note, str) for note in notes):
                    self.fail(where + ".footnotes", "expected array of strings")

    def interactions(self, tables: dict) -> None:
        for key, obj in tables["interactables"].items():
            path = f"interactables.{key}"
            if obj.get("sprite_path", "") != "":
                self.asset(obj["sprite_path"], path + ".sprite_path")
            if not obj["default"] and "wind_dial" not in obj:
                self.fail(path + ".default", "expected a default interaction")
            entries = list(self.children(obj, path, "default", ("lines", "actions choices choice_detail condition")))
            if "quest" in obj and self.fields(obj["quest"], path + ".quest", "lines choices"):
                entries.append((obj["quest"], path + ".quest"))
            for entry, where in entries:
                self.lines(entry, where)
                for choice, branch in self.children(entry, where, "choices", ("label lines", "actions")):
                    if not isinstance(choice["label"], str) or not choice["label"].strip():
                        self.fail(branch + ".label", "empty choice")
                    self.lines(choice, branch, choice=True)
            if not isinstance(obj["path_actions"], dict):
                self.fail(path + ".path_actions", "expected object")
                continue
            for action, spec in obj["path_actions"].items():
                where = f"{path}.path_actions.{action}"
                if self.fields(spec, where, "actor lines", "actions cost_item"):
                    if spec["actor"] != tables["path_actions"].get(action, {}).get("actor_id"):
                        self.fail(where + ".actor", "does not match registered actor")
                    self.lines(spec, where)

    def rooms(self, tables: dict) -> None:
        placed = Counter()
        for key, room in tables["rooms"].items():
            path = f"rooms.{key}"
            if room["tile_size"] != 32:
                self.fail(path + ".tile_size", "expected 32")
            if room.get("backdrop_path"):
                self.asset(room["backdrop_path"], path + ".backdrop_path")
            else:
                self.asset(room.get("tileset"), path + ".tileset", (".tres",))
                legend = room.get("legend")
                if not isinstance(legend, dict) or not legend or not room["ground_grid"]:
                    self.fail(path, "expected legend and ground grid")
                    continue
                for symbol, tile in legend.items():
                    if len(symbol) != 1 or (tile is not None and not (
                            isinstance(tile, list) and len(tile) == 2 and all(type(n) is int and n >= 0 for n in tile))):
                        self.fail(path + ".legend", f"invalid symbol or atlas coordinates for {symbol!r}")
                for grid in ("ground_grid", "wall_grid", "overhead_grid"):
                    rows = room[grid]
                    if not isinstance(rows, list) or not all(isinstance(row, str) for row in rows):
                        self.fail(path + "." + grid, "expected array of strings")
                    else:
                        for i, row in enumerate(rows):
                            unknown = set(row) - legend.keys()
                            if unknown:
                                self.fail(f"{path}.{grid}[{i}]", f"unknown symbols {sorted(unknown)}")
            for name, spec in PLACEMENTS.items():
                for obj, where in self.children(room, path, name, spec):
                    if obj.get("sprite_path", "") != "" or name == "decorations":
                        self.asset(obj["sprite_path"], where + ".sprite_path")
                    if name == "encounters" and room["region"] == "greenfield":
                        foes = tables["encounters"].get(str(obj["id"]), {}).get("enemies", [])
                        if isinstance(foes, list):
                            for foe in foes:
                                record = tables["enemies"].get(str(foe), {})
                                if record and "field_walk" not in record:
                                    self.fail(f"enemies.{foe}.field_walk", f"missing field animation for {where}")
                    if name not in ("npcs", "interactables"):
                        continue
                    item = obj.get("id")
                    if name == "npcs":
                        if "pace_x" in obj and (type(obj["pace_x"]) is not int or not 1 <= abs(obj["pace_x"]) <= 18):
                            self.fail(where + ".pace_x", "expected a signed walking distance of 1 to 18 pixels")
                        item = tables["npcs"].get(str(obj["npc_id"]), {}).get("interactable_id")
                    if not isinstance(item, str) or tables["interactables"].get(item, {}).get("room") != key:
                        self.fail(where, f"unknown or misplaced interactable {item!r}")
                        continue
                    placed[item] += 1
                    if placed[item] > 1:
                        self.fail(where, f"duplicate placement of {item}")


def check(data: dict, root: Path) -> list[str]:
    schema = Schema(root)
    tables = schema.tables(data)
    if not schema.errors:
        schema.journey(data["journey"]["journey"])
        schema.quests(data["journey"]["journey"]["quests"], tables)
        if not schema.errors:
            schema.commissions(data["journey"]["journey"], tables)
        schema.skits(tables)
        schema.records(tables)
        schema.interactions(tables)
        schema.rooms(tables)
    return schema.errors
