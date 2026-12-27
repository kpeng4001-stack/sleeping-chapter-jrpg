class_name BattlePartners
extends RefCounted

var _units: Array[BattleUnit]
var _items: Dictionary
var _skills: Dictionary
var _rules: Dictionary


func _init(units: Array[BattleUnit], items: Dictionary, skills: Dictionary, rules: Dictionary) -> void:
	_units = units
	_items = items
	_skills = skills
	_rules = rules


func _heroes() -> Array[BattleUnit]:
	var party: Array[BattleUnit] = []
	for hero: BattleUnit in _units:
		if not hero.enemy and hero.hp > 0:
			party.append(hero)
	return party


func reserved() -> String:
	for hero: BattleUnit in _heroes():
		if hero.parcel:
			return hero.parcel
	return ""


func describe(actor: BattleUnit, skill: Dictionary, inventory: Dictionary) -> void:
	var kind: String = skill.get("technique", "")
	var denied: Array[int] = []
	var reason: String = ""
	match kind:
		"spikes", "bad_lot", "migrate", "whistle", "sold":
			for foe: BattleUnit in _units:
				if not foe.enemy or foe.hp <= 0:
					continue
				var chosen: bool = actor.focus == foe.slot
				if (chosen and kind in ["spikes", "bad_lot", "migrate"]) or (not chosen and kind in ["whistle", "sold"]):
					denied.append(foe.slot)
			if kind == "sold":
				skill.power += actor.bids.size() * 0.2
			if kind == "migrate" and actor.focus < 0:
				reason = "先用引蜂枝放蜂。"
			if kind == "whistle" and actor.ready:
				reason = "短哨已经吹响。"
		"salute":
			if actor.ready:
				skill.power *= 1.5
				skill.hits = 2
		"nectar":
			if not actor.honey:
				reason = "先对蜂群宿主使用草、风攻击，或移动蜂群。"
		"grind":
			if actor.herbs.is_empty():
				reason = "药篓空了。先采青或焙根。"
		"rebound":
			if not actor.ready:
				reason = "先普攻或踏瓦轻扑藏铃。"
		"inhale":
			denied.append(actor.slot)
			if actor.mask_turns:
				reason = "面具里已有灼烧。"
		"post", "express":
			if actor.parcel:
				reason = "有邮件尚未送达。"
			var choices: Array[String] = []
			for id: String in inventory:
				var effect: Dictionary = _items.get(id, {}).get("battle_effect", {})
				if inventory[id] > 0 and not effect.is_empty() and (kind == "post" or effect.type == GameConstants.HEAL_HP):
					choices.append(id)
			skill["supplies"] = choices
			if choices.is_empty():
				reason = "缺少可邮寄的战斗补给。"
		_:
			return
	if not denied.is_empty():
		skill["denied"] = denied
		var available: bool = false
		for unit: BattleUnit in _units:
			if unit.hp > 0 and unit.enemy == (kind != "inhale") and unit.slot not in denied:
				available = true
		if not available:
			reason = "尚未登记目标，或场上没有合适的目标。"
	if reason:
		skill["unavailable"] = reason


func bonus(actor: BattleUnit, victim: BattleUnit, kind: String) -> int:
	var idle: bool = actor.focus < 0
	match actor.data.get("trait"):
		"valve_watch" when not idle and actor.focus != victim.slot:
			return actor.talent(GameConstants.TALENT_SIDING)
		"hound" when idle:
			return actor.talent(GameConstants.TALENT_HEEL)
		"duelist" when idle and not actor.ready:
			return actor.talent(GameConstants.TALENT_BAREHAND)
		"bidding" when idle:
			return actor.talent(GameConstants.TALENT_RESERVE)
		"courier" when not actor.parcel:
			return actor.talent(GameConstants.TALENT_EMPTY_BAG)
		"catbell" when actor.ready and kind != "rebound":
			return actor.talent(GameConstants.TALENT_VELVET)
	return 0


