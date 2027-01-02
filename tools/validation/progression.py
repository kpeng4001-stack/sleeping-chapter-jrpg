"""Potential reachability for shipped content. Geometry, choices and timing also need play tests."""

from collections import Counter
from itertools import product
from pathlib import Path
import re


def _requirements(conditions, index, count, explored, period, items):
    """Force every earlier row to miss and this row to match. The terminal index means no match.

    Once numeric tests and inventory are fixed, each row depends on at most one flag.
    The minimum inventory for a match is sufficient since adding items can only enable earlier rows.
    """
    flags = {}
    for i, row in enumerate(conditions[:index + 1]):
        match = i == index
        if (row.get("time_of_day", period) != period or row.get("inspect_count_eq", count) != count
                or row.get("inspect_count_gte", 0) > count or row.get("min_explored_objects", 0) > explored
                or ("has_item" in row and row["has_item"] not in items)):
            if match:
                return None
            continue
        if "flag" not in row:
            if not match:
                return None
            continue
        required = row.get("equals", True) == match
        if flags.setdefault(row["flag"], required) != required:
            return None
    return flags


def _branches(entry):
    for choice in entry.get("choices") or [{}]:
        yield entry.get("actions", []) + choice.get("actions", [])


def _stages(key, entries, capacity, milestones, errors):
    """Return possible positive prerequisites and check immediate repeat of unguarded payouts."""
    conditions = [entry.get("condition", {}) for entry in entries]
    counts = {0, 1}
    explored = {0, 1}
    for row in conditions:
        for field in ("inspect_count_eq", "inspect_count_gte"):
            if field in row:
                n = row[field]
                counts.update([max(0, n - 1), n, n + 1])
        if "min_explored_objects" in row:
            n = row["min_explored_objects"]
            explored.update([max(0, n - 1), n])
    samples = [(n, seen, t) for n, seen, t in product(counts, explored, ("day", "night"))
               if int(n > 0) <= seen <= capacity - int(n == 0)]
    if entries and any(a["type"] != "toast" for branch in _branches(entries[-1]) for a in branch):
        if any(_requirements(conditions, len(entries), *sample, set()) is not None for sample in samples):
            errors.append(f"{key}.default[{len(entries)-1}]: unsafe fallback with side effects")
    for index, entry in enumerate(entries):
        path = f"{key}.default[{index}]"
        needed = set()
        held = {conditions[index]["has_item"]} if "has_item" in conditions[index] else set()
        payout = [a for a in _branches(entry) if any(x["type"] in ("add_gold", "add_map_progress", "add_item") for x in a)]
        repeat = False
        for count, seen, period in samples:
            flags = _requirements(conditions, index, count, seen, period, held)
            if flags is None:
                continue
            needed.add(frozenset(k for k, on in flags.items() if on))
            for effects in payout:
                after = flags.copy()
                after.update({a["key"]: a.get("value", True) for a in effects if a["type"] == "set_flag"})
                gained = {a["id"] for a in effects if a["type"] == "add_item"}
                scene = any(a["type"] == "set_flag" and a["key"] in milestones and not flags.get(a["key"])
                            for branch in _branches(entry) for a in branch)
                visits = count if scene else count + 1
                later = _requirements(conditions, index, visits, seen + int(count == 0 and visits > 0), period, held | gained)
                if later is not None and all(after.get(k, on) == on for k, on in later.items()):
                    repeat = True
        if not needed:
            errors.append(f"{path}: shadowed or impossible condition")
        if repeat:
            errors.append(f"{path}: repeatable reward without a guard")
        for required in needed:
            yield index, required | {"items." + item for item in held}


def _closure(rules):
    found = set()
    while True:
        before = len(found)
        for result, required in rules:
            if found.issuperset(required):
                found.add(result)
        if len(found) == before:
            return found


