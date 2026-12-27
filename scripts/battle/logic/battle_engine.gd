class_name BattleEngine
extends RefCounted

var round_number: int = 1
var outcome: GameConstants.BattleOutcome = GameConstants.BattleOutcome.ACTIVE

var _gear_drop: String
var _grades: Dictionary
var _encounter_id: String
var _rules: Dictionary
var _skills: Dictionary
var _items: Dictionary
var _inventory: Dictionary
var _known: Dictionary
var _starting_weaknesses: Dictionary
var opening_reveal: String = ""
var _can_escape: bool
var _units: Array[BattleUnit] = []
var _order: Array[int] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _fixed: bool
var _rewards: Dictionary = {"exp": 0, "gold": 0, "drops": {}}


func _init(source: Dictionary, battle_seed: int, fixed_damage: bool = false) -> void:
	var setup: Dictionary = source.duplicate(true)
	_encounter_id = setup.id
	_gear_drop = setup.get("gear_drop", "")
	_grades = setup.get("grades", {})
	_rules = setup.rules
	_skills = setup.skills
	_items = setup.items
	_inventory = setup.get("inventory", {})
	_known = setup.get("known_weaknesses", {})
	_starting_weaknesses = _known.duplicate(true)
	_can_escape = setup.can_escape
	_rng.seed = battle_seed
	_fixed = fixed_damage
	for hero: Dictionary in setup.heroes:
		_units.append(BattleUnit.new(_units.size(), hero, false, int(_rules.bp_initial)))
	for foe: Dictionary in setup.foes:
		_units.append(BattleUnit.new(_units.size(), foe, true, 0))
	for hero: Dictionary in setup.heroes:
		if hero.get("passives", {}).has(GameConstants.PASSIVE_OPENING_SURVEY):
			_survey(battle_seed)
			break
	_order = _initiative(round_number)


func _survey(battle_seed: int) -> void:
	var candidates: Array[BattleUnit] = []
	var hidden: Dictionary = {}
	for foe: BattleUnit in _living(true):
		var unknown: Array = []
		for tag: String in foe.data.weaknesses:
			if tag not in _known.get(foe.data.id, []):
				unknown.append(tag)
		if not unknown.is_empty():
			candidates.append(foe)
			hidden[foe.slot] = unknown
	if candidates.is_empty():
		return
	var survey_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	survey_rng.seed = battle_seed
	var target: BattleUnit = candidates[survey_rng.randi_range(0, candidates.size() - 1)]
	var tags: Array = hidden[target.slot]
	opening_reveal = tags[survey_rng.randi_range(0, tags.size() - 1)]
	_discover(target, [opening_reveal])


func unit(slot: int) -> Dictionary:
	if slot < 0 or slot >= _units.size():
		return {}
	return _units[slot].snapshot()


func skill_info(id: String) -> Dictionary:
	return _skills.get(id, {}).duplicate(true)


func current_actor() -> int:
	return _order.front() if not _order.is_empty() else -1


func turn_order() -> Array[int]:
	return _order.duplicate()


func next_order() -> Array[int]:
	if outcome != GameConstants.BattleOutcome.ACTIVE:
		return []
	return _initiative(round_number + 1)


func result() -> Dictionary:
	var units: Array[Dictionary] = []
	for actor: BattleUnit in _units:
		units.append(actor.snapshot())
	return {
		"encounter_id": _encounter_id, "units": units,
		"outcome": outcome, "round": round_number, "rewards": _rewards.duplicate(true),
		"inventory": _inventory.duplicate(true), "known_weaknesses": _known.duplicate(true),
	}


