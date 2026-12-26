class_name HeroGrowth
extends RefCounted


static func progress(hero: Dictionary, rules: Dictionary, exp_total: int, flags: Dictionary) -> Dictionary:
	var stats: Dictionary = hero.stats.duplicate(true)
	var level: int = int(stats.level)
	var unlocked: bool = flags.get(rules.unlock_flag, false)
	var quest_exp: int = 0
	for key: String in rules.quest_exp:
		if flags.get(key, false):
			quest_exp += int(rules.quest_exp[key])
	var total: int = maxi(0, exp_total) + quest_exp
	var remaining: int = total
	var need: int = 0
	while level < int(rules.cap):
		need = floori(float(rules.exp_factor) * pow(level, float(rules.exp_power)) + float(rules.exp_linear) * level)
		if remaining < need:
			break
		remaining -= need
		level += 1
		need = 0
	if need == 0:
		remaining = 0
	var gained: int = level - int(stats.level)
	var gains: Dictionary = {}
	for stat: String in hero.per_level:
		var rate: float = hero.per_level[stat]
		stats[stat] = int(stats[stat]) + floori(rate * gained)
		if need > 0:
			gains[stat] = floori(rate * (gained + 1)) - floori(rate * gained)
	stats.level = level
	var points: int = level - 1
	for key: String in rules.point_flags:
		if flags.get(key, false):
			points += 1
	return {
		"stats": stats, "exp": total, "battle_exp": maxi(0, exp_total), "quest_exp": quest_exp,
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
			var price: int = cost(hero, skill, rank, rules)
			if price <= left and growth.stats.level >= maxi(int(rules.rank_levels[rank - 1]), int(skill.get("learn_level", 1))):
				left -= price
				ranks[id] = rank
	if source.get("worn") is Array:
		for id: Variant in source.worn:
			if id is String and ranks.has(id) and hero.get("talents", {}).has(id) and id not in worn and worn.size() < int(rules.passive_slots):
				worn.append(id)
	return {"ranks": ranks, "worn": worn, "left": left}


static func upgraded(skill: Dictionary, rank: int, rules: Dictionary) -> Dictionary:
	var result: Dictionary = skill.duplicate(true)
	result.rank = rank
	var factor: float = 1.0 + float(rules.rank_bonus[rank - 1])
	if result.has("heal_hp"):
		result.heal_hp = float(result.heal_hp) * factor
	elif result.hits > 0:
		result.power = float(result.power) * factor
	else:
		result.sp_cost = maxi(1, int(result.sp_cost) - rank / 2)
	return result