class _Campaign:
    def __init__(self, tables):
        self.tables = tables
        self.rules = []

    def allow(self, result, *conditions):
        self.rules.append((result, set(conditions) - {None}))

    def actions(self, effects, *conditions):
        for act in effects:
            kind = act["type"]
            if kind == "set_flag" and act.get("value", True):
                self.allow(act["key"], *conditions)
            elif kind == "handover":
                gate = (*conditions, "items." + act["id"], act["requires_flag"])
                self.allow(act["key"], *gate)
                self.actions(act["rewards"], *gate)
            elif kind == "add_item":
                self.allow("items." + act["id"], *conditions)
            elif kind == "join_party":
                self.allow("actors." + act["id"], *conditions)
            elif kind.startswith("unlock_"):
                table = {"unlock_book": "books", "unlock_skit": "skits", "unlock_codex": "codex"}[kind]
                self.allow(table + "." + act["id"], *conditions)

    def world(self, ids):
        tables = self.tables
        rooms = tables["rooms"]
        start = ids["DEFAULT_ROOM_ID"]
        self.allow("rooms." + start)
        self.allow("dialogues." + ids["INTRO_DIALOGUE_ID"])
        self.allow("dialogues." + ids["TOWN_INTRO_DIALOGUE_ID"], "rooms." + ids["TOWN_ROOM_ID"])
        for name, dialogue in tables["dialogues"].items():
            self.actions(dialogue.get("actions", []), "dialogues." + name)
        for name, room in rooms.items():
            here = "rooms." + name
            for portal in room["portals"]:
                self.allow("rooms." + portal["target_room"], here, portal.get("requires_flag"))
                if "blocked_dialogue" in portal:
                    self.allow("dialogues." + portal["blocked_dialogue"], here)
            if "arrival" in room:
                arrival = room["arrival"]
                self.allow("dialogues." + arrival["dialogue"], here, arrival["requires_flag"])
            for rule in room.get("wind_puzzle", {}).get("rules", []):
                self.actions(rule["actions"], here)
            for marker in room.get("encounters", []):
                encounter_id = marker["id"]
                source = "encounters." + encounter_id
                encounter = tables["encounters"][encounter_id]
                lures = encounter.get("lure", {}).get("sources", [])
                for lure in lures or [None]:
                    self.allow(source, here, marker.get("requires_flag"), "encounters." + lure if lure else None)
                if "clear_flag" in encounter:
                    self.allow(encounter["clear_flag"], source)
                if "story" in encounter:
                    story = encounter["story"]
                    for dialogue in [story["intro"], *story["outro"]]:
                        self.allow("dialogues." + dialogue, source)
                if "gear_drop" in encounter:
                    self.allow("items." + encounter["gear_drop"], source)
                    self.allow("items." + tables["battle_rules"]["field_loot"]["material"], source)
                groups = [encounter["enemies"]]
                for rotation in encounter.get("rotation", {}).values():
                    groups.extend(rotation)
                for enemy in {unit for group in groups for unit in group}:
                    self.allow("enemies." + enemy, source)
        for name, enemy in tables["enemies"].items():
            if enemy.get("codex_id"):
                self.allow("codex." + enemy["codex_id"], "enemies." + name)
            for drop in enemy.get("drops", []):
                if drop["chance"] > 0:
                    self.allow("items." + drop["id"], "enemies." + name)
        for name, item in tables["items"].items():
            if item["initial_qty"] > 0:
                self.allow("items." + name)

    def shops(self):
        tables = self.tables
        for key, shop in tables["shops"].items():
            at = "interactables." + key
            if shop["rest"] and not shop.get("wait_only"):
                self.allow("trade.rest", at)
            for shelf in [shop["goods"], *shop.get("shelves", [])]:
                for item in shelf:
                    self.allow("items." + item, at)
                    if tables["items"][item]["category"] == "料理":
                        self.allow("trade.food_pair", at)
            for offer in shop.get("service", {}).get("offers", {}).values():
                for item in offer.get("items", {}):
                    self.allow("items." + item, at, *("items." + k for k in offer["costs"]))
            for recipe in shop.get("alchemy", {}).values():
                self.allow("items." + recipe["product"], at, *("items." + k for k in recipe["costs"]))

    def stories(self, actors, scenes, errors):
        tables = self.tables
        objects, journey = tables["interactables"], tables["journey"]
        sizes = Counter(obj["room"] for obj in objects.values())
        for key, obj in objects.items():
            source = "interactables." + key
            self.allow(source, "rooms." + obj["room"])
            entries = obj.get("default", [])
            for i, requires in _stages(key, entries, sizes[obj["room"]], scenes, errors):
                for branch in _branches(entries[i]):
                    self.actions(branch, source, *requires)
            for spec in obj.get("path_actions", {}).values():
                cost = "items." + spec["cost_item"] if spec.get("cost_item") else None
                self.actions(spec.get("actions", []), source, "actors." + spec["actor"], cost)

        for actor in actors:
            previous = tables["battle_rules"]["growth"]["unlock_flag"]
            for stage in tables["characters"][actor].get("ex_quest", []):
                target = stage["object"]
                for branch in _branches(objects[target]["quest"]):
                    self.actions(branch, "interactables." + target, previous, stage.get("requires_flag"))
                previous = stage["complete_flag"]
        for quest in journey["quests"].values():
            if quest.get("companion") in actors:
                previous = quest["unlock_flag"]
                for step in quest["steps"]:
                    for scene in [step, *step.get("choices", [])]:
                        self.allow(scene["flag"], previous, "interactables." + step["object"])
                    previous = step["flag"]
        for key, skit in tables["skits"].items():
            gate = skit.get("unlock", {})
            if "flag" in gate:
                self.allow("skits." + key, gate["flag"])
            if "trade" in gate:
                self.allow("skits." + key, "trade." + gate["trade"])
            if "inspect" in gate:
                self.allow("skits." + key, "interactables." + gate["inspect"], gate.get("requires_flag"))
        if "caelring_compass" in tables["items"]:
            six = tuple(f"flag_joe_letter_0{i}_done" for i in range(1, 7))
            self.allow("flag_joe_all_letters_done", *six)
            self.allow("items.caelring_compass", "flag_joe_all_letters_done")


