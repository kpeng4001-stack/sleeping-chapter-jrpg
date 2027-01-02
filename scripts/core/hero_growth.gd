class_name HeroGrowth
extends RefCounted

static var _curve_cache: Dictionary = {}


static func _thresholds(rules: Dictionary) -> Array[int]:
	var key: Array = [rules.cap, rules.exp_factor, rules.exp_power, rules.exp_linear]
	var cached: Dictionary = _curve_cache
	if cached.get("key", []) == key:
		return cached.thresholds
	var thresholds: Array[int] = [0, 0]
	for level: int in range(1, rules.cap):
		var required: int = floori(float(rules.exp_factor) * pow(level, float(rules.exp_power)) + float(rules.exp_linear) * level)
		thresholds.append(thresholds[level] + required)
	thresholds.make_read_only()
	_curve_cache = {"key": key, "thresholds": thresholds}
	return thresholds


static func exp_to_level(rules: Dictionary, growth: Dictionary, target: int) -> int:
	if growth.is_empty() or target < 1 or target > rules.cap:
		return -1
	var level: int = growth.stats.level
	if target <= level:
		return 0
	var thresholds: Array[int] = _thresholds(rules)
	return thresholds[target] - thresholds[level] - int(growth.current)


static func combat_stats(stats: Dictionary, bonus: Dictionary, rules: Dictionary, meal_crit: int) -> Dictionary:
	var result := {
		"spell": int(stats.atk) + floori(maxi(0, stats.intelligence - 10) / 3.0),
		"ward": int(stats.def) + floori(stats.intelligence / 14.0),
		"penetration": floori(stats.strength / 20.0),
		"crit": roundi(100.0 * rules.critical_chance) + mini(25, floori(stats.agility / 6.0)) + meal_crit,
		"crit_power": roundi(100.0 * rules.critical_multiplier) + mini(50, 3 * floori(stats.strength / 15.0)),
		"break_bonus": mini(20, 3 * floori(stats.strength / 15.0)),
		"block": floori(stats.vitality / 6.0),
		"focus": mini(8, floori(stats.intelligence / 10.0)),
		"healing": 0,
	}
	for stat: String in bonus:
		result[stat] += int(bonus[stat])
	result.crit = mini(100, result.crit)
	return result


static func _growth_rates(hero: Dictionary) -> Dictionary:
	var rates: Dictionary = {}
	for key: String in GameConstants.ATTRIBUTES:
		rates[key] = roundi(hero.per_level[key] * 100)
	rates.max_hp = rates.strength * 3 + rates.vitality * 8
	rates.max_sp = rates.intelligence * 3
	rates.atk = rates[hero.attack_attribute]
	rates.def = rates.vitality
	rates.spd = roundi(rates.agility * 0.8)
	return rates


static func progress(hero: Dictionary, rules: Dictionary, exp_total: int, flags: Dictionary, implied: Dictionary = {}) -> Dictionary:
	var stats: Dictionary = hero.stats.duplicate(true)
	var base: int = int(stats.level)
	var unlocked: bool = flags.get(rules.unlock_flag, false) or implied.has(rules.unlock_flag)
	var quest_exp: int = 0
	for key: String in rules.quest_exp:
		if flags.get(key, false):
			quest_exp += int(rules.quest_exp[key])
	var total: int = maxi(0, exp_total) + quest_exp
	var thresholds: Array[int] = _thresholds(rules)
	var cap: int = int(rules.cap)
	var position: int = thresholds[base] + mini(total, thresholds[cap] - thresholds[base])
	var level: int = thresholds.bsearch(position, false) - 1
	var remaining: int = position - thresholds[level]
	var need: int = thresholds[level + 1] - thresholds[level] if level < cap else 0
	var gained: int = level - base
	var gains: Dictionary = {}
	var rates: Dictionary = _growth_rates(hero)
	for stat: String in rates:
		var rate: int = rates[stat]
		stats[stat] = int(stats[stat]) + floori(rate * gained / 100.0)
		if need > 0:
			gains[stat] = floori(rate * (gained + 1) / 100.0) - floori(rate * gained / 100.0)
	stats.level = level
	var points: int = level - 1
	var bonuses: Dictionary = {}
	var next_milestone: Dictionary = {}
	var milestone_exp: int = 0
	for milestone: Dictionary in rules.milestones:
		var stat: String = milestone.stat
		if milestone.level <= level:
			bonuses[stat] = bonuses.get(stat, 0) + int(milestone.value)
			stats[stat] += int(milestone.value)
			points += int(milestone.get("study_points", 0))
			continue
		next_milestone = milestone.duplicate()
		milestone_exp = thresholds[int(milestone.level)] - position
		if milestone.level == level + 1:
			gains[stat] += int(milestone.value)
		break
	var completed: Array[String] = []
	var objective: Dictionary = {}
	if unlocked:
		if hero.has("ex_quest"):
			for step: Dictionary in hero.get("ex_quest", []):
				if step.has("requires_flag") and not flags.get(step.requires_flag, false) and not implied.has(step.requires_flag):
					objective = {"goal": step.gate_hint}
					break
				if not flags.get(step.complete_flag, false):
					objective = step.duplicate()
					break
				completed.append(step.complete_flag)
		elif hero.has("ex_skills"):
			for milestone_flag: String in ["flag_ch2_completed", "flag_ch3_completed", "flag_ch4_completed", "flag_ch5_completed"]:
				if flags.get(milestone_flag, false) or implied.has(milestone_flag):
					completed.append(milestone_flag)
	for key: String in rules.point_flags:
		if flags.get(key, false):
			points += 1
	return {
		"healing_bonus": int(stats.intelligence) - int(hero.stats.intelligence),
		"completed": completed, "objective": objective, "stats": stats, "exp": total, "battle_exp": maxi(0, exp_total), "quest_exp": quest_exp,
		"bonuses": bonuses, "next_milestone": next_milestone, "milestone_exp": milestone_exp,
		"current": remaining, "need": need, "next_gains": gains, "points": points, "unlocked": unlocked,
	}