func _initiative(turn: int) -> Array[int]:
	var order: Array[int] = []
	var scores: Dictionary = {}
	var ties: RandomNumberGenerator = RandomNumberGenerator.new()
	ties.seed = hash([_rng.seed, turn])
	var jitter: float = float(_rules.tie_jitter)
	for actor: BattleUnit in _units:
		if actor.available(turn):
			order.append(actor.slot)
			scores[actor.slot] = float(actor.speed()) * (1.0 + ties.randf_range(-jitter, jitter))
	order.sort_custom(func(a: int, b: int) -> bool:
		if (_units[a].priority_round == turn) != (_units[b].priority_round == turn):
			return _units[a].priority_round == turn
		if _units[a].defending != _units[b].defending:
			return _units[a].defending
		if _units[a].speed() != _units[b].speed():
			return _units[a].speed() > _units[b].speed()
		return scores[a] > scores[b]
	)
	return order


func _living(enemy: bool) -> Array[BattleUnit]:
	var living: Array[BattleUnit] = []
	for actor: BattleUnit in _units:
		if actor.enemy == enemy and actor.hp > 0:
			living.append(actor)
	return living


func _valid_target(slot: int, enemy: bool) -> bool:
	return slot >= 0 and slot < _units.size() and _units[slot].enemy == enemy and _units[slot].hp > 0


func act(action: GameConstants.BattleAction, target: int = -1, id: String = "", boost: int = 0) -> Dictionary:
	if current_actor() < 0:
		return {}
	var actor: BattleUnit = _units[current_actor()]
	if actor.enemy or boost < 0 or boost > actor.bp or boost >= _rules.damage_boost.size():
		return {}
	var skill: Dictionary = {}
	match action:
		GameConstants.BattleAction.ATTACK:
			if not _valid_target(target, true):
				return {}
		GameConstants.BattleAction.SKILL:
			skill = _skills.get(id, {})
			if not _valid_skill(actor, skill, target, boost):
				return {}
		GameConstants.BattleAction.ITEM:
			if boost > 0 or not _valid_target(target, false) or int(_inventory.get(id, 0)) <= 0:
				return {}
			if not _items.get(id, {}).get("battle_effect") is Dictionary:
				return {}
		GameConstants.BattleAction.DEFEND:
			if boost > 0:
				return {}
		GameConstants.BattleAction.ESCAPE:
			if boost > 0 or not _can_escape:
				return {}
		_:
			return {}
	return _execute(actor, action, target, id, skill, boost)


func _valid_skill(actor: BattleUnit, skill: Dictionary, target: int, boost: int) -> bool:
	if skill.is_empty() or skill.id not in actor.data.skills or int(skill.sp_cost) > actor.sp:
		return false
	if skill.has("line"):
		if actor.ex_used or boost != GameConstants.EX_BP:
			return false
	elif skill.hits == 0 and not skill.has("heal_hp") and boost != 0:
		return false
	if skill.target == GameConstants.TARGET_SINGLE_ALLY:
		return _valid_target(target, false) and (skill.get("technique") != "cover" or actor.slot != target)
	if skill.target == GameConstants.TARGET_SINGLE_ENEMY:
		return _valid_target(target, true)
	if skill.target == GameConstants.TARGET_ALL_ALLIES:
		return skill.has("heal_hp") or skill.get("technique") in ["counter", "route", "bulwark"]
	return skill.target == GameConstants.TARGET_ALL_ENEMIES and skill.hits > 0


func _rivet_ready(actor: BattleUnit) -> bool:
	return actor.affix("rivet") > 0 and actor.triggers.get("rivet") != round_number


func _armor_mastery(skill: Dictionary, weak: bool) -> bool:
	return weak and skill.get("rank", 1) == 5 and not skill.get("alternate", false)