func mitigation(foe: BattleUnit, victim: BattleUnit, group: bool, turn: int) -> float:
	var reduction: int = 0
	for hero: BattleUnit in _heroes():
		if hero.focus != foe.slot:
			continue
		if hero.data.get("trait") == "valve_watch" and group:
			reduction = 35
		if hero.data.get("trait") == "patrol" and hero.ready:
			reduction = maxi(reduction, 20)
	var extra: int = 0
	if group:
		if not victim.beats:
			extra += victim.talent(GameConstants.TALENT_HUSH)
		if victim.herbs.size() == 2 and victim.herbs[0] == victim.herbs[1]:
			extra += victim.talent(GameConstants.TALENT_BASKET)
	else:
		if victim.focus >= 0 and victim.focus != foe.slot:
			extra += victim.talent(GameConstants.TALENT_ALLEY)
		if victim.honey == 3:
			extra += victim.talent(GameConstants.TALENT_BLOOM)
		if victim.mask_turns:
			extra += victim.talent(GameConstants.TALENT_COMPRESS)
	var scale: float = 0.8 if foe.weakened >= turn else 1.0
	if victim.braced >= turn:
		scale *= 0.8
	return scale * (1.0 - reduction / 100.0) * (1.0 - extra / 100.0)


func challenge(foe: BattleUnit, target: int) -> int:
	for hero: BattleUnit in _heroes():
		if hero.data.get("trait") == "duelist" and hero.focus == foe.slot:
			return hero.slot
	return target


func _heal(hero: BattleUnit, percent: int, effects: Array[Dictionary]) -> void:
	_restore(hero, GameConstants.HEAL_HP, floori(float(hero.stats.max_hp) * percent / 100.0), effects)


func _restore(hero: BattleUnit, resource: String, amount: int, effects: Array[Dictionary]) -> void:
	if hero.hp > 0 and amount > 0:
		var gained: int = hero.restore(resource, amount)
		if gained:
			effects.append({"target": hero.slot, resource: gained})


func _note(hero: BattleUnit, label: String, effects: Array[Dictionary]) -> void:
	effects.append({"target": hero.slot, "status": label})


func _secondary(hero: BattleUnit, foe: BattleUnit, rate: float, hit: Callable, effects: Array[Dictionary]) -> void:
	if foe.hp <= 0:
		return
	var base: float = float(hero.stats.atk) * _rules.attack_factor - float(foe.stats.def) * _rules.defense_factor
	var scale: float = _rules.break_multiplier if foe.broken_until else 1.0
	effects.append(hit.call(foe, maxi(1, floori(base * rate * scale)), false, false))


func _ring(hero: BattleUnit, early: bool, hit: Callable, effects: Array[Dictionary]) -> void:
	var lowest: BattleUnit = null
	for ally: BattleUnit in _heroes():
		if hero.focus < 0:
			_heal(ally, 10, effects)
		if ally != hero and (lowest == null or ally.sp < lowest.sp):
			lowest = ally
	if hero.focus >= 0:
		_secondary(hero, _units[hero.focus], 0.8, hit, effects)
	if early and lowest != null:
		_restore(lowest, GameConstants.HEAL_SP, hero.bonus(GameConstants.TALENT_OVERTONE), effects)
	hero.focus = -1
	hero.beats = 0
	_note(hero, "铃响", effects)


func _bid_limit(owner: BattleUnit) -> int:
	var weapons: Dictionary = {}
	for ally: BattleUnit in _heroes():
		if ally != owner:
			weapons[ally.data.weapon_type] = true
	return mini(3, weapons.size())


func _strike_hooks(actor: BattleUnit, foe: BattleUnit, skill: Dictionary, turn: int, hit: Callable, effects: Array[Dictionary]) -> void:
	for hero: BattleUnit in _heroes():
		if hero.focus != foe.slot:
			continue
		match hero.data.get("trait"):
			"bidding" when hero != actor:
				var weapon: String = actor.data.weapon_type
				if weapon not in hero.bids and hero.bids.size() < 3:
					hero.bids.append(weapon)
					_note(hero, "跟价 ×%d" % hero.bids.size(), effects)
					if hero.bids.size() >= _bid_limit(hero):
						_heal(hero, hero.bonus(GameConstants.TALENT_GRAND_GUEST), effects)
			"apiary" when skill.get("element") in ["wind", "leaf"] and skill.get("technique") != "migrate":
				hero.honey = mini(3, hero.honey + 1)
				_note(hero, "蜜 ×%d" % hero.honey, effects)
			"hound" when hero == actor and foe.hp > 0 and hero.triggers.get("hound") != turn:
				hero.triggers["hound"] = turn
				_secondary(hero, foe, 0.35, hit, effects)


