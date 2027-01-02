class_name BattleEngine
extends RefCounted

var round_number: int = 1
var outcome: GameConstants.BattleOutcome = GameConstants.BattleOutcome.ACTIVE

var _gear_drop: String
var _gear_misses: int
var _grades: Dictionary
var _encounter_id: String
var _rules: Dictionary
var _skills: Dictionary
var _partners: BattlePartners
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
	_gear_misses = setup.get("gear_misses", 0)
	_grades = setup.get("grades", {})
	_rules = setup.rules
	_skills = setup.skills
	_items = setup.items
	_partners = BattlePartners.new(_units, _items, _skills, _rules)
	_inventory = setup.get("inventory", {})
	_known = setup.get("known_weaknesses", {})
	_starting_weaknesses = _known.duplicate(true)
	_can_escape = setup.can_escape
	_rng.seed = battle_seed
	_fixed = fixed_damage
	for hero: Dictionary in setup.heroes:
		var unit_ref := BattleUnit.new(_units.size(), hero, false, int(_rules.bp_initial))
		unit_ref.combat = HeroGrowth.combat_stats(unit_ref.stats, hero.get("specialties", {}), _rules, hero.get("meal_crit", 0))
		_units.append(unit_ref)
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
		for tag: String in foe.active_weaknesses:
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
	var skill: Dictionary = _skills.get(id, {}).duplicate(true)
	if current_actor() >= 0 and not skill.is_empty() and not _units[current_actor()].enemy:
		_partners.describe(_units[current_actor()], skill, _inventory)
	return skill


func current_actor() -> int:
	return _order.front() if not _order.is_empty() else -1


func turn_order() -> Array[int]:
	return _order.duplicate()


func next_order() -> Array[int]:
	if outcome != GameConstants.BattleOutcome.ACTIVE:
		return []
	return _initiative(round_number + 1)


func _exported_known() -> Dictionary:
	if outcome == GameConstants.BattleOutcome.ACTIVE:
		return _known.duplicate(true)
	var cleaned: Dictionary = {}
	var base_by_id: Dictionary = {}
	for actor: BattleUnit in _units:
		if actor.enemy:
			base_by_id[actor.data.id] = actor.data.weaknesses
	for key: String in _known:
		if not base_by_id.has(key):
			cleaned[key] = _known[key].duplicate()
			continue
		var kept: Array = []
		for tag: String in _known[key]:
			if tag in base_by_id[key]:
				kept.append(tag)
		if not kept.is_empty():
			cleaned[key] = kept
	return cleaned