func shield_preview(slot: int, id: String = "", boost: int = 0) -> Dictionary:
	if current_actor() < 0 or not _valid_target(slot, true):
		return {}
	var actor: BattleUnit = _units[current_actor()]
	if actor.enemy or boost < 0 or boost > actor.bp or boost >= _rules.damage_boost.size():
		return {}
	var skill: Dictionary = _skills.get(id, {})
	if id and (id not in actor.data.skills or skill.get("hits", 0) <= 0):
		return {}
	var victim: BattleUnit = _units[slot]
	var tags: Array = [actor.data.weapon_type] if not id else [skill.weapon_type, skill.element]
	var weak: bool = _known_match(victim, tags, _known)
	var path: bool = actor.path and not _known.get(victim.data.id, []).is_empty() and not weak
	weak = weak or path
	var marked: bool = victim.marked_by >= 0 and victim.marked_by != actor.slot
	var rivet: bool = marked and not weak and _rivet_ready(actor)
	var mastery: bool = _armor_mastery(skill, weak)
	var points: int = actor.route + int(mastery) + int(marked and (weak or rivet))
	if weak:
		points += int(skill.get("hits", 1 + boost))
	if skill.get("technique") == "skyline" and actor.awakened():
		points += 1
	return {"points": mini(points, victim.shield), "mastery": mastery, "path": path,
		"route": actor.route, "rivet": rivet, "mark": marked and weak}


func enemy_intent(slot: int) -> String:
	if slot not in _order or not _units[slot].enemy:
		return ""
	var actor: BattleUnit = _units[slot]
	var choices: Array = actor.data.skills
	return choices[actor.actions_taken % choices.size()]


func enemy_step() -> Dictionary:
	var id: String = enemy_intent(current_actor())
	if id.is_empty():
		return {}
	var actor: BattleUnit = _units[current_actor()]
	var skill: Dictionary = _skills[id]
	var target: int = -1
	if skill.target == GameConstants.TARGET_SINGLE_ALLY:
		var party: Array[BattleUnit] = _living(false)
		target = party[_rng.randi_range(0, party.size() - 1)].slot
	return _execute(actor, GameConstants.BattleAction.SKILL, target, id, skill, 0)


func _execute(actor: BattleUnit, action: GameConstants.BattleAction, target: int, id: String, skill: Dictionary, boost: int) -> Dictionary:
	var effects: Array[Dictionary] = []
	var event: Dictionary = {
		"round": round_number, "actor": actor.slot, "action": action, "id": id,
		"boost": boost, "effects": effects,
	}
	actor.defending = action == GameConstants.BattleAction.DEFEND
	actor.bp -= boost
	actor.spent_bp = boost > 0
	actor.actions_taken += 1
	actor.bulwark = false
	actor.counter = false
	if actor.defending:
		actor.add_heat(1, round_number)
	if skill.has("line"):
		actor.ex_used = true
		actor.bp = mini(int(_rules.bp_cap), actor.bp + actor.affix("echo"))
		event["awakened"] = actor.awakened()
		event["line"] = skill.line
		boost = 0
	match action:
		GameConstants.BattleAction.ATTACK:
			_strike(actor, _units[target], {}, boost, effects)
		GameConstants.BattleAction.SKILL:
			if not actor.enemy:
				actor.sp -= int(skill.sp_cost)
			if skill.get("technique") == "skyline" and event.get("awakened", false):
				actor.route += 1
			_cast(actor, skill, target, boost, effects)
			if actor.advanced(40) and skill.get("rank") == 5:
				_recover(actor, GameConstants.HEAL_SP, 1, effects)
		GameConstants.BattleAction.ITEM:
			var effect: Dictionary = _items[id].battle_effect
			_inventory[id] -= 1
			var amount: int = _units[target].restore(effect.type, int(effect.value))
			effects.append({"target": target, effect.type: amount})
			_restore_percent(_units[target], actor.bonus(GameConstants.TALENT_APRON), effects)
		GameConstants.BattleAction.ESCAPE:
			if _rng.randf() < escape_chance():
				outcome = GameConstants.BattleOutcome.ESCAPED
	if actor.enemy and actor.burn_ticks > 0 and actor.hp > 0:
		actor.burn_ticks -= 1
		effects.append(_hit(actor, actor.burn, false, false))
	if not actor.enemy and (action == GameConstants.BattleAction.ATTACK or skill.get("hits", 0) > 0):
		actor.path = false
		actor.route = 0
	var successor: int = -1
	for hit: Dictionary in effects.duplicate():
		if hit.has("legacy"):
			successor = hit.legacy
		if hit.get("can_mark", false) and not event.has("mark"):
			event["mark"] = hit.target
		if hit.get("break", false):
			actor.record("break")
			_restore_percent(actor, actor.talent(GameConstants.TALENT_TRAIL), effects)
			if actor.affix("pursuit") and not actor.triggers.has("pursuit"):
				actor.triggers["pursuit"] = true
				_recover(actor, GameConstants.HEAL_SP, 2, effects)
			if actor.on_break(round_number, _rules):
				event["resonance"] = true
	for foe: BattleUnit in _living(true):
		if foe.marked_by == actor.slot:
			foe.marked_by = -1
		if event.get("mark", -1) == foe.slot:
			foe.marked_by = actor.slot
	if successor >= 0 and not event.has("mark"):
		for foe: BattleUnit in _living(true):
			if foe.shield > 0:
				foe.marked_by = successor
				event["mark"] = foe.slot
				break
	_advance(effects)
	event["outcome"] = outcome
	return event