func _gather(actor: BattleUnit, kind: String, foe: BattleUnit, turn: int, effects: Array[Dictionary]) -> void:
	if kind == "grind":
		if actor.herbs.size() == 2 and actor.herbs[0] != actor.herbs[1]:
			_heal(actor, actor.bonus(GameConstants.TALENT_PAPER), effects)
		if actor.herbs.pop_front() == "青叶":
			_heal(actor, 8, effects)
		else:
			foe.weakened = turn
		return
	if actor.herbs.size() == 2:
		actor.herbs.pop_front()
	actor.herbs.append("青叶" if kind == "gather" else "赤根")
	_note(actor, actor.herbs.back(), effects)


func _nectar(actor: BattleUnit, effects: Array[Dictionary]) -> void:
	actor.honey -= 1
	var lowest: BattleUnit = actor
	for ally: BattleUnit in _heroes():
		if ally.hp * lowest.stats.max_hp < lowest.hp * ally.stats.max_hp:
			lowest = ally
	_heal(lowest, 8, effects)


func _mask(actor: BattleUnit, source: BattleUnit, effects: Array[Dictionary]) -> void:
	actor.mask_turns = 2
	actor.mask_damage = source.burn
	source.burn_ticks = 0
	source.burn = 0
	actor.focus = -1
	_note(actor, "代存", effects)


func _cast(actor: BattleUnit, target: int, skill: Dictionary, turn: int, hit: Callable, effects: Array[Dictionary]) -> void:
	var kind: String = skill.get("technique", "")
	var foe: BattleUnit = _units[target] if target >= 0 else null
	match kind:
		"pressure":
			if _next_is_group(foe):
				foe.weakened = turn + 1
		"valve":
			if actor.focus >= 0:
				_restore(actor, GameConstants.HEAL_SP, actor.bonus(GameConstants.TALENT_SPARES), effects)
			actor.focus = target
			actor.valve_cost = skill.sp_cost
			_note(foe, "泄压阀", effects)
		"snowtrail", "glove", "auction", "rollcall", "swarm":
			actor.focus = target
			actor.bids.clear()
			if kind == "rollcall":
				actor.ready = false
			_note(foe, skill.name, effects)
		"homing":
			if actor.focus >= 0:
				_restore(actor, GameConstants.HEAL_SP, actor.bonus(GameConstants.TALENT_DEN), effects)
			actor.focus = -1
		"salute" when actor.ready:
			actor.ready = false
			_heal(actor, actor.bonus(GameConstants.TALENT_COURTESY), effects)
		"scabbard" when actor.focus < 0:
			foe.weakened = turn
		"whistle":
			actor.ready = true
			_note(foe, "示警", effects)
		"relief" when actor.focus != target:
			actor.braced = turn
		"chime", "handrail":
			if actor.beats:
				_ring(actor, true, hit, effects)
			actor.focus = target if kind == "chime" else -1
			actor.beats = 2
			_note(actor, "两拍", effects)
		"redirect_chime" when actor.focus >= 0 and foe.hp > 0:
			actor.focus = target
		"migrate":
			actor.honey = mini(3, actor.honey + 1)
			actor.focus = target
		"nectar":
			_nectar(actor, effects)
		"inhale":
			if foe.burn_ticks:
				_mask(actor, foe, effects)
			else:
				actor.focus = target
				_note(foe, "代受火伤", effects)
		"exhale" when actor.mask_turns:
			foe.burn_ticks = 2
			foe.burn = actor.mask_damage
			actor.mask_turns = 0
		"fissure" when actor.mask_turns:
			_heal(actor, 6, effects)
		"gather", "roast", "grind":
			_gather(actor, kind, foe, turn, effects)
		"post", "express":
			actor.parcel = skill.supply
			actor.focus = target if kind == "post" else -1
			_note(actor, "寄出", effects)
		"last_run" when actor.parcel:
			actor.priority_round = turn + 1
		"pounce":
			actor.ready = true
		"rebound":
			actor.ready = false
		"prowl" when actor.ready:
			foe.weakened = turn


func _next_is_group(foe: BattleUnit) -> bool:
	var moves: Array = foe.data.skills
	return not moves.is_empty() and _skills[moves[foe.actions_taken % moves.size()]].target == GameConstants.TARGET_ALL_ALLIES


