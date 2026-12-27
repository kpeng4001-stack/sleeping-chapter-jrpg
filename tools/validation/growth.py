"""Validate the progression tables and their links to combat and field guidance."""

import math
import re


def check(data: dict) -> list[str]:
    errors = []
    rules = data["battle_rules"]["battle_rules"].get("growth")
    if not isinstance(rules, dict):
        return ["[Growth] Missing growth rules"]

    def positive(value):
        return type(value) in (int, float) and math.isfinite(value) and value > 0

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
    if rules["cap"] > 1000 or rules["rank_levels"][-1] > rules["cap"]:
        errors.append("[Growth] Invalid level bounds")

    if rules.get("active_slots") != 3 or rules["passive_slots"] != 2:
        errors.append("[Growth] Invalid loadout capacity")
    skills = data["skills"]["skills"]
    for key, skill in skills.items():
        if "self_heal" in skill and (not integer(skill["self_heal"]) or not skill.get("hits")):
            errors.append(f"[Growth] Invalid {key}.self_heal")
    objectives = set()
    techniques = {
        "raine": ["redirect", "ambush", "delay", "promise", "path", "skyline", "route"],
        "hilda": ["cover", "share", "flare", "soup", "counter", "banquet", "bulwark"],
    }
    targets = {"single_enemy": {"redirect", "ambush", "delay", "bash"},
               "all_enemies": {"flare", "skyline"}, "single_ally": {"promise", "path", "share", "soup", "cover"},
               "all_allies": {"counter", "route", "bulwark", "banquet", "meal"}}
    for sid, skill in skills.items():
        kind = skill.get("technique")
        if kind is not None and (not isinstance(kind, str) or kind not in targets.get(skill.get("target"), set())
                                 or bool(skill["hits"]) != (skill["target"] in {"single_enemy", "all_enemies"})
                                 or ("heal_hp" in skill) != (kind in {"meal", "share", "soup", "banquet"})):
            errors.append(f"[Growth] Invalid technique {sid}")
        if ("line" in skill) != sid.startswith("ex_") or ("line" in skill and not str(skill["line"] or "").strip()):
            errors.append(f"[Growth] Invalid EX line {sid}")
    for key, hero in data["characters"]["characters"].items():
        rates = hero.get("per_level")
        if (not isinstance(rates, dict) or set(rates) != {"max_hp", "max_sp", "atk", "def", "spd"}
                or not all(positive(v) for v in rates.values()) or hero["stats"]["level"] > rules["cap"]):
            errors.append(f"[Growth] Invalid {key}.per_level or level")
        if "trait" in hero and (hero["trait"] not in ("red_mark", "embers") or not isinstance(hero.get("trait_text"), str)
                                or not hero["trait_text"].strip()):
            errors.append(f"[Growth] Invalid {key}.trait")
        if "study_skill" in hero or hero.get("initial_in_party"):
            sid = hero.get("study_skill")
            skill = skills.get(sid, {}) if isinstance(sid, str) else {}
            if (sid in hero["skills"] or not integer(skill.get("learn_level")) or skill["learn_level"] > rules["cap"]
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
            if (not isinstance(advanced, list) or len(advanced) != 5 or not isinstance(ex, list) or len(ex) != 2
                    or not all(isinstance(i, str) and i in skills for i in advanced + ex)
                    or [skills[i].get("technique") for i in advanced + ex] != techniques[key]
                    or any(not integer(skills[i].get("learn_level")) or skills[i]["learn_level"] > rules["cap"]
                           or not integer(skills[i].get("learn_cost")) for i in advanced)
                    or [skills[i].get("unlock_flag") for i in advanced + ex] != [None] * 3 + [flags[0], flags[2], flags[1], flags[3]]):
                errors.append(f"[Growth] Invalid {key}.advanced or ex_skills")
        talents = hero.get("talents", {})
        if not isinstance(talents, dict):
            errors.append(f"[Growth] Invalid {key}.talents")
            continue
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
            if (name not in {"ink", "co_draw", "familiar", "apron", "extra", "draw", "focus", "trail", "ember", "simmer", "wall", "rescue"} or name in skills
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