func _cast(actor: BattleUnit, skill: Dictionary, target: int, boost: int, effects: Array[Dictionary]) -> void:
	var kind: String = skill.get("technique", "")
	if actor.enemy:
		for ally: BattleUnit in (_living(false) if skill.target == GameConstants.TARGET_ALL_ALLIES else [_units[target]]):
			if actor.hp > 0:
				_hostile(actor, ally, skill, effects)
		return
	var rank: int = skill.get("rank", 1)
	if rank >= 3 and skill.hits == 0:
		var recipient: BattleUnit = _units[target] if skill.target == GameConstants.TARGET_SINGLE_ALLY else actor
		_recover(recipient, GameConstants.HEAL_HP, 8, effects)
		if rank == 5:
			if skill.alternate:
				_recover(recipient, GameConstants.HEAL_SP, 2, effects)
			else:
				recipient.barrier = maxi(recipient.barrier, 15)
	if skill.get("reveal_weakness", false):
		actor.record("survey")
		_reveal(actor, _units[target], effects)
	elif skill.has("heal_hp"):
		_cook(actor, skill, target, boost, effects)
	elif skill.hits == 0:
		_support(actor, kind, target, effects)
	else:
		var focus: BattleUnit = null
		for foe: BattleUnit in _living(true):
			if skill.target == GameConstants.TARGET_SINGLE_ENEMY and foe.slot != target:
				continue
			_strike(actor, foe, skill, boost, effects)
			if foe.hp == 0:
				continue
			if kind == "skyline" and foe.shield > 0 and (focus == null or foe.shield < focus.shield):
				focus = foe
			if kind == "redirect":
				_reveal(actor, foe, effects)
			if kind == "delay" and foe.slot in _order:
				if _order.back() != foe.slot and not foe.broken_until:
					actor.record("delay")
				_order.erase(foe.slot)
				_order.append(foe.slot)
			if kind == "bash" and actor.heat > 0:
				actor.record("ignite")
				foe.burn_ticks = actor.heat
				foe.burn = maxi(1, floori(float(actor.stats.atk) * 0.4))
		if kind == "skyline":
			actor.record("skyline")
			if actor.affix("echo_arrow"):
				for ally: BattleUnit in _living(false):
					if ally != actor:
						ally.follow_up = true
						effects.append({"target": ally.slot, "status": "追击"})
		if focus != null:
			for hit: Dictionary in effects:
				if hit.target == focus.slot and hit.has("damage"):
					hit["can_mark"] = true
					break
		if kind in ["bash", "flare"]:
			actor.heat = int(actor.advanced(50) and actor.heat > 0)
		if skill.has("self_heal"):
			_recover(actor, GameConstants.HEAL_HP, int(skill.self_heal), effects)