func _enemy_done(foe: BattleUnit, skill: Dictionary, effects: Array[Dictionary]) -> void:
	for hero: BattleUnit in _heroes():
		if hero.data.get("trait") == "porcelain" and hero.focus >= 0 and skill.element == "fire":
			for event: Dictionary in effects.duplicate():
				if event.target == hero.focus and event.get("damage", 0) > 0:
					var ally: BattleUnit = _units[hero.focus]
					ally.burn = maxi(1, floori(float(ally.stats.max_hp) * 0.04))
					_mask(hero, ally, effects)
					break
		if hero.focus != foe.slot:
			continue
		match hero.data.get("trait"):
			"valve_watch":
				hero.focus = -1
			"patrol":
				hero.focus = -1
				hero.ready = false
				_heal(hero, hero.bonus(GameConstants.TALENT_SENTRY_MEAL), effects)
			"duelist" when skill.target == GameConstants.TARGET_SINGLE_ALLY:
				hero.focus = -1
				hero.ready = true
				_note(hero, "还礼", effects)


func _clear_target(hero: BattleUnit, effects: Array[Dictionary]) -> void:
	if hero.focus < 0 or hero.parcel:
		return
	var watched: BattleUnit = _units[hero.focus]
	if watched.hp <= 0:
		hero.focus = -1
		hero.bids.clear()
		if hero.data.get("trait") == "patrol":
			hero.ready = false
		if hero.data.get("trait") == "bellsmith":
			hero.beats = 0
		_heal(hero, hero.bonus(GameConstants.TALENT_HIVE_RETURN), effects)
	elif watched.broken_until > 0 and hero.data.get("trait") == "valve_watch":
		hero.focus = -1
		_restore(hero, GameConstants.HEAL_SP, hero.valve_cost >> 1, effects)


func finish(actor: BattleUnit, action: GameConstants.BattleAction, skill: Dictionary, target: int, turn: int, hit: Callable, effects: Array[Dictionary]) -> void:
	var kind: String = skill.get("technique", "")
	if actor.enemy:
		_enemy_done(actor, skill, effects)
	else:
		if action == GameConstants.BattleAction.ATTACK or skill.get("hits", 0) > 0:
			for foe: BattleUnit in _units:
				if foe.enemy and (foe.slot == target or skill.get("target") == GameConstants.TARGET_ALL_ENEMIES):
					_strike_hooks(actor, foe, skill, turn, hit, effects)
		if action == GameConstants.BattleAction.SKILL:
			_cast(actor, target, skill, turn, hit, effects)
		match actor.data.get("trait"):
			"catbell":
				if action == GameConstants.BattleAction.ATTACK:
					actor.ready = true
				if actor.defending and not actor.ready:
					_heal(actor, actor.talent(GameConstants.TALENT_SUNBATH), effects)
			"valve_watch" when kind != "valve":
				actor.focus = -1
			"duelist" when kind != "glove":
				actor.focus = -1
			"bidding" when kind != "auction":
				actor.focus = -1
				actor.bids.clear()
	for hero: BattleUnit in _heroes():
		if hero.beats > 0 and (actor != hero or kind not in ["chime", "handrail"]):
			hero.beats -= 1
			if not hero.beats:
				_ring(hero, false, hit, effects)
	for hero: BattleUnit in _heroes():
		_clear_target(hero, effects)


func round_end(hit: Callable, effects: Array[Dictionary]) -> void:
	for hero: BattleUnit in _heroes():
		if hero.mask_turns > 0:
			hero.mask_turns -= 1
			effects.append(hit.call(hero, maxi(1, floori(float(hero.stats.max_hp) * 0.04)), false, false))
			if not hero.mask_turns:
				_restore(hero, GameConstants.HEAL_SP, hero.bonus(GameConstants.TALENT_UNTIE), effects)


func deliver(next: int, inventory: Dictionary, effects: Array[Dictionary], hostile: bool) -> void:
	for hero: BattleUnit in _heroes():
		if not hero.parcel:
			continue
		var recipient: int = hero.focus
		if recipient >= 0 and _units[recipient].hp <= 0:
			hero.parcel = ""
			hero.focus = -1
			_heal(hero, hero.bonus(GameConstants.TALENT_RETURN_POST), effects)
			continue
		if recipient >= 0 and recipient != next:
			continue
		if recipient < 0 and hostile:
			for event: Dictionary in effects:
				var ally: BattleUnit = _units[event.target]
				if not ally.enemy and ally.hp > 0 and event.get("damage", 0) > 0 and ally.hp * 2 <= ally.stats.max_hp:
					recipient = ally.slot
					break
		if recipient >= 0:
			var supply: Dictionary = _items[hero.parcel].battle_effect
			inventory[hero.parcel] -= 1
			_restore(_units[recipient], supply.type, supply.value, effects)
			_note(_units[recipient], "送达", effects)
			hero.parcel = ""
			hero.focus = -1
