"""Reject unknown JSON fields before runtime defaults can hide a typo."""

from collections import Counter, defaultdict
import math
from pathlib import Path
import re
import struct

# Each pair lists required and optional fields. Dynamic maps keep their own key space.
RECORDS = {
    "tutorials": ("id title chapter event pages", "trail cue"),
    "books": ("id title author publisher category pages", ""),
    "characters": ("id name english_name age title region region_name role weapon_type element path_action_id "
                   "sprite_frames portrait initial_in_party stats skills bio keepsakes attack_attribute per_level",
                   "study_paths study_skill talents trait trait_text quest_title ex_quest advanced ex_skills bio_updates"),
    "codex": ("id title category description roast_note subtitle", "portrait"),
    "dialogues": ("id lines actions", "staging title"),
    "encounters": ("id can_escape enemies", "clear_flag story respawn_minutes gear_drop lure rotation"),
    "enemies": ("id name level max_hp atk def spd max_shield weaknesses exp_reward gold_reward drops skills "
                "sprite_path family trail_name trace codex_note field_walk", "codex_id faces_left assist boss_mechanics"),
    "interactables": ("id default display_name room path_actions", "sprite_path sprite_variant wind_dial quest"),
    "items": ("id name category description roast price initial_qty", "battle_effect meal_effect passive material catalyst_rate source affix awakening native"),
    "npcs": ("id name title sprite_frames portrait default_facing interactable_id", ""),
    "path_actions": ("id name actor_id description fallback_lines", ""),
    "rooms": ("id name region subtitle tile_size width_tiles height_tiles origin player_spawn spawn_points "
              "interactables npcs portals ground_grid wall_grid overhead_grid",
              "tileset legend ambience ambient_color arrival cloud_shadows collision_rects decorations "
              "encounter_stage_offset encounters guide hints lights resume_encounters wind_puzzle "
              "backdrop_path backdrop_scale backdrop_offset"),
    "shops": ("name caption goods resale rest", "host forge lesson shelves service alchemy wait_only"),
    "skills": ("id name description element hits power sp_cost target weapon_type",
               "heal_hp learn_cost learn_level reveal_weakness self_heal technique unlock_flag line"),
    "skits": ("id title participants lines", "unlock"),
}
CONFIGS = {
    "journey": "exhibits prelude morning inscription address register route milestones quests commissions",
    "audio": "levels fade_seconds duck_db victory_duck_db typing_interval clause_pause target_delay bridge_delay "
             "tracks score ambience sfx zones rooms night prelude_zone opening_track battle_default battle_rooms encounters story weapons skills",
    "battle_rules": "roaming attack_factor defense_factor keepsake_resistance keepsake_traits weakness_multiplier break_multiplier defend_multiplier variance "
                    "critical_chance critical_multiplier tie_jitter bp_initial bp_cap bp_recovery damage_boost "
                    "heal_boost escape_base escape_speed_factor escape_min escape_max forge reforge field_loot gear_pairs gear_specialties growth defeat",
    "town_life": "start_minute minutes_per_second day_start night_start outdoors wake_times sky indoors residents indoor_tint night_light_gain households",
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
VALID_MOODS = {"neutral", "happy", "sweat", "surprise", "angry", "embarrassed", "sad", "serious"}
VALID_EMOTES = {"!", "?", "...", "sweat", "angry"}
VALID_DIRECTIONS = {"up", "down", "left", "right"}


def vector(value: object, size: int = 2) -> bool:
    return (isinstance(value, list) and len(value) == size
            and all(type(n) in (int, float) and math.isfinite(n) for n in value))


def positive_size(value: object) -> bool:
    return vector(value) and min(value) > 0


class Schema:
    def __init__(self, root: Path):
        self.root = root
        self.errors: list[str] = []
        self.actors = {"player", "follower"}
        self.props: dict = {}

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

    def lines(self, obj, path, key="lines", choice=False, collections=None):
        guaranteed = False
        alternatives = defaultdict(set)
        scene = path.startswith("dialogues.")
        keepsake = scene or (path.startswith("interactables.") and ".default[" in path and not choice)
        extra = " motion alias requires_book requires_skit show_variant" if scene else ""
        if not scene and keepsake and "staging" in obj:
            extra += " motion"
        if keepsake:
            extra += " paper sketch exhibit"
        if path.startswith(("journey.quests.", "journey.morning.")) and not choice:
            extra = " paper"
        if path.startswith("journey.morning.steps.") and not choice:
            extra += " sketch"
        spec = ("text", "speaker portrait mood emphasis sfx sfx_at sfx_db emote face shake pause bridge_survey register" + extra + ("" if choice else " condition"))
        for line, where in self.children(obj, path, key, spec):
            for field in ("speaker", "mood", "text"):
                if field in line and not isinstance(line[field], str):
                    self.fail(where + "." + field, "expected string")
            if "show_variant" in line:
                target = line["show_variant"]
                prop = self.props.get(target) if isinstance(target, str) else None
                variant = prop.get("sprite_variant") if isinstance(prop, dict) else None
                actions = obj.get("actions")
                if (not obj.get("staging") or not isinstance(variant, dict) or not variant.get("flag")
                        or not isinstance(actions, list) or not any(
                            isinstance(action, dict) and action.get("type") == "set_flag"
                            and action.get("key") == variant["flag"] and action.get("value") is True
                            for action in actions)):
                    self.fail(where + ".show_variant", "expected a staged prop whose variant flag is set by this scene")
            if "emote" in line:
                emote = line["emote"]
                if (not isinstance(emote, dict) or not emote
                        or any((k not in self.actors and k not in self.props) or not isinstance(v, str)
                               or v not in VALID_EMOTES for k, v in emote.items())):
                    self.fail(where + ".emote", "expected actor-to-emote map (!, ?, ..., sweat, angry)")
            if "face" in line:
                face = line["face"]
                if (not isinstance(face, dict) or not face
                        or any(k not in self.actors or not isinstance(v, str) or v not in VALID_DIRECTIONS
                               for k, v in face.items())):
                    self.fail(where + ".face", "expected actor-to-direction map (up, down, left, right)")
            if "shake" in line:
                shake = line["shake"]
                if type(shake) not in (int, float) or not math.isfinite(shake) or not 0.5 <= shake <= 6.0:
                    self.fail(where + ".shake", "expected shake intensity in 0.5..6.0")
            if "pause" in line:
                pause = line["pause"]
                if type(pause) not in (int, float) or not math.isfinite(pause) or not 0.05 <= pause <= 1.5:
                    self.fail(where + ".pause", "expected pause seconds in 0.05..1.5")
            text = line["text"]
            if "alias" in line:
                alias = line["alias"]
                if (not isinstance(alias, str) or not 1 <= len(alias.strip()) <= 6 or "\n" in alias
                        or not line.get("speaker") or line.get("portrait") in (None, "", "narrator")):
                    self.fail(where + ".alias", "expected a short name for a speaking character")
            if isinstance(text, str):
                if "emphasis" in line:
                    term = line["emphasis"]
                    if (not isinstance(term, str) or not 1 <= len(term.strip()) <= 14
                            or term != term.strip() or "\n" in term or text.count(term) != 1):
                        self.fail(where + ".emphasis", "expected one short phrase that appears exactly once")
                if len(text) > 55:
                    self.fail(where + ".text", "dialogue exceeds 55 characters")
                if text.count("\n") > 2 or any(not row.strip() for row in text.split("\n")):
                    self.fail(where + ".text", "expected up to three non-empty lines")
                if line.get("speaker", "旁白") != "旁白" and re.search(
                        r"按[住下]?\s*(?:Tab|Shift|Esc|F[0-9]{1,2}|[A-Z])(?![A-Za-z0-9])", text):
                    self.fail(where + ".text", "put key prompts in narration or UI")
            if "register" in line:
                section = line["register"]
                if (section not in ("address", "sign", "title", "read") or "condition" in line
                        or "bridge_survey" in line or "paper" in line
                        or (section == "read" and not path.startswith("interactables.gate_milestone."))
                        or (section != "read" and path != "dialogues.dlg_west_farewell")):
                    self.fail(where + ".register", "invalid passbook section or location")
            if "exhibit" in line:
                kind = line["exhibit"]
                if (kind not in ("window", "world_map", "compass", "chronicle") or "condition" in line
                        or "bridge_survey" in line or "register" in line or "paper" in line or "sketch" in line):
                    self.fail(where + ".exhibit", "invalid attic exhibit or conflicting overlay")
            if "sketch" in line:
                motif = line["sketch"]
                paper = line.get("paper")
                motifs = ("seven", "lunchbox", "prints", "tickets", "eggs", "grass", "harbor", "buns", "home") if keepsake else ("harbor", "ram", "buns", "home", "roll")
                if (motif not in motifs or (motif in ("home", "roll")) == ("paper" in line)
                        or (isinstance(paper, list) and any(isinstance(s, str) and len(s) > 16 for s in paper))):
                    self.fail(where + ".sketch", "expected a matching illustration with short paper lines or a standalone memory")
            if "paper" in line:
                paper = line["paper"]
                if "bridge_survey" in line or "register" in line:
                    self.fail(where + ".paper", "paper cannot cover an interactive map or passbook")
                if (not isinstance(paper, list) or len(paper) != 3
                        or not all(isinstance(s, str) and s.strip() and len(s) <= 24 for s in paper)):
                    self.fail(where + ".paper", "expected three short lines")
            portrait = line.get("portrait", "")
            if portrait != "":
                if isinstance(portrait, str) and re.fullmatch(r"[a-z][a-z0-9_]*", portrait):
                    portrait = f"res://assets/sprites/portraits/{portrait}.png"
                self.asset(portrait, where + ".portrait")
            if "requires_skit" in line or "requires_book" in line:
                for field, table in (("requires_skit", "skits"), ("requires_book", "books")):
                    if field in line and (not isinstance(line[field], str) or not collections or line[field] not in collections[table]):
                        self.fail(where + "." + field, "expected a known collection entry")
                continue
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
        self.actors.update(tables.get("characters", {}))
        self.actors.update(tables.get("npcs", {}))
        self.props = tables.get("interactables", {})
        return tables

    def milestones(self, config: dict, objects: dict) -> None:
        marks, route = config["milestones"], config["route"]
        if (not isinstance(route, list) or len(route) != 8 or not all(isinstance(k, str)
                and re.fullmatch("[a-z][a-z0-9_]*", k) for k in route) or len(set(route)) != len(route)
                or not isinstance(marks, dict) or len(marks) < 2 or list(marks) != route[:len(marks)]):
            self.fail("journey.route", "expected eight distinct milestones and a contiguous playable prefix")
            return
        flags, ids = set(), set()
        visits = {}
        for key, mark in marks.items():
            path = "journey.milestones." + key
            if not self.fields(mark, path, "title start steps", "on_arrival"):
                continue
            if type(mark.get("on_arrival", False)) is not bool:
                self.fail(path, "on_arrival must be boolean")
            if not all(isinstance(mark[k], str) and mark[k].strip() for k in ("title", "start")) or not mark["steps"]:
                self.fail(path, "empty title, objective or steps")
            for step, where in self.children(mark, path, "steps", ("flag goal papers", "first_inspection")):
                if (not isinstance(step["flag"], str) or step["flag"] in flags or not isinstance(step["goal"], str)
                        or not 1 <= len(step["goal"].strip()) <= 31):
                    self.fail(where, "invalid goal or repeated flag")
                else:
                    flags.add(step["flag"])
                    if "first_inspection" in step:
                        visits[step["flag"]] = (step["first_inspection"], where + ".first_inspection")
                for paper, loc in self.children(step, where, "papers", ("id title note waiting", "")):
                    if (not all(isinstance(v, str) and v.strip() for v in paper.values())
                            or not re.fullmatch("[a-z][a-z0-9_]*", paper["id"]) or paper["id"] in ids | {"goal"}):
                        self.fail(loc, "invalid or duplicate story object")
                    else:
                        ids.add(paper["id"])
            if isinstance(mark["steps"], list) and mark["steps"] and not self.errors and not mark["steps"][-1]["papers"]:
                self.fail(path, "final step needs a keepsake")
        for target, obj in objects.items():
            entries = obj.get("default")
            if not isinstance(entries, list):
                continue
            for index, entry in enumerate(entries):
                if not isinstance(entry, dict) or not isinstance(entry.get("actions"), list):
                    continue
                cond = entry.get("condition", {})
                if not isinstance(cond, dict) or not {"inspect_count_eq", "inspect_count_gte"} & cond.keys():
                    continue
                for action in entry["actions"]:
                    if not isinstance(action, dict) or action.get("type") != "set_flag" or action.get("value", True) is not True:
                        continue
                    flag = action.get("key")
                    if not isinstance(flag, str) or flag not in flags:
                        continue
                    if index == 0 and cond.get("inspect_count_eq") == 0 and visits.get(flag, (None,))[0] == target:
                        del visits[flag]
                    else:
                        self.fail(f"interactables.{target}.default[{index}]", "counted milestone needs matching first_inspection at visit zero")
        for _, where in visits.values():
            self.fail(where, "must refer to the first inspection that sets this flag")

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
            for step, where in self.children(quest, path, "steps", ("goal journal", "flag has_item")):
                goal = step["goal"]
                test = step.get("flag", step.get("has_item"))
                if not isinstance(step["journal"], str) or not 0 < len(step["journal"].strip()) <= 64:
                    self.fail(where + ".journal", "expected short journal entry")
                if (len(step) != 3 or not isinstance(test, str) or test in seen
                        or "has_item" in step and test not in items
                        or not isinstance(goal, str) or not 0 < len(goal.strip()) <= 24):
                    self.fail(where, "invalid quest step")
                else:
                    seen.add(test)

    @staticmethod
    def _solo_rooms(tables):
        return {key for key, room in tables["rooms"].items()
                if room["region"] == "greenfield" and not room.get("encounters")}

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
        solo_rooms = self._solo_rooms(tables)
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
            elif job["kind"] == "delivery" and job["goal"] != tables["items"][job["target"]]["name"]:
                self.fail(where + ".goal", "expected the delivery item name without a verb or quantity")
            elif job["kind"] == "hunt":
                encounter = tables["encounters"][job["target"]]
                base, pools = encounter.get("enemies"), encounter.get("rotation")
                if isinstance(base, list) and base and isinstance(pools, dict):
                    for groups in pools.values():
                        if isinstance(groups, list) and any(isinstance(g, list) and g.count(base[0]) < base.count(base[0]) for g in groups):
                            self.fail(where, "patrol must retain the hunt target and its quantity")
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
                    target = job["target"]
                    if isinstance(target, str) and tables["interactables"].get(target, {}).get("room") in solo_rooms:
                        self._companion_lines(scene, where + ".scene")
                    for line, loc in self.children(job, where, "scene", ("speaker portrait mood text", "emphasis")):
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

    def _companion_lines(self, lines, path, alone=True):
        if not isinstance(lines, list):
            return
        for i, line in enumerate(lines):
            if not isinstance(line, dict):
                continue
            if alone and (line.get("portrait") == "hilda" or line.get("speaker") == "希尔达"):
                self.fail(f"{path}[{i}]", "an absent companion cannot take part in this scene")
            if "condition" in line or "bridge_survey" in line:
                self.fail(f"{path}[{i}]", "morning scenes cannot skip or replace a required line")

    def _morning_cast(self, person, tables):
        path = "journey.morning.friend"
        if not self.fields(person, path, "id actor pos collider_size collider_offset trigger_size trigger_offset basket"):
            return
        if person["id"] != "morning_hilda" or person["id"] in tables["interactables"] or person["actor"] != "hilda":
            self.fail(path, "expected the temporary Hilda encounter only")
        town = tables["rooms"].get("room_wheat_town", {})
        for field in ("pos", "collider_size", "collider_offset", "trigger_size", "trigger_offset"):
            pair = person[field]
            if not vector(pair) or not all(type(n) is int for n in pair):
                self.fail(path + "." + field, "expected two pixel coordinates")
                continue
            if field == "pos":
                size = town.get("tile_size")
                dims = [town.get(k) for k in ("width_tiles", "height_tiles")]
                if not all(type(n) is int for n in [*dims, size]) or not all(0 <= n < d * size for n, d in zip(pair, dims)):
                    self.fail(path + ".pos", "expected a meeting point in the plaza")
            elif max(map(abs, pair)) > 96 or (field.endswith("size") and min(pair) <= 0):
                self.fail(path + "." + field, "invalid trigger or body")
        basket = person["basket"]
        if self.fields(basket, path + ".basket", "path offset scale"):
            self.asset(basket["path"], path + ".basket.path", (".png",))
            if not vector(basket["offset"]) or any(type(n) is not int or abs(n) > 96 for n in basket["offset"]):
                self.fail(path + ".basket.offset", "invalid prop offset")
            if type(basket["scale"]) not in (int, float) or not 0 < basket["scale"] <= 1:
                self.fail(path + ".basket.scale", "invalid prop scale")

    def _morning_step(self, name, step, target, tables):
        path = "journey.morning.steps." + name
        meeting = target == "morning_hilda"
        has_choices = target in ("town_mailbox", "morning_hilda")
        if not self.fields(step, path, "target lesson title goal hint heading text near lines" + (" choices" if has_choices else "")):
            return
        if step["target"] != target:
            self.fail(path + ".target", f"expected {target}")
        if not meeting:
            room = "room_raine_house" if name == "attic" else "room_wheat_town"
            obj = tables["interactables"].get(target, {})
            if obj.get("room") != room or not obj.get("default"):
                self.fail(path + ".target", "expected a local, inspectable object")
        events = ("start",) if name == "attic" else ("start", "town")
        if tables["tutorials"].get(str(step["lesson"]), {}).get("event") not in events:
            self.fail(path + ".lesson", "teach something available at this point")
        for field, limit in (("hint", 15), ("text", 28), ("near", 28), ("goal", 45), ("heading", 12), ("title", 20)):
            text = step[field]
            if (not isinstance(text, str) or not 0 < len(text) <= limit or text != text.strip()
                    or not text.replace("　", " ").isprintable()):
                self.fail(path + "." + field, "expected short, single-line guidance")
        self.lines(step, path)
        self._companion_lines(step["lines"], path + ".lines", not meeting)
        if has_choices:
            if not isinstance(step["choices"], list) or len(step["choices"]) != 2:
                self.fail(path + ".choices", "expected two replies")
            for branch, where in self.children(step, path, "choices", ("label lines", "")):
                label = branch["label"]
                if not isinstance(label, str) or not 0 < len(label.strip()) <= 19 or not label.isprintable():
                    self.fail(where + ".label", "expected a short reply")
                self.lines(branch, where, choice=True)
                self._companion_lines(branch["lines"], where + ".lines", not meeting)
                if not branch["lines"]:
                    self.fail(where + ".lines", "empty reply")

    def morning(self, route, tables):
        path = "journey.morning"
        if not self.fields(route, path, "friend steps early jar asides"):
            return
        self._morning_cast(route["friend"], tables)
        targets = {"attic": "raine_window", "letter": "town_mailbox", "breakfast": "morning_hilda"}
        if self.fields(route["steps"], path + ".steps", " ".join(targets)):
            for name, target in targets.items():
                self._morning_step(name, route["steps"][name], target, tables)
        for key in ("early", "jar"):
            self.lines(route, path, key)
            self._companion_lines(route[key], path + "." + key, key == "jar")
        for key in ("dlg_prologue_wakeup", "dlg_wheat_town_intro"):
            scene = tables["dialogues"].get(key, {})
            self._companion_lines(scene.get("lines"), "dialogues." + key + ".lines")
            stage = scene.get("staging")
            if isinstance(stage, dict) and isinstance(stage.get("actors"), list):
                if any(isinstance(a, dict) and a.get("id") == "hilda" for a in stage["actors"]):
                    self.fail("dialogues." + key + ".staging", "unexpected follower before meeting")
        if not isinstance(route["asides"], dict):
            self.fail(path + ".asides", "expected solo alternatives")
            return
        rooms = self._solo_rooms(tables)
        for key, obj in tables["interactables"].items():
            if key == "pickle_jar_01" or obj.get("room") not in rooms or not isinstance(obj.get("default"), list):
                continue
            for entry in obj["default"]:
                if not isinstance(entry, dict) or not isinstance(entry.get("lines"), list):
                    continue
                if any(isinstance(line, dict) and line.get("portrait") == "hilda" for line in entry["lines"]):
                    if key not in route["asides"]:
                        self.fail(path + ".asides." + key, "supply dialogue for a visit without the companion")
        for key, lines in route["asides"].items():
            if key not in tables["interactables"]:
                self.fail(path + ".asides." + key, "unknown interaction")
            self.lines(route["asides"], path + ".asides", key)
            self._companion_lines(lines, path + ".asides." + key)

    def exhibits(self, panel):
        sizes = {
            "spots": (3, 7), "sky": (3, 40), "traced": (0, 40), "places": (4, 11),
            "pins": (4, 40), "compass": (3, 48), "engraving": (0, 10),
            "contents": (0, 17), "plates": (4, 16),
        }
        path = "journey.exhibits"
        if not self.fields(panel, path, " ".join(sizes)):
            return
        for key, (count, limit) in sizes.items():
            lines = panel[key] if count else [panel[key]]
            if (not isinstance(lines, list) or len(lines) != (count or 1)
                    or any(not isinstance(s, str) or not s.strip() or len(s) > limit
                           or not s.replace("　", " ").isprintable() for s in lines)):
                self.fail(f"{path}.{key}", f"expected {count or 1} caption(s) of up to {limit} characters")

    def journey(self, config: dict, objects: dict) -> None:
        self.exhibits(config["exhibits"])
        self.milestones(config, objects)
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
        beats = "mist wind chart away promise window lit flash"
        if self.fields(config["prelude"], "journey.prelude", beats):
            single = {"mist", "wind", "window"}
            portraits = {"away", "promise", "lit"}
            for name, lines in config["prelude"].items():
                header = 10 if name in portraits else 24
                limit = 26 if name in portraits else 31
                if (not isinstance(lines, list) or not 2 <= len(lines) <= (2 if name in single else 3)
                        or any(not isinstance(s, str) or not s.strip() or not s.replace("　", " ").isprintable()
                               or len(s) > (header if i == 0 else limit)
                               for i, s in enumerate(lines))):
                    self.fail(f"journey.prelude.{name}", "expected one caption and text that fits the portrait or prompt")
        for key in ("inscription", "address"):
            if not isinstance(config[key], str) or not config[key].strip():
                self.fail(f"journey.{key}", "empty text")
        if config["inscription"] != "重登星岛，改写风向":
            self.fail("journey.inscription", "missing decree")

    def skits(self, tables):
        for key, skit in tables["skits"].items():
            path = "skits." + key
            if not isinstance(skit["lines"], list) or not 3 <= len(skit["lines"]) <= 10:
                self.fail(path, "expected 3 to 10 lines")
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

    def profiles(self, tables: dict) -> None:
        for key, hero in tables["characters"].items():
            path = f"characters.{key}"
            for note, where in self.children(hero, path, "bio_updates", ("flag label mood text", "")):
                if not isinstance(note["flag"], str) or not note["flag"].strip():
                    self.fail(where + ".flag", "expected a milestone flag")
                for field, limit in (("label", 6), ("text", 68)):
                    value = note[field]
                    if (not isinstance(value, str) or not 1 <= len(value) <= limit
                            or value.strip() != value or not value.isprintable()):
                        self.fail(where + "." + field, f"expected one line of 1..{limit} characters")
                mood = note["mood"]
                if not isinstance(mood, str) or mood not in VALID_MOODS:
                    self.fail(where + ".mood", "unknown portrait expression")
                elif mood != "neutral":
                    self.asset(f"res://assets/sprites/windbell/faces/{key}_{mood}.png", where + ".mood")
        for key, entry in tables["codex"].items():
            path = f"codex.{key}.portrait"
            face = entry.get("portrait")
            if entry["category"] != "人物":
                if "portrait" in entry:
                    self.fail(path, "portraits are only for people")
            elif not isinstance(face, str) or not re.fullmatch("[a-z][a-z0-9_]*", face):
                self.fail(path, "expected a portrait key")
            else:
                self.asset(f"res://assets/sprites/portraits/{face}.png", path)

    def records(self, tables: dict) -> None:
        self.profiles(tables)
        for key, item in tables["items"].items():
            for field in ("initial_qty", "price"):
                if type(item[field]) is not int or item[field] < 0:
                    self.fail(f"items.{key}.{field}", "expected a nonnegative integer")
            meal = item.get("meal_effect")
            battle = item.get("battle_effect")
            if "meal_effect" in item or item.get("category") == "料理":
                if (item.get("category") != "料理" or {"battle_effect", "material", "passive"} & item.keys()
                        or not isinstance(meal, dict) or set(meal) != {"type", "value", "duration_minutes", "bonuses"}
                        or meal.get("type") not in ("heal_hp", "heal_sp")
                        or type(meal.get("value")) is not int or meal["value"] <= 0
                        or type(meal["duration_minutes"]) is not int or meal["duration_minutes"] <= 0
                        or not isinstance(meal["bonuses"], dict) or not meal["bonuses"]
                        or any(stat not in {"atk", "def", "spd", "crit", "haste"}
                               or type(value) is not int or value <= 0
                               or (stat in {"crit", "haste"} and value > 100)
                               for stat, value in meal["bonuses"].items())):
                    self.fail(f"items.{key}.meal_effect", "invalid exploration meal")
            if (item.get("category") == "战斗补给") != isinstance(battle, dict):
                self.fail(f"items.{key}.battle_effect", "battle supplies must have a battle effect")
        for name in ("characters", "npcs"):
            for key, obj in tables[name].items():
                self.asset(obj["portrait"], f"{name}.{key}.portrait")
                path = f"{name}.{key}.sprite_frames"
                before = len(self.errors)
                self.asset(obj["sprite_frames"], path, (".tres",))
                if len(self.errors) == before:
                    source = (self.root / obj["sprite_frames"][6:]).read_text(encoding="utf8")
                    self.field_tracks(source, path, name == "characters")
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
                self.lines(obj, f"{name}.{key}", collections=tables)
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
                    else:
                        file = self.root / motion["sheet"][6:]
                        if file.is_file() and file.resolve().is_relative_to(self.root / "assets"):
                            with file.open("rb") as image:
                                header = image.read(24)
                            rows = 2 if motion["gait"] == "fly" else 4
                            if len(header) < 24 or struct.unpack(">II", header[16:]) not in ((2048, rows * 128), (3072, rows * 192)):
                                self.fail(path + ".sheet", "expected two strips per 32-frame cycle and a rest cycle on land")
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
            if "boss_mechanics" in obj:
                self._boss_mechanics(obj, f"enemies.{key}.boss_mechanics", tables)
        for key, obj in tables["books"].items():
            for page, where in self.children(obj, f"books.{key}", "pages", ("body", "footnotes image")):
                if "image" in page:
                    self.asset(page["image"], where + ".image")
                notes = page.get("footnotes", [])
                if not isinstance(notes, list) or not all(isinstance(note, str) for note in notes):
                    self.fail(where + ".footnotes", "expected array of strings")

    def _boss_mechanics(self, foe: dict, path: str, tables: dict) -> None:
        mech = foe["boss_mechanics"]
        optional = ("phase2_hp_ratio phase2_shield_bonus phase2_barrier phase2_regen phase2_line "
                    "charge_interval charge_skill charge_multiplier charge_line stances")
        if not self.fields(mech, path, "", optional) or not mech:
            if isinstance(mech, dict) and not mech:
                self.fail(path, "expected at least one boss mechanic")
            return
        if "phase2_hp_ratio" in mech:
            ratio = mech["phase2_hp_ratio"]
            if type(ratio) not in (int, float) or not math.isfinite(ratio) or not 0 < ratio < 1:
                self.fail(path + ".phase2_hp_ratio", "expected ratio in (0, 1)")
        for key in ("phase2_shield_bonus", "phase2_barrier", "phase2_regen"):
            if key in mech and (type(mech[key]) is not int or mech[key] < 0):
                self.fail(f"{path}.{key}", "expected nonnegative integer")
        for key in ("phase2_line", "charge_line"):
            if key in mech:
                line = mech[key]
                if not isinstance(line, str) or not 1 <= len(line.strip()) <= 36 or "——" in line:
                    self.fail(f"{path}.{key}", "expected concise callout line without em-dash")
        if "charge_interval" in mech or "charge_skill" in mech or "charge_multiplier" in mech:
            interval = mech.get("charge_interval")
            skill_id = mech.get("charge_skill")
            mult = mech.get("charge_multiplier", 1.3)
            if type(interval) is not int or not 2 <= interval <= 8:
                self.fail(path + ".charge_interval", "expected integer in 2..8")
            if not isinstance(skill_id, str) or skill_id not in foe.get("skills", []) or skill_id not in tables["skills"]:
                self.fail(path + ".charge_skill", "charge_skill must be one of this boss's skills")
            if type(mult) not in (int, float) or not math.isfinite(mult) or not 1.0 < mult <= 2.5:
                self.fail(path + ".charge_multiplier", "expected multiplier in (1.0, 2.5]")
        if "stances" in mech:
            stances = mech["stances"]
            valid_tags = {"bow", "shield", "staff", "dagger", "sword", "axe",
                          "wind", "fire", "ice", "lightning", "leaf", "light", "dark"}
            if not isinstance(stances, list) or len(stances) < 2:
                self.fail(path + ".stances", "expected at least two stances")
            else:
                for i, stance in enumerate(stances):
                    where = f"{path}.stances[{i}]"
                    if not self.fields(stance, where, "name weaknesses"):
                        continue
                    if not isinstance(stance["name"], str) or not 1 <= len(stance["name"].strip()) <= 8:
                        self.fail(where + ".name", "expected short stance label")
                    tags = stance["weaknesses"]
                    if (not isinstance(tags, list) or not 1 <= len(tags) <= 4
                            or len(set(tags)) != len(tags)
                            or any(not isinstance(t, str) or t not in valid_tags for t in tags)):
                        self.fail(where + ".weaknesses", "expected 1..4 distinct valid weakness tags")
                if (isinstance(stances[0], dict) and stances[0].get("weaknesses") != foe.get("weaknesses")):
                    self.fail(path + ".stances[0].weaknesses", "first stance must match base enemy weaknesses")

    def field_tracks(self, source: str, path: str, party: bool) -> None:
        names = re.findall(r'"frames"\s*:\s*\[([^\]]*)\]\s*,\s*"loop"\s*:\s*(true|false)\s*,\s*"name"\s*:\s*&?"(\w+)"', source)
        tracks = {name: (re.findall(r'SubResource\("(\w+)"\)', frames), loop) for frames, loop, name in names}
        for direction in ("down", "left", "up", "right"):
            used = set()
            for gait in (("idle", "walk", "run") if party else ("idle", "walk")):
                name = f"{gait}_{direction}"
                keys, loop = tracks.get(name, ([], "false"))
                count = 4 if gait == "idle" else 16
                if loop != "true" or len(keys) != count or len(set(keys) - used) != count:
                    self.fail(path, f"{name} needs a complete loop with {count} independent poses")
                used.update(keys)

    def interactions(self, tables: dict) -> None:
        for key, obj in tables["interactables"].items():
            path = f"interactables.{key}"
            if obj.get("sprite_path", "") != "":
                self.asset(obj["sprite_path"], path + ".sprite_path")
            if not obj["default"] and "wind_dial" not in obj:
                self.fail(path + ".default", "expected a default interaction")
            entries = list(self.children(obj, path, "default", ("lines", "actions choices choice_detail condition staging")))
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
                    if action == "treat" or "cost_item" in spec:
                        cost = spec.get("cost_item")
                        item = tables["items"].get(cost, {}) if isinstance(cost, str) else {}
                        if not item or (action == "treat" and not item.get("meal_effect")):
                            self.fail(where + ".cost_item", "expected an existing item and a meal for treat")
                    self.lines(spec, where)

    def _dimensions(self, room, path):
        for key in ("width_tiles", "height_tiles", "tile_size"):
            if type(room[key]) is not int or room[key] <= 0:
                self.fail(f"{path}.{key}", "expected a positive integer")
                return None
        bounds = (room["width_tiles"] * room["tile_size"], room["height_tiles"] * room["tile_size"])
        if not vector(room["origin"]):
            self.fail(path + ".origin", "expected two finite coordinates")
        spawns = room["spawn_points"]
        if (not isinstance(spawns, dict) or not vector(room["player_spawn"])
                or room["player_spawn"] != spawns.get("default")):
            self.fail(path + ".player_spawn", "player_spawn 与 default 出生点不一致")
        if "cloud_shadows" in room and type(room["cloud_shadows"]) is not bool:
            self.fail(path + ".cloud_shadows", "expected a boolean")
        if "ambient_color" in room and not vector(room["ambient_color"], 3):
            self.fail(path + ".ambient_color", "expected three color channels")
        rects = room.get("collision_rects", [])
        if not isinstance(rects, list):
            self.fail(path + ".collision_rects", "expected an array of collision rectangles")
            return bounds
        for i, rect in enumerate(rects):
            if (not vector(rect, 4) or min(rect[:2]) < 0 or min(rect[2:]) <= 0
                    or rect[0] + rect[2] > bounds[0] or rect[1] + rect[3] > bounds[1]):
                self.fail(f"{path}.collision_rects[{i}]", f"碰撞框越界或无效 {rect}")
        return bounds

    def _placement(self, group, obj, where, bounds, seen):
        for key in ("id", "npc_id", "target_room", "target_spawn", "requires_flag", "keeper"):
            if key in obj and (not isinstance(obj[key], str) or not obj[key].strip()):
                self.fail(f"{where}.{key}", "expected a nonempty ID")
        ref = obj.get("npc_id", obj.get("id"))
        if isinstance(ref, str):
            if ref in seen:
                self.fail(where, f"{group} ID 重复 {ref}")
            seen.add(ref)
        pos = obj["pos"]
        if (not vector(pos) or (group not in ("lights", "decorations")
                                and not all(0 <= n < limit for n, limit in zip(pos, bounds)))):
            self.fail(where + ".pos", f"{ref} 坐标越界或无效 {pos}")
        for key in ("collider_offset", "indicator_offset", "trigger_offset"):
            if key in obj and not vector(obj[key]):
                self.fail(f"{where}.{key}", "expected two finite coordinates")
        for key in ("size", "collider_size", "trigger_size"):
            if key in obj and not positive_size(obj[key]):
                self.fail(f"{where}.{key}", "expected two positive dimensions")
        for key in ("solid", "hotspot_only", "gentle_breathe", "flip_h", "anchor_bottom", "window_view", "sway", "show_label"):
            if key in obj and type(obj[key]) is not bool:
                self.fail(f"{where}.{key}", "expected a boolean")
        for key in ("scale", "energy", "sway_speed", "sway_strength", "rotate_speed", "anchor_pad"):
            if key in obj and (type(obj[key]) not in (int, float) or not math.isfinite(obj[key])
                               or (key == "scale" and obj[key] <= 0)):
                self.fail(f"{where}.{key}", "invalid numeric setting")
        if "z_index" in obj and (type(obj["z_index"]) is not int or not -4096 <= obj["z_index"] <= 4096):
            self.fail(where + ".z_index", "invalid canvas Z index")
        if group == "lights" and not vector(obj["color"], 3):
            self.fail(where + ".color", "expected three color channels")
        if group == "decorations" and obj["layer"] not in ("back", "front", "ysort"):
            self.fail(where + ".layer", "expected back, front or ysort")
        if "solid_rect" in obj and (not vector(obj["solid_rect"], 4) or min(obj["solid_rect"][2:]) <= 0):
            self.fail(where + ".solid_rect", "expected an offset and two positive dimensions")

    def trails(self, tables: dict) -> None:
        used = set()
        for key, lesson in tables["tutorials"].items():
            if "cue" in lesson:
                lines = lesson["cue"]
                if (not isinstance(lines, list) or len(lines) != 2
                        or any(not isinstance(text, str) or text.strip() != text or not 0 < len(text) <= limit
                               or not text.replace("　", " ").isprintable() for text, limit in zip(lines, (12, 14)))):
                    self.fail(f"tutorials.{key}.cue", "expected one short heading and one line of combat help")
            if "trail" not in lesson:
                continue
            path = f"tutorials.{key}.trail"
            trail = lesson["trail"]
            if not self.fields(trail, path, "room target heading text", "near via"):
                continue
            for field, limit in (("heading", 12), ("text", 28), ("near", 28)):
                text = trail.get(field, "")
                if field in trail and (not isinstance(text, str) or not 0 < len(text) <= limit or text != text.strip()
                                       or not text.replace("　", " ").isprintable()):
                    self.fail(path + "." + field, "expected short, single-line guidance")
            room = tables["rooms"].get(str(trail["room"]))
            if not room:
                self.fail(path + ".room", "unknown room")
                continue
            target = trail["target"]
            group = "interactables" if "near" in trail else "portals"
            if not isinstance(target, str) or not any(point["id"] == target for point in room[group]):
                self.fail(path + ".target", f"expected a local placement in {group}")
                continue
            pair = (room["id"], target)
            if pair in used:
                self.fail(path + ".target", "duplicate hint for this target")
            used.add(pair)
            if "via" in trail:
                pos = trail["via"]
                if (group != "portals" or not vector(pos) or min(pos) < 0
                        or pos[0] >= room["width_tiles"] * room["tile_size"]
                        or pos[1] >= room["height_tiles"] * room["tile_size"]):
                    self.fail(path + ".via", "expected a waypoint inside the room on the way to a portal")

    def rooms(self, tables: dict) -> None:
        placed = Counter()
        for key, room in tables["rooms"].items():
            path = f"rooms.{key}"
            bounds = self._dimensions(room, path)
            if not bounds:
                continue
            ambience = room.get("ambience", {})
            if not isinstance(ambience, dict) or ambience.get("particles", "") not in (
                    "", "dust_motes", "wind_petals", "snow", "sea_breeze", "fireflies", "sand_drift", "star_motes"):
                self.fail(path + ".ambience", "unknown particle mode")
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
                seen = set()
                for obj, where in self.children(room, path, name, spec):
                    self._placement(name, obj, where, bounds, seen)
                    if obj.get("sprite_path", "") != "" or name == "decorations":
                        self.asset(obj["sprite_path"], where + ".sprite_path")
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
        schema.journey(data["journey"]["journey"], tables["interactables"])
        schema.morning(data["journey"]["journey"]["morning"], tables)
        schema.quests(data["journey"]["journey"]["quests"], tables)
        if not schema.errors:
            schema.commissions(data["journey"]["journey"], tables)
        schema.skits(tables)
        schema.records(tables)
        schema.interactions(tables)
        schema.rooms(tables)
        if not schema.errors:
            schema.trails(tables)
    return schema.errors