func _reveal(actor: BattleUnit, foe: BattleUnit, effects: Array[Dictionary]) -> void:
	for tag: String in foe.data.weaknesses:
		if tag not in actor.discoveries:
			actor.discoveries.append(tag)
	_known[foe.data.id] = foe.data.weaknesses.duplicate()
	effects.append({"target": foe.slot, "revealed": foe.data.weaknesses.duplicate(), "can_mark": actor.data.get("trait") == GameConstants.TRAIT_MARK and foe.shield > 0})
	_recover(actor, GameConstants.HEAL_SP, actor.bonus(GameConstants.TALENT_FOCUS), effects)


func _support(actor: BattleUnit, kind: String, target: int, effects: Array[Dictionary]) -> void:
	var ally: BattleUnit = actor if target < 0 else _units[target]
	var label: String = ""
	match kind:
		"promise":
			ally.promise = true
			label = "守约"
		"path":
			ally.path = true
			label = "借道"
		"cover":
			actor.record("cover")
			actor.cover = target
			label = "代挡"
		"counter":
			actor.counter = true
			label = "反击"
		"bulwark":
			actor.bulwark = true
			label = "坚守"
		"route":
			for member: BattleUnit in _living(false):
				member.route = 2 if actor.awakened() else 1
				effects.append({"target": member.slot, "status": "归途"})
			return
	if kind == "bulwark":
		_awaken_guard(actor)
	effects.append({"target": ally.slot, "status": label})


func _awaken_guard(actor: BattleUnit) -> void:
	if actor.awakened():
		for member: BattleUnit in _living(false):
			member.barrier = maxi(member.barrier, floori(float(member.stats.max_hp) * 0.15))


func _cook(actor: BattleUnit, skill: Dictionary, target: int, boost: int, effects: Array[Dictionary]) -> void:
	var kind: String = skill.get("technique", "")
	var healing: int = floori(float(skill.heal_hp) * float(_rules.heal_boost[boost]))
	if kind in ["meal", "share"]:
		healing += actor.talent(GameConstants.TALENT_SIMMER) + actor.affix("broth")
	if kind == "meal":
		healing += actor.heat * 8
		actor.heat = int(actor.advanced(50) and actor.heat > 0)
	if kind == "soup":
		actor.record("soup")
		_units[target].soup = healing
		_units[target].soup_turns = 3
		effects.append({"target": target, "status": "回春"})
		return
	var second: BattleUnit = null
	if kind == "share":
		for ally: BattleUnit in _living(false):
			if ally.slot != target and (second == null or ally.hp * second.stats.max_hp < second.hp * ally.stats.max_hp):
				second = ally
	if kind == "banquet":
		_awaken_guard(actor)
	for ally: BattleUnit in _living(false):
		if kind == "share" and ally.slot != target and ally != second:
			continue
		if kind == "banquet":
			ally.banquet_until = round_number + 1
		var restored: int = ally.restore(GameConstants.HEAL_HP, healing if ally != second else healing >> 1)
		effects.append({"target": ally.slot, GameConstants.HEAL_HP: restored})
		if kind == "meal" and healing > restored:
			actor.record("overflow")
			if actor.affix("supper"):
				var cap: int = floori(float(ally.stats.max_hp) * 0.15)
				ally.barrier = maxi(ally.barrier, mini(cap, (healing - restored) >> 1))
		if ally != actor and restored > 0:
			_restore_percent(actor, actor.bonus(GameConstants.TALENT_EXTRA, round_number), effects)