static func courses(hero: Dictionary, skills: Dictionary) -> Array:
	var ids: Array = hero.skills.duplicate()
	if hero.has("study_skill"):
		ids.append(hero.study_skill)
	for branch: Array in hero.get("study_paths", []):
		for id: String in branch:
			if id not in ids:
				ids.append(id)
	ids.append_array(hero.get("advanced", []))
	for key: String in hero.get("talents", {}):
		if key not in ids:
			ids.append(key)
	return ids.filter(func(id: String) -> bool: return skills.has(id) or hero.get("talents", {}).has(id))


static func prerequisite(hero: Dictionary, id: String) -> String:
	for branch: Array in hero.get("study_paths", []):
		var index: int = branch.find(id)
		if index > 0:
			return branch[index - 1]
	return ""


static func cost(hero: Dictionary, skill: Dictionary, rank: int, rules: Dictionary) -> int:
	if rank == 0:
		return 0
	if skill.is_empty():
		return rank
	return int(rules.rank_costs[rank - 1]) + (0 if skill.id in hero.skills else int(skill.learn_cost))


static func plan(hero: Dictionary, skills: Dictionary, rules: Dictionary, growth: Dictionary, source: Dictionary) -> Dictionary:
	var ranks: Dictionary = {}
	var worn: Array[String] = []
	var left: int = growth.points
	var requested: Variant = source.get("ranks", {})
	if growth.unlocked and requested is Dictionary:
		for id: String in courses(hero, skills):
			var parent: String = prerequisite(hero, id)
			if not parent.is_empty() and parent not in hero.skills and not ranks.has(parent):
				continue
			var value: Variant = requested.get(id)
			if not (value is int or value is float) or value < 1 or value > rules.rank_levels.size() or value != int(value):
				continue
			var rank: int = int(value)
			var skill: Dictionary = skills.get(id, {})
			var talent: Dictionary = hero.get("talents", {}).get(id, {})
			if not talent.is_empty() and (rank > talent["values"].size() or growth.stats.level < talent.get("learn_level", 1)):
				continue
			if skill.has("unlock_flag") and skill.unlock_flag not in growth.completed:
				continue
			var price: int = cost(hero, skill, rank, rules)
			if price <= left and growth.stats.level >= maxi(int(rules.rank_levels[rank - 1]), int(skill.get("learn_level", 1))):
				left -= price
				ranks[id] = rank
	if source.get("worn") is Array:
		for id: Variant in source.worn:
			if id is String and ranks.has(id) and hero.get("talents", {}).has(id) and id not in worn and worn.size() < int(rules.passive_slots):
				worn.append(id)
	var active: Array[String] = []
	var alternate: Array[String] = []
	var choices: Variant = source.get("active")
	var learned: Array = hero.skills.duplicate()
	for id: String in ranks:
		if skills.has(id) and id not in learned:
			learned.append(id)
	if choices is Array:
		for id: Variant in choices:
			if id is String and id in learned and id not in active and active.size() < rules.active_slots:
				active.append(id)
	if active.is_empty():
		active.assign(hero.skills if choices is Array else learned.slice(0, int(rules.active_slots)))
	if source.get("alternate") is Array:
		for id: Variant in source.alternate:
			if id is String and id in learned and ranks.get(id) == 5 and id not in alternate:
				alternate.append(id)
	var available: Array[String] = []
	for id: String in hero.get("ex_skills", []):
		if skills[id].unlock_flag in growth.completed:
			available.append(id)
	var ex: String = available[0] if not available.is_empty() else ""
	if source.get("ex") is String and source.ex in available:
		ex = source.ex
	return {"ranks": ranks, "worn": worn, "left": left, "active": active, "alternate": alternate, "ex": ex, "available": available}


static func upgraded(skill: Dictionary, rank: int, rules: Dictionary, alternate: bool = false) -> Dictionary:
	var result: Dictionary = skill.duplicate(true)
	result.rank = rank
	result.alternate = alternate and rank == 5
	if rank >= 4:
		result.sp_cost = maxi(1, int(result.sp_cost) - 1)
	var factor: float = 1.0 + float(rules.rank_bonus[rank - 1])
	if result.has("heal_hp"):
		result.heal_hp = float(result.heal_hp) * factor
	elif result.hits > 0:
		result.power = float(result.power) * factor
	else:
		result.sp_cost = maxi(1, int(result.sp_cost) - int(rank >= 2))
	return result