def check(data: dict, root: Path) -> list[str]:
    tables = {k: v["entries" if k == "codex" else k] for k, v in data.items()}
    rooms, journey = tables["rooms"], tables["journey"]
    constants = (root / "scripts/core/constants.gd").read_text(encoding="utf8")
    ids = dict(re.findall(r'^const (\w+)\s*(?::\s*String\s*=|:=|=)\s*"(\w+)"', constants, re.M))
    for field in ("DEFAULT_ROOM_ID", "TOWN_ROOM_ID", "INTRO_DIALOGUE_ID", "TOWN_INTRO_DIALOGUE_ID"):
        name = "rooms" if field.endswith("ROOM_ID") else "dialogues"
        if ids.get(field) not in tables[name]:
            return [f"[Progression] invalid entry {field}"]
    start = ids["DEFAULT_ROOM_ID"]
    actors = {k for k, hero in tables["characters"].items() if hero.get("initial_in_party")}
    steps = [s for milestone in journey["milestones"].values() for s in milestone["steps"]]
    scenes = {s["flag"] for s in steps if "first_inspection" not in s}
    errors = []
    campaign = _Campaign(tables)
    for actor in actors:
        campaign.allow("actors." + actor)
    campaign.world(ids)
    campaign.shops()
    campaign.stories(actors, scenes, errors)
    found = _closure(campaign.rules)
    back = [(start, set())]
    for key, room in rooms.items():
        for portal in room["portals"]:
            if "requires_flag" not in portal or portal["requires_flag"] in found:
                back.append((key, {portal["target_room"]}))
    returns = _closure(back)
    for key in rooms:
        if "rooms." + key not in found:
            errors.append("unreachable room " + key)
        elif key not in returns:
            errors.append("no return route from " + key)
    for step in steps:
        if step["flag"] not in found:
            errors.append("unreachable milestone " + step["flag"])
    for actor in sorted(actors):
        for step in tables["characters"][actor].get("ex_quest", []):
            if step["complete_flag"] not in found:
                errors.append(f"{actor}.ex_quest: unreachable " + step["complete_flag"])
    for key, quest in journey["quests"].items():
        required = [quest["unlock_flag"]]
        required.extend(s["flag"] if "flag" in s else "items." + s["has_item"] for s in quest["steps"])
        for target in required:
            if target not in found:
                errors.append(f"quests.{key}: unreachable {target}")
    for name in ("items", "encounters", "enemies", "books", "codex", "skits", "dialogues"):
        for key in tables[name]:
            if name + "." + key not in found:
                errors.append(f"no source for {name}.{key}")
    return ["[Progression] " + error for error in errors]