func _hostile(actor: BattleUnit, target: BattleUnit, skill: Dictionary, effects: Array[Dictionary]) -> void:
	var victim: BattleUnit = target
	var mitigation: float = 1.0
	if skill.target == GameConstants.TARGET_SINGLE_ALLY:
		for guard: BattleUnit in _living(false):
			if guard != target and (guard.bulwark or guard.cover == target.slot):
				victim = guard
				if guard.cover == target.slot:
					guard.cover = -1
				guard.guards += 1
				mitigation = 0.5 if guard.affix("refuge") else 0.65
				break
	elif target.banquet_until >= round_number:
		mitigation = 0.7
		target.banquet_until = 0
	if victim.bulwark:
		mitigation = 0.4
	if victim.affix("plate") and victim.triggers.get("plate") != round_number:
		mitigation *= 1.0 - victim.affix("plate") / 100.0
		victim.triggers["plate"] = round_number
	_strike(actor, victim, skill, 0, effects, mitigation)
	victim.add_heat(1, round_number)
	if victim != target:
		victim.add_heat(victim.affix("hearth"), round_number)
		if victim.affix("hive"):
			_restore_percent(target, 10, effects)
		_restore_percent(victim, victim.talent(GameConstants.TALENT_RESCUE), effects)
	if victim.counter and victim.hp > 0:
		victim.counter = false
		effects.append(_hit(actor, maxi(1, int(victim.stats.atk) * 2 - int(actor.stats.def)), false, false))


func _restore_percent(unit_ref: BattleUnit, percent: int, effects: Array[Dictionary]) -> void:
	_recover(unit_ref, GameConstants.HEAL_HP, floori(float(unit_ref.stats.max_hp) * percent / 100.0), effects)


func _recover(unit_ref: BattleUnit, kind: String, amount: int, effects: Array[Dictionary]) -> void:
	if unit_ref.hp > 0 and amount > 0:
		var gained: int = unit_ref.restore(kind, amount)
		if gained > 0:
			effects.append({"target": unit_ref.slot, kind: gained})


func _known_match(victim: BattleUnit, tags: Array, known: Dictionary) -> bool:
	for tag: String in tags:
		if tag in known.get(victim.data.id, []):
			return true
	return false


func _after_strike(actor: BattleUnit, victim: BattleUnit, hit: Dictionary, effects: Array[Dictionary]) -> void:
	if victim.marked_by < 0:
		return
	var owner: BattleUnit = _units[victim.marked_by]
	if victim.hp == 0:
		if owner.affix("legacy") and owner.hp > 0:
			hit["legacy"] = owner.slot
		var amount: int = owner.bonus(GameConstants.TALENT_INK)
		if amount > 0:
			var lowest: BattleUnit = actor
			for ally: BattleUnit in _living(false):
				if ally.sp * lowest.stats.max_sp < lowest.sp * ally.stats.max_sp:
					lowest = ally
			_recover(lowest, GameConstants.HEAL_SP, amount, effects)
	var rivet: bool = _rivet_ready(actor)
	if actor != owner and (hit.weak or rivet):
		_recover(actor, GameConstants.HEAL_SP, owner.affix("chime"), effects)
		if not hit.weak:
			actor.triggers["rivet"] = round_number
		if victim.shield > 0:
			_shave(victim, hit, 1)
			_restore_percent(owner, owner.bonus(GameConstants.TALENT_CO_DRAW, round_number), effects)
			if owner.advanced(50):
				owner.bp = mini(int(_rules.bp_cap), owner.bp + 1)
		victim.marked_by = -1
	if victim.hp == 0 or victim.shield == 0:
		victim.marked_by = -1


func _discover(victim: BattleUnit, tags: Array) -> bool:
	if not victim.enemy:
		return false
	var weak: bool = false
	for tag: String in tags:
		if tag in victim.data.weaknesses:
			weak = true
			var known: Array = _known.get_or_add(victim.data.id, [])
			if tag not in known:
				known.append(tag)
	return weak