func result() -> Dictionary:
	var units: Array[Dictionary] = []
	for actor: BattleUnit in _units:
		units.append(actor.snapshot())
	return {
		"encounter_id": _encounter_id, "units": units,
		"outcome": outcome, "round": round_number, "rewards": _rewards.duplicate(true),
		"inventory": _inventory.duplicate(true), "reserved": _partners.reserved() if outcome == GameConstants.BattleOutcome.ACTIVE else "", "known_weaknesses": _exported_known(),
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


func act(action: GameConstants.BattleAction, target: int = -1, id: String = "", boost: int = 0, supply: String = "") -> Dictionary:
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
			skill = skill_info(id)
			if skill.has("supplies") and not skill.supplies.is_empty():
				skill["supply"] = supply if supply else skill.supplies.front()
				if skill.supply not in skill.supplies:
					return {}
			if not _valid_skill(actor, skill, target, boost):
				return {}
		GameConstants.BattleAction.ITEM:
			if not _valid_item(id, target, boost):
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


func _valid_item(id: String, target: int, boost: int) -> bool:
	return boost == 0 and _valid_target(target, false) and int(_inventory.get(id, 0)) > int(_partners.reserved() == id) and _items.get(id, {}).get("battle_effect") is Dictionary


func _valid_skill(actor: BattleUnit, skill: Dictionary, target: int, boost: int) -> bool:
	if skill.has("unavailable") or target in skill.get("denied", []):
		return false
	if skill.is_empty() or skill.id not in actor.data.skills or int(skill.sp_cost) > actor.sp:
		return false
	if skill.has("line"):
		if actor.ex_used or boost != GameConstants.EX_BP:
			return false
	elif skill.hits == 0 and not skill.has("heal_hp") and skill.get("technique") != "captain_shanty" and boost != 0:
		return false
	if skill.target == GameConstants.TARGET_SINGLE_ALLY:
		return _valid_target(target, false) and (skill.get("technique") != "cover" or actor.slot != target)
	if skill.target == GameConstants.TARGET_SINGLE_ENEMY:
		return _valid_target(target, true)
	if skill.target == GameConstants.TARGET_ALL_ALLIES:
		return skill.has("heal_hp") or skill.get("technique") in ["counter", "route", "bulwark", "handrail", "express", "captain_shanty"]
	return skill.target == GameConstants.TARGET_ALL_ENEMIES and skill.hits > 0


func _rivet_ready(actor: BattleUnit) -> bool:
	return actor.affix("rivet") > 0 and actor.triggers.get("rivet") != round_number


func _armor_mastery(skill: Dictionary, weak: bool) -> bool:
	return weak and skill.get("rank", 1) == 5 and not skill.get("alternate", false)


func _supporter(recipient: BattleUnit, kind: String) -> BattleUnit:
	for foe: BattleUnit in _units:
		if not foe.enemy or foe == recipient or not foe.available(round_number):
			continue
		if foe.data.get("assist", {}).get("type") != kind:
			continue
		if kind != GameConstants.FOE_GUARD or foe.triggers.get(kind) != round_number:
			return foe
	return null


func _mend_companion(actor: BattleUnit, effects: Array[Dictionary]) -> void:
	if actor.hp <= 0 or actor.data.get("assist", {}).get("type") != GameConstants.FOE_MEND:
		return
	var wounded: BattleUnit = null
	var missing: int = 0
	for foe: BattleUnit in _living(true):
		var loss: int = int(foe.stats.max_hp) - foe.hp
		if foe != actor and loss > missing:
			missing = loss
			wounded = foe
	if wounded != null:
		_recover(wounded, GameConstants.HEAL_HP, int(actor.data.assist.value), effects)


func _attack_tags(actor: BattleUnit, skill: Dictionary) -> Array:
	if not skill.is_empty():
		if skill.get("technique") == "polar_stars":
			return [skill.weapon_type, "ice", "lightning"]
		return [skill.weapon_type, skill.element]
	var tags: Array = [actor.data.weapon_type]
	var element: String = actor.data.get("basic_element", "")
	if element:
		tags.append(element)
	return tags


func shield_preview(slot: int, id: String = "", boost: int = 0) -> Dictionary:
	if current_actor() < 0 or not _valid_target(slot, true):
		return {}
	var actor: BattleUnit = _units[current_actor()]
	if actor.enemy or boost < 0 or boost > actor.bp or boost >= _rules.damage_boost.size():
		return {}
	var skill: Dictionary = skill_info(id)
	if id and (id not in actor.data.skills or skill.get("hits", 0) <= 0):
		return {}
	var victim: BattleUnit = _units[slot]
	if skill.is_empty() or skill.target == GameConstants.TARGET_SINGLE_ENEMY:
		var guard: BattleUnit = _supporter(victim, GameConstants.FOE_GUARD)
		if guard != null:
			victim = guard
	var tags: Array = _attack_tags(actor, skill)
	var weak: bool = _known_match(victim, tags, _known)
	var path: bool = actor.path and not _known.get(victim.data.id, []).is_empty() and not weak
	weak = weak or path
	var marked: bool = victim.marked_by >= 0 and victim.marked_by != actor.slot
	var rivet: bool = marked and not weak and _rivet_ready(actor)
	var mastery: bool = _armor_mastery(skill, weak)
	var points: int = actor.route + int(actor.charged) + int(mastery) + int(marked and (weak or rivet))
	if skill.get("technique") == "polar_stars":
		for element_tag: String in ["ice", "lightning"]:
			if _known_match(victim, [skill.weapon_type, element_tag], _known) or path:
				points += 1
	elif weak:
		points += int(skill.get("hits", 1 + boost))
	if skill.get("technique") == "skyline" and actor.awakened():
		points += 1
	var forecast: Dictionary = {"points": mini(points, victim.shield), "mastery": mastery, "path": path,
		"route": actor.route, "charged": actor.charged, "rivet": rivet, "mark": marked and weak}
	if victim.slot != slot:
		forecast["guard"] = victim.slot
	return forecast


func _recovery_copy(unit_ref: BattleUnit) -> BattleUnit:
	var copy := BattleUnit.new(unit_ref.slot, unit_ref.data.duplicate(true), false, unit_ref.bp)
	copy.hp = unit_ref.hp
	copy.sp = unit_ref.sp
	copy.heat = unit_ref.heat
	copy.barrier = unit_ref.barrier
	copy.guards = unit_ref.guards
	copy.discoveries = unit_ref.discoveries.duplicate()
	copy.triggers = unit_ref.triggers.duplicate()
	return copy


func recovery_preview(id: String, target: int, boost: int = 0) -> Dictionary:
	if current_actor() < 0:
		return {}
	var actor: BattleUnit = _units[current_actor()]
	if actor.enemy or boost < 0 or boost > actor.bp or boost >= _rules.heal_boost.size():
		return {}
	var skill: Dictionary = skill_info(id)
	var item: bool = skill.is_empty()
	if item and not _valid_item(id, target, boost):
		return {}
	if not item and (not skill.has("heal_hp") or not _valid_skill(actor, skill, target, boost)):
		return {}
	var party: Array[BattleUnit] = []
	var caster: BattleUnit = null
	var recipient: BattleUnit = null
	for ally: BattleUnit in _living(false):
		var copy: BattleUnit = _recovery_copy(ally)
		party.append(copy)
		if ally == actor:
			caster = copy
		if ally.slot == target:
			recipient = copy
	var effects: Array[Dictionary] = []
	if item:
		_use_item(caster, recipient, _items[id].battle_effect, effects)
	else:
		if skill.target == GameConstants.TARGET_ALL_ALLIES:
			recipient = caster
		caster.sp -= int(skill.sp_cost)
		_support_rank(recipient, skill, effects)
		_cook(caster, skill, recipient, party, 0 if skill.has("line") else boost, effects)
	var gains: Dictionary = {}
	for member: BattleUnit in party:
		if member != recipient and (item or skill.get("technique") == "soup"):
			continue
		var before: BattleUnit = _units[member.slot]
		gains[member.slot] = {"hp": member.hp - before.hp, "barrier": member.barrier - before.barrier}
		if item:
			gains[member.slot]["sp"] = member.sp - before.sp
	return {"gains": gains, "heat": caster.heat, "soup": recipient.soup, "turns": recipient.soup_turns}


func enemy_intent(slot: int) -> String:
	if slot not in _order or not _units[slot].enemy or _units[slot].asleep:
		return ""
	var actor: BattleUnit = _units[slot]
	if not actor.charging_skill.is_empty():
		return actor.charging_skill
	var choices: Array = actor.data.skills
	return choices[actor.actions_taken % choices.size()]


func _should_charge(actor: BattleUnit) -> bool:
	var mech: Dictionary = actor.data.get("boss_mechanics", {})
	var interval: int = int(mech.get("charge_interval", 0))
	var charge_id: String = String(mech.get("charge_skill", ""))
	if interval < 2 or charge_id.is_empty() or not actor.charging_skill.is_empty():
		return false
	if actor.data.skills.size() < 2 or actor.actions_taken <= 0:
		return false
	return (actor.actions_taken + 1) % interval == 0


func enemy_step() -> Dictionary:
	var id: String = enemy_intent(current_actor())
	if id.is_empty():
		return {}
	var actor: BattleUnit = _units[current_actor()]
	if _should_charge(actor):
		var mech: Dictionary = actor.data.boss_mechanics
		actor.charging_skill = String(mech.charge_skill)
		actor.actions_taken += 1
		var effects: Array[Dictionary] = [{"target": actor.slot, "status": "蓄力警告！"}]
		var event: Dictionary = {
			"round": round_number, "actor": actor.slot, "action": GameConstants.BattleAction.SKILL,
			"id": actor.charging_skill, "boost": 0, "effects": effects,
			"charging_prep": true, "charge_line": String(mech.get("charge_line", "")),
		}
		if actor.burn_ticks > 0 and actor.hp > 0:
			actor.burn_ticks -= 1
			effects.append(_hit(actor, actor.burn, false, false))
		_advance(effects)
		if outcome == GameConstants.BattleOutcome.ACTIVE:
			_partners.deliver(current_actor(), _inventory, effects, true)
		event["outcome"] = outcome
		return event
	var skill: Dictionary = _skills[id]
	var target: int = -1
	if skill.target == GameConstants.TARGET_SINGLE_ALLY:
		var party: Array[BattleUnit] = _living(false)
		target = _partners.challenge(actor, party[_rng.randi_range(0, party.size() - 1)].slot)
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
		_recover(actor, GameConstants.HEAL_SP, int(actor.combat.focus) + actor.bonus(GameConstants.TALENT_BANKED), effects)
		_restore_percent(actor, actor.talent(GameConstants.TALENT_BALLAST), effects)
		var ward: Dictionary = actor.frost_ward()
		if not ward.is_empty():
			_recover(actor, GameConstants.HEAL_SP, int(ward.sp_gain), effects)
			actor.barrier = maxi(actor.barrier, roundi(float(actor.stats.max_hp) * float(ward.barrier_percent) / 100.0))
			event["resonance"] = true
			event["resonance_name"] = "霜风共鸣"
		var bloom: Dictionary = actor.forest_bloom()
		if not bloom.is_empty():
			_apply_forest_bloom(actor, bloom, event, effects)
	var blaze: Dictionary = actor.blaze_boost(boost) if not actor.enemy and (action == GameConstants.BattleAction.ATTACK or skill.get("hits", 0) > 0) else {}
	var blaze_bonus: float = float(blaze.damage_percent) / 100.0 if not blaze.is_empty() else 0.0
	if skill.has("line"):
		actor.ex_used = true
		actor.bp = mini(int(_rules.bp_cap), actor.bp + actor.affix("echo"))
		event["awakened"] = actor.awakened()
		event["line"] = skill.line
		boost = 0
	if action == GameConstants.BattleAction.ATTACK or (skill.get("hits", 0) > 0 and skill.target == GameConstants.TARGET_SINGLE_ENEMY):
		var guard: BattleUnit = _supporter(_units[target], GameConstants.FOE_GUARD)
		if guard != null:
			guard.triggers[GameConstants.FOE_GUARD] = round_number
			target = guard.slot
			event["guard"] = target
	match action:
		GameConstants.BattleAction.ATTACK:
			_strike(actor, _units[target], {}, boost, effects, 1.0, blaze_bonus)
		GameConstants.BattleAction.SKILL:
			if not actor.enemy:
				actor.sp -= int(skill.sp_cost)
			if skill.get("technique") == "skyline" and event.get("awakened", false):
				actor.route += 1
			_cast(actor, skill, target, boost, effects, blaze_bonus)
			if actor.advanced(40) and skill.get("rank") == 5:
				_recover(actor, GameConstants.HEAL_SP, 1, effects)
		GameConstants.BattleAction.ITEM:
			_inventory[id] -= 1
			_use_item(actor, _units[target], _items[id].battle_effect, effects)
		GameConstants.BattleAction.ESCAPE:
			if _rng.randf() < escape_chance():
				outcome = GameConstants.BattleOutcome.ESCAPED
	_partners.finish(actor, action, skill, target, round_number, _hit, effects)
	if not blaze.is_empty():
		_apply_blaze(actor, blaze, event, effects)
	if not actor.enemy and boost >= 1 and (action == GameConstants.BattleAction.ATTACK or skill.get("hits", 0) > 0):
		var tide_boost: Dictionary = actor.tide_flow()
		if not tide_boost.is_empty():
			_recover(actor, GameConstants.HEAL_SP, int(tide_boost.sp_gain), effects)
			actor.bp = mini(int(_rules.bp_cap), actor.bp + int(tide_boost.bp_gain))
			event["resonance"] = true
			event["resonance_name"] = "潮风共鸣"
	if not actor.enemy and action == GameConstants.BattleAction.SKILL and skill.has("heal_hp"):
		var bloom_heal: Dictionary = actor.forest_bloom()
		if not bloom_heal.is_empty():
			_apply_forest_bloom(actor, bloom_heal, event, effects)
	if actor.enemy and actor.burn_ticks > 0 and actor.hp > 0:
		actor.burn_ticks -= 1
		effects.append(_hit(actor, actor.burn, false, false))
	if not actor.enemy and (action == GameConstants.BattleAction.ATTACK or skill.get("hits", 0) > 0):
		actor.path = false
		actor.route = 0
		actor.charged = false
	var successor: int = -1
	for hit: Dictionary in effects.duplicate():
		if hit.has("legacy"):
			successor = hit.legacy
		if hit.get("can_mark", false) and not event.has("mark"):
			event["mark"] = hit.target
		if hit.get("break", false):
			actor.record("break")
			if hit.get("charge_broken", false):
				effects.append({"target": hit.target, "status": "蓄力打断！"})
				if not actor.enemy:
					actor.bp = mini(int(_rules.bp_cap), actor.bp + 1)
					effects.append({"target": actor.slot, "status": "破招 +1 BP"})
			_restore_percent(actor, actor.talent(GameConstants.TALENT_TRAIL), effects)
			if actor.affix("pursuit") and not actor.triggers.has("pursuit"):
				actor.triggers["pursuit"] = true
				_recover(actor, GameConstants.HEAL_SP, 2, effects)
			if actor.on_break(round_number, _rules):
				event["resonance"] = true
				event["resonance_name"] = "青风共鸣"
			var ward: Dictionary = actor.frost_ward()
			if not ward.is_empty():
				_recover(actor, GameConstants.HEAL_SP, int(ward.sp_gain), effects)
				actor.barrier = maxi(actor.barrier, roundi(float(actor.stats.max_hp) * float(ward.barrier_percent) / 100.0))
				event["resonance"] = true
				event["resonance_name"] = "霜风共鸣"
			var tide: Dictionary = actor.tide_flow()
			if not tide.is_empty():
				_recover(actor, GameConstants.HEAL_SP, int(tide.sp_gain), effects)
				actor.bp = mini(int(_rules.bp_cap), actor.bp + int(tide.bp_gain))
				event["resonance"] = true
				event["resonance_name"] = "潮风共鸣"
			var gale: Dictionary = actor.sand_gale()
			if not gale.is_empty():
				_recover(actor, GameConstants.HEAL_SP, int(gale.sp_gain), effects)
				actor.barrier = maxi(actor.barrier, roundi(float(actor.stats.max_hp) * float(gale.barrier_percent) / 100.0))
				event["resonance"] = true
				event["resonance_name"] = "沙风共鸣"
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
	if not actor.enemy and actor.data.get("keepsake_trait", ""):
		_keepsake(actor, event, skill, target)
	_check_boss_phases(event, effects)
	_advance(effects)
	if outcome == GameConstants.BattleOutcome.ACTIVE:
		_partners.deliver(current_actor(), _inventory, effects, actor.enemy)
	event["outcome"] = outcome
	return event


func _check_boss_phases(event: Dictionary, effects: Array[Dictionary]) -> void:
	for foe: BattleUnit in _living(true):
		var mech: Dictionary = foe.data.get("boss_mechanics", {})
		if mech.is_empty() or foe.boss_phase >= 2 or not mech.has("phase2_hp_ratio"):
			continue
		if foe.hp > floori(float(foe.stats.max_hp) * float(mech.phase2_hp_ratio)):
			continue
		foe.boss_phase = 2
		foe.stats.max_shield = int(foe.stats.max_shield) + int(mech.get("phase2_shield_bonus", 0))
		var shield_hp: int = int(mech.get("phase2_barrier", 0))
		if shield_hp > 0:
			foe.barrier = maxi(foe.barrier, shield_hp)
		effects.append({"target": foe.slot, "status": "二阶段觉醒！"})
		if mech.has("stances"):
			var next_stance: String = foe.shift_stance()
			if not next_stance.is_empty():
				effects.append({"target": foe.slot, "status": "律动·" + next_stance})
		var callout: String = String(mech.get("phase2_line", ""))
		if not callout.is_empty():
			event["phase_line"] = callout
			event["phase_actor"] = foe.slot


func _apply_forest_bloom(actor: BattleUnit, bloom: Dictionary, event: Dictionary, effects: Array[Dictionary]) -> void:
	var target: BattleUnit = actor
	for ally: BattleUnit in _living(false):
		if ally.hp * target.stats.max_hp < target.hp * ally.stats.max_hp:
			target = ally
	_restore_percent(target, int(bloom.heal_percent), effects)
	_recover(actor, GameConstants.HEAL_SP, int(bloom.sp_gain), effects)
	event["resonance"] = true
	event["resonance_name"] = "森风共鸣"


func _apply_blaze(actor: BattleUnit, blaze: Dictionary, event: Dictionary, effects: Array[Dictionary]) -> void:
	event["resonance"] = true
	event["resonance_name"] = "炽风共鸣"
	var burn_dmg: int = maxi(1, floori(float(actor.stats.atk) * 0.4))
	var turns: int = int(blaze.burn_turns)
	var burned: Array[int] = []
	for hit: Dictionary in effects.duplicate():
		if not hit.has("damage") or hit.target in burned:
			continue
		var foe: BattleUnit = _units[hit.target]
		if not foe.enemy or foe.hp <= 0:
			continue
		burned.append(foe.slot)
		foe.burn = maxi(burn_dmg, foe.burn if foe.burn_ticks > 0 else 0)
		foe.burn_ticks = maxi(turns, foe.burn_ticks)
		effects.append({"target": foe.slot, "status": "点燃"})


func _keepsake(actor: BattleUnit, event: Dictionary, skill: Dictionary, target: int) -> void:
	var id: String = actor.data.keepsake_trait
	if actor.triggers.has("keepsake"):
		return
	var effects: Array[Dictionary] = event.effects
	var count: int = effects.size()
	match id:
		"relay":
			if not effects.any(func(hit: Dictionary) -> bool: return hit.get("break", false)):
				return
			var next: BattleUnit = null
			for ally: BattleUnit in _living(false):
				if ally != actor and (next == null or ally.bp < next.bp):
					next = ally
			if next == null or next.bp >= _rules.bp_cap:
				return
			next.bp += 1
			effects.append({"target": next.slot, "status": "接力 +1 BP"})
		"siphon":
			if not effects.any(func(hit: Dictionary) -> bool: return hit.get("already_broken", false)):
				return
			_recover(actor, GameConstants.HEAL_SP, 3, effects)
		"tailwind":
			if not effects.any(func(hit: Dictionary) -> bool: return hit.get("weak", false)):
				return
			actor.priority_round = round_number + 1
			effects.append({"target": actor.slot, "status": "顺风"})
		"kindle":
			if event.action != GameConstants.BattleAction.ATTACK or event.boost == 0 or not _valid_target(target, true):
				return
			var foe: BattleUnit = _units[target]
			var damage: int = maxi(1, floori(float(actor.stats.atk) * 0.4))
			foe.burn = maxi(damage, foe.burn if foe.burn_ticks > 0 else 0)
			foe.burn_ticks = maxi(2, foe.burn_ticks)
			effects.append({"target": foe.slot, "status": "点燃"})
		"frost":
			if not actor.defending:
				return
			var lowest: BattleUnit = actor
			for ally: BattleUnit in _living(false):
				if ally.hp * lowest.stats.max_hp < lowest.hp * ally.stats.max_hp:
					lowest = ally
			var amount: int = floori(float(lowest.stats.max_hp) * 0.12)
			if amount <= lowest.barrier:
				return
			lowest.barrier = amount
			effects.append({"target": lowest.slot, "status": "护盾 %d" % amount})
		"charge":
			if event.boost == 0 or actor.charged:
				return
			actor.charged = true
			effects.append({"target": actor.slot, "status": "蓄雷"})
		"herb":
			if event.action != GameConstants.BattleAction.ITEM:
				return
			_restore_percent(_units[target], 10, effects)
		"guide":
			if not effects.any(func(hit: Dictionary) -> bool: return hit.has("revealed")):
				return
			for ally: BattleUnit in _living(false):
				if ally != actor and not ally.follow_up:
					ally.follow_up = true
					effects.append({"target": ally.slot, "status": "追击就绪"})
					break
		"serving":
			if skill.get("technique") != "meal":
				return
			for ally: BattleUnit in _living(false):
				_recover(ally, GameConstants.HEAL_SP, 2, effects)
		"stoke":
			if not actor.defending:
				return
			var before: int = actor.heat
			actor.add_heat(1, round_number)
			if actor.heat > before:
				effects.append({"target": actor.slot, "status": "留火 +1"})
	if effects.size() > count:
		event["keepsake"] = id
		if id in ["relay", "tailwind", "guide", "serving"]:
			actor.triggers["keepsake"] = true


func _use_item(actor: BattleUnit, ally: BattleUnit, effect: Dictionary, effects: Array[Dictionary]) -> void:
	var amount: int = ally.restore(effect.type, int(effect.value))
	effects.append({"target": ally.slot, effect.type: amount})
	_restore_percent(ally, actor.bonus(GameConstants.TALENT_APRON), effects)


func _support_rank(recipient: BattleUnit, skill: Dictionary, effects: Array[Dictionary]) -> void:
	var rank: int = skill.get("rank", 1)
	if rank >= 3 and skill.hits == 0:
		_recover(recipient, GameConstants.HEAL_HP, 8, effects)
		if rank == 5:
			if skill.alternate:
				_recover(recipient, GameConstants.HEAL_SP, 2, effects)
			else:
				recipient.barrier = maxi(recipient.barrier, 15)


func _cast(actor: BattleUnit, skill: Dictionary, target: int, boost: int, effects: Array[Dictionary], extra_bonus: float = 0.0) -> void:
	var kind: String = skill.get("technique", "")
	if actor.enemy:
		var charge_mult: float = 1.0
		if not actor.charging_skill.is_empty() and actor.charging_skill == skill.id:
			charge_mult = float(actor.data.get("boss_mechanics", {}).get("charge_multiplier", 1.3))
			actor.charging_skill = ""
		for ally: BattleUnit in (_living(false) if skill.target == GameConstants.TARGET_ALL_ALLIES else [_units[target]]):
			if actor.hp > 0:
				_hostile(actor, ally, skill, effects, charge_mult)
		_mend_companion(actor, effects)
		return
	var recipient: BattleUnit = _units[target] if skill.target == GameConstants.TARGET_SINGLE_ALLY else actor
	_support_rank(recipient, skill, effects)
	if skill.get("reveal_weakness", false):
		actor.record("survey")
		_reveal(actor, _units[target], effects)
	elif skill.has("heal_hp"):
		_cook(actor, skill, recipient, _living(false), boost, effects)
	elif kind == "captain_shanty":
		for ally: BattleUnit in _living(false):
			ally.song_until = maxi(ally.song_until, round_number + 1 + boost)
			effects.append({"target": ally.slot, "status": "战歌"})
	elif skill.hits == 0:
		if kind not in ["valve", "whistle", "handrail", "inhale", "post", "express"]:
			_support(actor, kind, target, effects)
	else:
		var focus: BattleUnit = null
		for foe: BattleUnit in _living(true):
			if skill.target == GameConstants.TARGET_SINGLE_ENEMY and foe.slot != target and not (kind == "migrate" and foe.slot == actor.focus):
				continue
			_strike(actor, foe, skill, boost, effects, 1.0, extra_bonus)
			if foe.hp == 0:
				continue
			if kind == "lullaby_spore" and _can_escape and foe.shield > 0 and not foe.triggers.has("sleep"):
				foe.triggers["sleep"] = true
				foe.asleep = true
				effects.append({"target": foe.slot, "status": "入睡"})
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
		if kind == "sandship_gale":
			for ally: BattleUnit in _living(false):
				ally.song_until = maxi(ally.song_until, round_number + 2)
				effects.append({"target": ally.slot, "status": "战歌"})
			var receiver: BattleUnit = null
			for slot_id: int in _order:
				var member: BattleUnit = _units[slot_id]
				if not member.enemy and member != actor and member.hp > 0:
					receiver = member
			if receiver == null:
				for ally: BattleUnit in _living(false):
					if ally != actor and (receiver == null or ally.bp < receiver.bp):
						receiver = ally
			if receiver != null and receiver.bp < int(_rules.bp_cap):
				receiver.bp += 1
				effects.append({"target": receiver.slot, "status": "接力 +1 BP"})
		if kind == "tailwind":
			_tailwind(actor, effects)
		elif kind == "stoke":
			actor.add_heat(1, round_number)
		elif kind in ["bash", "flare"]:
			_spend_heat(actor, effects)
		if skill.has("self_heal"):
			_recover(actor, GameConstants.HEAL_HP, int(skill.self_heal), effects)


func _tailwind(actor: BattleUnit, effects: Array[Dictionary]) -> void:
	var slowest: BattleUnit = null
	for ally: BattleUnit in _living(false):
		if ally != actor and (slowest == null or ally.speed() < slowest.speed()):
			slowest = ally
	if slowest != null:
		slowest.priority_round = round_number + 1
		effects.append({"target": slowest.slot, "status": "顺风"})


func _spend_heat(actor: BattleUnit, effects: Array[Dictionary]) -> void:
	if actor.heat > 0:
		actor.heat = int(actor.advanced(50))
		_restore_percent(actor, actor.talent(GameConstants.TALENT_WARMTH), effects)


func _reveal(actor: BattleUnit, foe: BattleUnit, effects: Array[Dictionary]) -> void:
	var ordered: Array = foe.active_weaknesses.duplicate()
	for tag: String in _known.get(foe.data.id, []):
		if tag not in ordered:
			ordered.append(tag)
	_known[foe.data.id] = ordered
	for tag: String in foe.active_weaknesses:
		if tag not in actor.discoveries:
			actor.discoveries.append(tag)
	effects.append({"target": foe.slot, "revealed": foe.active_weaknesses.duplicate(), "can_mark": actor.data.get("trait") == GameConstants.TRAIT_MARK and foe.shield > 0})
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
		_awaken_guard(actor, _living(false))
	effects.append({"target": ally.slot, "status": label})


func _awaken_guard(actor: BattleUnit, party: Array[BattleUnit]) -> void:
	if actor.awakened():
		for member: BattleUnit in party:
			member.barrier = maxi(member.barrier, floori(float(member.stats.max_hp) * 0.15))


func _cook(actor: BattleUnit, skill: Dictionary, recipient: BattleUnit, party: Array[BattleUnit], boost: int, effects: Array[Dictionary]) -> void:
	var kind: String = skill.get("technique", "")
	var healing: int = floori(float(skill.heal_hp) * float(_rules.heal_boost[boost]))
	if kind in ["meal", "share"]:
		healing += actor.talent(GameConstants.TALENT_SIMMER) + actor.affix("broth")
	if kind == "meal":
		healing += actor.heat * 8
		_spend_heat(actor, effects)
	if kind == "soup":
		actor.record("soup")
		recipient.soup = healing
		recipient.soup_turns = 3
		effects.append({"target": recipient.slot, "status": "回春"})
		return
	var second: BattleUnit = null
	if kind == "share":
		for ally: BattleUnit in party:
			if ally != recipient and (second == null or ally.hp * second.stats.max_hp < second.hp * ally.stats.max_hp):
				second = ally
	healing += actor.talent(GameConstants.TALENT_POULTICE)
	if kind == "banquet":
		_awaken_guard(actor, party)
	for ally: BattleUnit in party:
		if kind == "share" and ally != recipient and ally != second:
			continue
		if kind == "banquet":
			ally.banquet_until = round_number + 1
		if kind == "canopy_bloom":
			ally.burn_ticks = 0
			ally.barrier = maxi(ally.barrier, floori(float(ally.stats.max_hp) * 0.2))
			_recover(ally, GameConstants.HEAL_SP, 4, effects)
		var restored: int = ally.restore(GameConstants.HEAL_HP, healing if ally != second else healing >> 1)
		effects.append({"target": ally.slot, GameConstants.HEAL_HP: restored})
		if kind == "meal" and healing > restored:
			actor.record("overflow")
			if actor.affix("supper"):
				var cap: int = floori(float(ally.stats.max_hp) * 0.15)
				ally.barrier = maxi(ally.barrier, mini(cap, (healing - restored) >> 1))
		if ally != actor and restored > 0:
			_recover(actor, GameConstants.HEAL_SP, actor.bonus(GameConstants.TALENT_DEW), effects)
			_restore_percent(actor, actor.bonus(GameConstants.TALENT_EXTRA, round_number), effects)


func _hostile(actor: BattleUnit, target: BattleUnit, skill: Dictionary, effects: Array[Dictionary], charge_mult: float = 1.0) -> void:
	var victim: BattleUnit = target
	var mitigation: float = charge_mult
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
	mitigation *= _partners.mitigation(actor, victim, skill.target == GameConstants.TARGET_ALL_ALLIES, round_number)
	var supporter: BattleUnit = _supporter(actor, GameConstants.FOE_RALLY)
	if supporter != null:
		mitigation *= 1.0 + float(supporter.data.assist.value) / 100.0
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
	var known_tags: Array = known.get(victim.data.id, [])
	for tag: String in tags:
		if tag in known_tags and tag in victim.active_weaknesses:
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
			if owner.hp > 0:
				_recover(actor, GameConstants.HEAL_SP, owner.bonus(GameConstants.TALENT_RELAY), effects)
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
		if tag in victim.active_weaknesses:
			weak = true
			var known: Array = _known.get_or_add(victim.data.id, [])
			if tag not in known:
				known.append(tag)
	return weak


func _base_damage(actor: BattleUnit, victim: BattleUnit, skill: Dictionary) -> float:
	var elemental: bool = skill.get("element", "none") != "none"
	var attack: int = actor.combat.spell if elemental and not actor.enemy else actor.stats.atk
	var defense: int = victim.combat.ward if elemental and not victim.enemy else victim.stats.def
	if skill.get("technique") == "halfmoon_gavel":
		defense = floori(float(defense) * 0.75)
	defense = maxi(0, defense - int(actor.combat.get("penetration", 0)))
	return maxf(0.0, attack * float(_rules.attack_factor) - defense * float(_rules.defense_factor))


func _attack_bonus(actor: BattleUnit, victim: BattleUnit, tags: Array) -> float:
	var percent: int = 10 if actor.song_until else 0
	if victim.broken_until > 0:
		percent += actor.talent(GameConstants.TALENT_RANGEFINDER)
	if actor.hp == actor.stats.max_hp and ("ice" in tags or "lightning" in tags):
		percent += actor.talent(GameConstants.TALENT_ZENITH)
	if victim.slot in _order:
		percent += actor.talent(GameConstants.TALENT_BID)
	if actor.hp * 2 <= actor.stats.max_hp:
		percent += actor.talent(GameConstants.TALENT_SQUALL)
	return percent / 100.0


func _strike(actor: BattleUnit, victim: BattleUnit, skill: Dictionary, boost: int, effects: Array[Dictionary], mitigation: float = 1.0, extra_bonus: float = 0.0) -> void:
	var basic: bool = skill.is_empty()
	var tags: Array = _attack_tags(actor, skill)
	var mark: bool = not basic and actor.data.get("trait") == GameConstants.TRAIT_MARK and _known_match(victim, tags, _known)
	var kind: String = skill.get("technique", "")
	var dual_elements: Array = ["ice", "lightning"] if kind == "polar_stars" else []
	var weak: bool = _discover(victim, tags) if dual_elements.is_empty() else false
	var already_broken: bool = victim.broken_until > 0
	if victim.asleep:
		victim.asleep = false
		effects.append({"target": victim.slot, "status": "惊醒"})
	var gavel_bonus: float = 0.0
	if kind in ["pocket_check", "halfmoon_gavel"] and victim.price_tag:
		victim.claimed = victim.price_tag
		victim.price_tag = ""
		effects.append({"target": victim.slot, "status": "取签"})
		if kind == "halfmoon_gavel":
			gavel_bonus = 0.25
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
			if tag in victim.active_weaknesses and tag not in actor.discoveries:
				actor.discoveries.append(tag)
		if dual_elements.is_empty() and actor.path and not _known.get(victim.data.id, []).is_empty():
			weak = true
		if actor.advanced(25) and weak and not basic and actor.data.get("trait") == GameConstants.TRAIT_MARK:
			mark = true
		if kind == "skyline":
			mark = false
	var base: float = _base_damage(actor, victim, skill)
	var power: float = 1.0 if basic else float(skill.power) * float(_rules.damage_boost[boost])
	var hits: int = 1 + boost if basic else int(skill.hits)
	var divisor: int = 1 if basic else hits
	var chance: float = float(_rules.critical_chance) if actor.enemy else actor.combat.crit / 100.0
	var critical: bool = not _fixed and _rng.randf() < minf(1.0, chance)
	var variance: float = float(_rules.variance)
	var roll: float = 1.0 if _fixed else _rng.randf_range(1.0 - variance, 1.0 + variance)
	var rank: int = skill.get("rank", 1)
	var bonus: float = (actor.affix("opening") / 100.0 if round_number == 1 else 0.0) + extra_bonus
	if victim.enemy:
		bonus += _attack_bonus(actor, victim, tags) + _partners.bonus(actor, victim, kind) / 100.0
	if "bow" in tags:
		bonus += float(actor.bonus(GameConstants.TALENT_DRAW, round_number)) / 100.0
	if kind == "ambush" and victim.slot in _order:
		bonus += 0.4
	if kind == "flare":
		bonus += actor.heat * 0.2
	bonus += gavel_bonus
	if rank == 5 and skill.alternate and victim.broken_until > 0:
		hits += 1
	var damage: float = base * power * roll * mitigation * (1.0 - victim.talent(GameConstants.TALENT_WALL) / 100.0)
	if actor.enemy and skill.get("element", "none") == victim.data.get("basic_element", ""):
		damage *= 1.0 - float(_rules.keepsake_resistance)
	if weak:
		damage *= float(_rules.weakness_multiplier)
	if victim.defending:
		damage *= float(_rules.defend_multiplier)
	if critical:
		damage *= float(_rules.critical_multiplier) if actor.enemy else actor.combat.crit_power / 100.0
	var base_damage: float = damage
	for _hit_index: int in range(hits):
		var hit_weak: bool = weak
		var hit_damage: float = base_damage
		if not dual_elements.is_empty():
			var hit_tags: Array = [skill.weapon_type, dual_elements[_hit_index % dual_elements.size()]]
			hit_weak = _discover(victim, hit_tags) or (actor.path and not _known.get(victim.data.id, []).is_empty())
			if hit_weak:
				hit_damage = base_damage * float(_rules.weakness_multiplier)
		var multiplier: float = float(_rules.break_multiplier) if victim.broken_until > 0 else 1.0
		var extra: float = bonus
		if hits > 1 and _hit_index == hits - 1:
			extra += actor.affix("volley") / 100.0
		if victim.broken_until > 0:
			extra += (actor.affix("pierce") + int(actor.combat.get("break_bonus", 0))) / 100.0
		if _hit_index == hits - 1 and rank >= 3 and hit_weak:
			extra += 0.1
		var scale: float = 1.0 + minf(extra, 0.45)
		if not basic and _hit_index == divisor:
			scale = 0.35
		if _hit_index > 0 and victim.affix("vent"):
			scale *= 1.0 - victim.affix("vent") / 100.0
		var block: int = victim.combat.block if victim.defending else 0
		var amount: int = maxi(1, floori(hit_damage * multiplier * scale / divisor) - block)
		var hit: Dictionary = _hit(victim, amount, hit_weak, critical)
		if _hit_index == 0:
			if already_broken:
				hit["already_broken"] = true
			var shave: int = actor.route + int(actor.charged)
			if _armor_mastery(skill, hit_weak):
				shave += 1
			_shave(victim, hit, shave)
		effects.append(hit)
		_after_strike(actor, victim, hit, effects)
		weak = weak or hit_weak
		if victim.hp == 0:
			break
		if mark and victim.shield > 0 and _hit_index == hits - 1:
			hit["can_mark"] = true
	if victim.enemy and victim.hp == 0:
		_recover(actor, GameConstants.HEAL_SP, actor.bonus(GameConstants.TALENT_CHANGE), effects)
	if follow and victim.hp > 0:
		var arrow: Dictionary = _hit(victim, maxi(1, floori(base * 0.5)), false, false)
		arrow["status"] = "追击"
		effects.append(arrow)
	if weak:
		_recover(actor, GameConstants.HEAL_SP, actor.bonus(GameConstants.TALENT_CHART), effects)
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
		if not victim.charging_skill.is_empty():
			victim.charging_skill = ""
			hit["charge_broken"] = true
		if not victim.triggers.has("tag") and _units.any(func(hero: BattleUnit) -> bool: return not hero.enemy and "skill_pocket_check" in hero.data.skills):
			victim.triggers["tag"] = true
			for drop: Dictionary in victim.data.drops:
				if _items.get(drop.id, {}).get("category") in ["材料", "料理"]:
					victim.price_tag = drop.id
					break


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
	_skip_sleepers(effects)
	if _order.is_empty():
		_partners.round_end(_hit, effects)
		if _living(false).is_empty():
			outcome = GameConstants.BattleOutcome.DEFEAT
			return
		round_number += 1
		for actor: BattleUnit in _units:
			var recovered: bool = actor.enemy and actor.hp > 0 and actor.broken_until > 0 and actor.broken_until < round_number
			actor.begin_round(round_number, _rules)
			if recovered and actor.data.get("boss_mechanics", {}).has("stances"):
				var next_stance: String = actor.shift_stance()
				if not next_stance.is_empty():
					effects.append({"target": actor.slot, "status": "律动·" + next_stance})
			if actor.enemy and actor.hp > 0 and actor.broken_until == 0 and actor.boss_phase >= 2:
				var regen: int = int(actor.data.get("boss_mechanics", {}).get("phase2_regen", 0))
				if regen > 0:
					_recover(actor, GameConstants.HEAL_HP, regen, effects)
			if actor.soup_turns > 0 and actor.hp > 0:
				actor.soup_turns -= 1
				_recover(actor, GameConstants.HEAL_HP, actor.soup, effects)
		_order = _initiative(round_number)
		_skip_sleepers(effects)


func _skip_sleepers(effects: Array[Dictionary]) -> void:
	while not _order.is_empty() and _units[_order.front()].asleep:
		var sleeper: BattleUnit = _units[_order.pop_front()]
		sleeper.asleep = false
		effects.append({"target": sleeper.slot, "status": "酣睡"})


func _roll_rewards() -> void:
	for foe: BattleUnit in _units:
		if not foe.enemy:
			continue
		_rewards.exp += int(foe.data.exp_reward)
		_rewards.gold += int(foe.data.gold_reward)
		if foe.claimed:
			_rewards.drops[foe.claimed] = int(_rewards.drops.get(foe.claimed, 0)) + 1
		for drop: Dictionary in foe.data.drops:
			if float(drop.chance) >= 1.0 or _rng.randf() < float(drop.chance):
				_rewards.drops[drop.id] = int(_rewards.drops.get(drop.id, 0)) + 1

	if _gear_drop.is_empty():
		return
	var loot: Dictionary = _rules.field_loot
	_rewards.drops[loot.material] = int(_rewards.drops.get(loot.material, 0)) + 1
	var owned: bool = int(_inventory.get(_gear_drop, 0)) > 0
	var remaining: int = int(loot.guarantee) - _gear_misses - 1
	if _rng.randf() >= float(loot.chance) and (owned or remaining > 0):
		if not owned:
			_rewards["gear_remaining"] = remaining
		return
	var roll: int = _rng.randi_range(1, 100)
	for tier: int in loot.grades.size():
		roll -= int(loot.grades[tier].weight)
		if roll > 0:
			continue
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
