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
			scores[actor.slot] = float(actor.stats.spd) * (1.0 + ties.randf_range(-jitter, jitter))
	order.sort_custom(func(a: int, b: int) -> bool:
		if (_units[a].priority_round == turn) != (_units[b].priority_round == turn):
			return _units[a].priority_round == turn
		if _units[a].defending != _units[b].defending:
			return _units[a].defending
		if _units[a].stats.spd != _units[b].stats.spd:
			return _units[a].stats.spd > _units[b].stats.spd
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
	if bool(skill.get("reveal_weakness", false)):
		return boost == 0 and _valid_target(target, true)
	if int(skill.get("heal_hp", 0)) > 0:
		return skill.target == GameConstants.TARGET_ALL_ALLIES
	if int(skill.hits) <= 0:
		return false
	return skill.target == GameConstants.TARGET_ALL_ENEMIES or (
		skill.target == GameConstants.TARGET_SINGLE_ENEMY and _valid_target(target, true)
	)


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
	match action:
		GameConstants.BattleAction.ATTACK:
			_strike(actor, _units[target], {}, boost, effects)
		GameConstants.BattleAction.SKILL:
			if not actor.enemy:
				actor.sp -= int(skill.sp_cost)
			_cast(actor, skill, target, boost, effects)
		GameConstants.BattleAction.ITEM:
			var effect: Dictionary = _items[id].battle_effect
			_inventory[id] -= 1
			var amount: int = _units[target].restore(effect.type, int(effect.value))
			effects.append({"target": target, effect.type: amount})
			_restore_percent(_units[target], actor.bonus(GameConstants.TALENT_APRON), effects)
		GameConstants.BattleAction.ESCAPE:
			if _rng.randf() < escape_chance():
				outcome = GameConstants.BattleOutcome.ESCAPED
	for hit: Dictionary in effects:
		if hit.get("can_mark", false) and not event.has("mark"):
			event["mark"] = hit.target
		if hit.get("break", false) and actor.on_break(round_number, _rules):
			event["resonance"] = true
	for foe: BattleUnit in _living(true):
		if foe.marked_by == actor.slot:
			foe.marked_by = -1
		if event.get("mark", -1) == foe.slot:
			foe.marked_by = actor.slot
	_advance()
	event["outcome"] = outcome
	return event


func _cast(actor: BattleUnit, skill: Dictionary, target: int, boost: int, effects: Array[Dictionary]) -> void:
	if bool(skill.get("reveal_weakness", false)):
		var foe: BattleUnit = _units[target]
		_known[foe.data.id] = foe.data.weaknesses.duplicate()
		effects.append({"target": target, "revealed": foe.data.weaknesses.duplicate(), "can_mark": actor.data.get("trait") == GameConstants.TRAIT_MARK and foe.shield > 0})
		return
	if skill.has("heal_hp"):
		var healing: int = floori(float(skill.heal_hp) * float(_rules.heal_boost[boost]))
		for ally: BattleUnit in _living(false):
			var restored: int = ally.restore(GameConstants.HEAL_HP, healing)
			effects.append({"target": ally.slot, GameConstants.HEAL_HP: restored})
			if ally != actor and restored > 0:
				_restore_percent(actor, actor.bonus(GameConstants.TALENT_EXTRA, round_number), effects)
		return
	if skill.target in [GameConstants.TARGET_ALL_ALLIES, GameConstants.TARGET_ALL_ENEMIES]:
		for victim: BattleUnit in _living(not actor.enemy):
			_strike(actor, victim, skill, boost, effects)
	else:
		_strike(actor, _units[target], skill, boost, effects)
	if skill.has("self_heal"):
		_recover(actor, GameConstants.HEAL_HP, int(skill.self_heal), effects)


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
		var amount: int = owner.bonus(GameConstants.TALENT_INK)
		if amount > 0:
			var lowest: BattleUnit = actor
			for ally: BattleUnit in _living(false):
				if ally.sp * lowest.stats.max_sp < lowest.sp * ally.stats.max_sp:
					lowest = ally
			_recover(lowest, GameConstants.HEAL_SP, amount, effects)
	if actor != owner and hit.weak:
		if victim.shield > 0:
			victim.shield -= 1
			hit.shield = victim.shield
			if victim.shield == 0:
				victim.broken_until = round_number + 1
				hit["break"] = true
			_restore_percent(owner, owner.bonus(GameConstants.TALENT_CO_DRAW, round_number), effects)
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


func _strike(actor: BattleUnit, victim: BattleUnit, skill: Dictionary, boost: int, effects: Array[Dictionary]) -> void:
	var basic: bool = skill.is_empty()
	var tags: Array = [actor.data.weapon_type] if basic else [skill.weapon_type, skill.element]
	var mark: bool = not basic and actor.data.get("trait") == GameConstants.TRAIT_MARK and _known_match(victim, tags, _known)
	var weak: bool = _discover(victim, tags)
	var base: float = maxf(0.0, float(actor.stats.atk) * float(_rules.attack_factor)
		- float(victim.stats.def) * float(_rules.defense_factor))
	var power: float = 1.0 if basic else float(skill.power) * float(_rules.damage_boost[boost])
	var hits: int = 1 + boost if basic else int(skill.hits)
	var divisor: int = 1 if basic else hits
	var critical: bool = not _fixed and _rng.randf() < float(_rules.critical_chance)
	var variance: float = float(_rules.variance)
	var roll: float = 1.0 if _fixed else _rng.randf_range(1.0 - variance, 1.0 + variance)
	var damage: float = base * power * roll
	if weak:
		damage *= float(_rules.weakness_multiplier)
	if victim.defending:
		damage *= float(_rules.defend_multiplier)
	if critical:
		damage *= float(_rules.critical_multiplier)
	for _hit_index: int in range(hits):
		var multiplier: float = float(_rules.break_multiplier) if victim.broken_until > 0 else 1.0
		var amount: int = maxi(1, floori(damage * multiplier / divisor))
		var hit: Dictionary = _hit(victim, amount, weak, critical)
		effects.append(hit)
		_after_strike(actor, victim, hit, effects)
		if victim.hp == 0:
			break
		if mark and victim.shield > 0 and _hit_index == hits - 1:
			hit["can_mark"] = true
	if weak and _known_match(victim, tags, _starting_weaknesses):
		_recover(actor, GameConstants.HEAL_SP, actor.bonus(GameConstants.TALENT_FAMILIAR), effects)


func _hit(victim: BattleUnit, amount: int, weak: bool, critical: bool) -> Dictionary:
	var damage: int = mini(amount, victim.hp)
	victim.hp -= damage
	var broken: bool = false
	if weak and victim.shield > 0:
		victim.shield -= 1
		if victim.shield == 0:
			victim.broken_until = round_number + 1
			broken = true
	return {
		"target": victim.slot, "damage": damage, "weak": weak, "critical": critical,
		"break": broken, "shield": victim.shield, "hp": victim.hp,
	}


func _advance() -> void:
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
		total += float(actor.stats.spd)
	return total / actors.size()


func escape_chance() -> float:
	if not _can_escape or outcome != GameConstants.BattleOutcome.ACTIVE:
		return 0.0
	var delta: float = _average_speed(false) - _average_speed(true)
	return clampf(float(_rules.escape_base) + delta * float(_rules.escape_speed_factor),
		float(_rules.escape_min), float(_rules.escape_max))