func _strike(actor: BattleUnit, victim: BattleUnit, skill: Dictionary, boost: int, effects: Array[Dictionary], mitigation: float = 1.0) -> void:
	var basic: bool = skill.is_empty()
	var tags: Array = [actor.data.weapon_type] if basic else [skill.weapon_type, skill.element]
	var mark: bool = not basic and actor.data.get("trait") == GameConstants.TRAIT_MARK and _known_match(victim, tags, _known)
	var kind: String = skill.get("technique", "")
	var weak: bool = _discover(victim, tags)
	var follow: bool = actor.follow_up
	actor.follow_up = false
	if victim.enemy:
		if victim.broken_until > 0:
			actor.record("broken_hit")
			if actor.affix("patience") and not actor.triggers.has("patience"):
				actor.triggers["patience"] = true
				actor.bp = mini(int(_rules.bp_cap), actor.bp + 1)
		if victim.marked_by >= 0 and skill.get("id") == GameConstants.GALE_SHOT:
			actor.record("marked_gale")
			follow = follow or actor.affix("messenger") > 0
		for tag: String in tags:
			if tag in victim.data.weaknesses and tag not in actor.discoveries:
				actor.discoveries.append(tag)
		if actor.path and not _known.get(victim.data.id, []).is_empty():
			weak = true
		if actor.advanced(25) and weak and not basic and actor.data.get("trait") == GameConstants.TRAIT_MARK:
			mark = true
		if kind == "skyline":
			mark = false
	var base: float = maxf(0.0, float(actor.stats.atk) * float(_rules.attack_factor)
		- float(victim.stats.def) * float(_rules.defense_factor))
	var power: float = 1.0 if basic else float(skill.power) * float(_rules.damage_boost[boost])
	var hits: int = 1 + boost if basic else int(skill.hits)
	var divisor: int = 1 if basic else hits
	var critical: bool = not _fixed and _rng.randf() < float(_rules.critical_chance)
	var variance: float = float(_rules.variance)
	var roll: float = 1.0 if _fixed else _rng.randf_range(1.0 - variance, 1.0 + variance)
	var rank: int = skill.get("rank", 1)
	var bonus: float = actor.affix("opening") / 100.0 if round_number == 1 else 0.0
	if "bow" in tags:
		bonus += float(actor.bonus(GameConstants.TALENT_DRAW, round_number)) / 100.0
	if kind == "ambush" and victim.slot in _order:
		bonus += 0.4
	if kind == "flare":
		bonus += actor.heat * 0.2
	if rank == 5 and skill.alternate and victim.broken_until > 0:
		hits += 1
	var damage: float = base * power * roll * mitigation * (1.0 - victim.talent(GameConstants.TALENT_WALL) / 100.0)
	if weak:
		damage *= float(_rules.weakness_multiplier)
	if victim.defending:
		damage *= float(_rules.defend_multiplier)
	if critical:
		damage *= float(_rules.critical_multiplier)
	for _hit_index: int in range(hits):
		var multiplier: float = float(_rules.break_multiplier) if victim.broken_until > 0 else 1.0
		var extra: float = bonus
		if hits > 1 and _hit_index == hits - 1:
			extra += actor.affix("volley") / 100.0
		if victim.broken_until > 0:
			extra += actor.affix("pierce") / 100.0
		if _hit_index == hits - 1 and rank >= 3 and weak:
			extra += 0.1
		var scale: float = 1.0 + minf(extra, 0.45)
		if not basic and _hit_index == divisor:
			scale = 0.35
		if _hit_index > 0 and victim.affix("vent"):
			scale *= 1.0 - victim.affix("vent") / 100.0
		var amount: int = maxi(1, floori(damage * multiplier * scale / divisor))
		var hit: Dictionary = _hit(victim, amount, weak, critical)
		if _hit_index == 0:
			var shave: int = actor.route
			if _armor_mastery(skill, weak):
				shave += 1
			_shave(victim, hit, shave)
		effects.append(hit)
		_after_strike(actor, victim, hit, effects)
		if victim.hp == 0:
			break
		if mark and victim.shield > 0 and _hit_index == hits - 1:
			hit["can_mark"] = true
	if follow and victim.hp > 0:
		var arrow: Dictionary = _hit(victim, maxi(1, floori(base * 0.5)), false, false)
		arrow["status"] = "追击"
		effects.append(arrow)
	if weak and _known_match(victim, tags, _starting_weaknesses):
		_recover(actor, GameConstants.HEAL_SP, actor.bonus(GameConstants.TALENT_FAMILIAR), effects)


func _shave(victim: BattleUnit, hit: Dictionary, points: int) -> void:
	if points <= 0 or victim.shield <= 0:
		return
	victim.shield = maxi(0, victim.shield - points)
	hit.shield = victim.shield
	if victim.shield == 0:
		victim.broken_until = round_number + 1
		hit["break"] = true


func _hit(victim: BattleUnit, amount: int, weak: bool, critical: bool) -> Dictionary:
	var absorbed: int = mini(victim.barrier, amount)
	victim.barrier -= absorbed
	var damage: int = mini(amount - absorbed, victim.hp)
	if damage == victim.hp and victim.promise:
		victim.promise = false
		damage -= 1
	victim.hp -= damage
	var hit: Dictionary = {
		"target": victim.slot, "damage": damage, "weak": weak, "critical": critical,
		"break": false, "shield": victim.shield, "hp": victim.hp,
	}
	if weak:
		_shave(victim, hit, 1)
	return hit


func _advance(effects: Array[Dictionary]) -> void:
	_order.pop_front()
	if _living(false).is_empty():
		outcome = GameConstants.BattleOutcome.DEFEAT
	elif _living(true).is_empty():
		outcome = GameConstants.BattleOutcome.VICTORY
		_roll_rewards()
	if outcome != GameConstants.BattleOutcome.ACTIVE:
		_order.clear()
		return
	for i: int in range(_order.size() - 1, -1, -1):
		if not _units[_order[i]].available(round_number):
			_order.remove_at(i)
	if _order.is_empty():
		round_number += 1
		for actor: BattleUnit in _units:
			actor.begin_round(round_number, _rules)
			if actor.soup_turns > 0 and actor.hp > 0:
				actor.soup_turns -= 1
				_recover(actor, GameConstants.HEAL_HP, actor.soup, effects)
		_order = _initiative(round_number)


func _roll_rewards() -> void:
	for foe: BattleUnit in _units:
		if not foe.enemy:
			continue
		_rewards.exp += int(foe.data.exp_reward)
		_rewards.gold += int(foe.data.gold_reward)
		for drop: Dictionary in foe.data.drops:
			if float(drop.chance) >= 1.0 or _rng.randf() < float(drop.chance):
				_rewards.drops[drop.id] = int(_rewards.drops.get(drop.id, 0)) + 1

	if _gear_drop.is_empty():
		return
	var loot: Dictionary = _rules.field_loot
	_rewards.drops[loot.material] = int(_rewards.drops.get(loot.material, 0)) + 1
	if _rng.randf() >= float(loot.chance):
		return
	var roll: int = _rng.randi_range(1, 100)
	for tier: int in loot.grades.size():
		roll -= int(loot.grades[tier].weight)
		if roll > 0:
			continue
		var owned: bool = int(_inventory.get(_gear_drop, 0)) > 0
		if owned:
			_rewards.drops[loot.material] += int(loot.salvage)
		else:
			_rewards.drops[_gear_drop] = 1
		_rewards["gear"] = {"id": _gear_drop, "tier": tier, "owned": owned,
			"upgrade": owned and tier > int(_grades.get(_gear_drop, 0))}
		break


func _average_speed(enemy: bool) -> float:
	var actors: Array[BattleUnit] = _living(enemy)
	var total: float = 0.0
	for actor: BattleUnit in actors:
		total += float(actor.speed())
	return total / actors.size()


func escape_chance() -> float:
	if not _can_escape or outcome != GameConstants.BattleOutcome.ACTIVE:
		return 0.0
	var delta: float = _average_speed(false) - _average_speed(true)
	return clampf(float(_rules.escape_base) + delta * float(_rules.escape_speed_factor),
		float(_rules.escape_min), float(_rules.escape_max))
