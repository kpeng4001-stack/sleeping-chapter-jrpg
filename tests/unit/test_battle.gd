extends RefCounted

var _check: Callable
var _slimes: Dictionary
var _boss: Dictionary


func run(check: Callable) -> void:
	_check = check
	var original: Dictionary = GameState.to_save_dict()
	_slimes = GameState.get_battle_setup("windbell_slimes")
	_boss = GameState.get_battle_setup("windmill_guardian")
	_boss.inventory = {"roast_skewer": 2}
	_check.call(GameState.get_battle_setup("unknown").is_empty(), "Reject unknown encounter")
	_test_isolation()
	_test_intent()
	_test_break_and_order()
	_test_boost_and_guard()
	_test_late_break_and_dead_targets()
	_test_invalid_commands()
	_test_healing_and_items()
	_test_damage_edges()
	_test_defeat_and_escape()
	_test_encounters()
	_test_direct_route()
	_test_survey_opening()
	_test_passives()
	var equipped: Dictionary = _slimes.duplicate(true)
	equipped.heroes[1].passives = {GameConstants.PASSIVE_SWIFT_START: DataManager.get_item("windmill_badge").passive}
	var badge: BattleEngine = BattleEngine.new(equipped, 9, true)
	_check.call(badge.current_actor() == 1 and badge._units[1].stats.spd == _slimes.heroes[1].stats.spd + 4, "Badge starts first and adds four speed")
	equipped.heroes[1].stats.spd = 1
	badge = BattleEngine.new(equipped, 9, true)
	_check.call(badge.current_actor() == 1 and badge.next_order().front() == 0, "Badge priority lasts only one round")
	_check.call(original == GameState.to_save_dict(), "Simulations must leave GameState untouched")


func _test_isolation() -> void:
	var source: Dictionary = GameState.get_battle_setup("windbell_slimes")
	var battle: BattleEngine = BattleEngine.new(source, 7, true)
	source.foes[0].max_hp = 1
	source.skills.skill_gale_shot.power = 100
	source.rules.damage_boost[0] = 50
	var fresh: Dictionary = GameState.get_battle_setup("windbell_slimes")
	_check.call(fresh == _slimes and source.foes[1].max_hp == 68, "Defensive setup copies per enemy slot")
	var event: Dictionary = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects.size() == 2 and event.effects[0].damage == 22, "Gale shot power is shared across hits")
	_check.call(battle.unit(2).hp == 24 and battle.unit(3).hp == 68, "Duplicate enemies have separate HP")
	_check.call(battle.unit(0).sp == 39 and battle.result().known_weaknesses.wheat_slime == ["wind"], "Gale shot SP and weakness")
	var report: Dictionary = battle.result()
	report.known_weaknesses.wheat_slime.clear()
	_check.call(battle.result().known_weaknesses.wheat_slime == ["wind"], "Result is a snapshot")


func _test_intent() -> void:
	var seen: BattleEngine = BattleEngine.new(_boss, 31)
	var blind: BattleEngine = BattleEngine.new(_boss, 31)
	_check.call(seen.enemy_intent(-1) == "" and seen.enemy_intent(0) == "" and seen.enemy_intent(99) == "", "Only pending enemy slots have intent")
	for id: String in ["heavy_sweep", "wind_gust"]:
		for i: int in 6:
			_check.call(seen.enemy_intent(2) == id, "Preview does not rotate the upcoming move")
		for i: int in 2:
			if seen.current_actor() == 2:
				break
			seen.act(GameConstants.BattleAction.DEFEND)
			blind.act(GameConstants.BattleAction.DEFEND)
		var event: Dictionary = seen.enemy_step()
		_check.call(event.id == id and event == blind.enemy_step(), "Preview matches execution without drawing targets or damage")
		_check.call(seen.result() == blind.result(), "Preview leaves combat and rewards unchanged")
		if id == "heavy_sweep":
			_check.call(seen.enemy_intent(2) == "", "Acted foe has no pending move")
			seen.act(GameConstants.BattleAction.DEFEND)
			blind.act(GameConstants.BattleAction.DEFEND)
	var broken: BattleEngine = BattleEngine.new(_slimes, 7)
	broken.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(broken.enemy_intent(2) == "" and broken.enemy_intent(3) == "slime_bump", "Breaking one duplicate foe cancels only its own warning")


func _test_break_and_order() -> void:
	var source: Dictionary = _slimes.duplicate(true)
	source.foes.resize(1)
	var battle: BattleEngine = BattleEngine.new(source, 7, true)
	_check.call(battle.turn_order() == [0, 1, 2], "Sort initiative by SPD")
	var shot: Dictionary = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(not shot.effects[0]["break"] and shot.effects[1]["break"], "Second weak hit triggers Break")
	_check.call(battle.turn_order() == [1] and battle.next_order() == [0, 1], "Cancel current and next actions")
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.round_number == 2 and battle.turn_order() == [1, 0], "Defender acts first")
	_check.call(battle.unit(2).shield == 0 and battle.unit(2).actions_taken == 0, "No early recovery")
	battle.act(GameConstants.BattleAction.DEFEND)
	var predicted: Array[int] = battle.next_order()
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
	_check.call(battle.round_number == 3 and battle.unit(2).shield == 2, "Full shield at turn +2")
	_check.call(battle.turn_order() == predicted and battle.unit(2).actions_taken == 0, "Correct next turn forecast")
	_check.call(battle.result().known_weaknesses.wheat_slime == ["fire", "wind"], "Survey reveals all weaknesses")


func _test_boost_and_guard() -> void:
	var battle: BattleEngine = BattleEngine.new(_boss, 4, true)
	_check.call(battle.unit(0).bp == 1 and battle.turn_order() == [0, 2, 1], "Opening BP and order")
	var attack: Dictionary = battle.act(GameConstants.BattleAction.ATTACK, 2, "", 1)
	_check.call(attack.effects.size() == 2 and battle.unit(2).hp == 258, "Boosted bow repeats full hits")
	_check.call(battle.unit(2).shield == 2 and battle.unit(0).bp == 0, "Weak attack removes one shield per hit")
	battle.enemy_step()
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.unit(0).bp == 0 and battle.unit(1).bp == 2, "Spending blocks exactly next recovery")
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(not battle.unit(1).defending, "Guard expires at next action")
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(battle.round_number == 3 and battle.unit(0).bp == 1, "BP recovers after abstaining")
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].atk = 1
	var guarded: BattleEngine = BattleEngine.new(source, 4, true)
	for i: int in range(20):
		if guarded.current_actor() == 2:
			guarded.enemy_step()
		else:
			guarded.act(GameConstants.BattleAction.DEFEND)
	_check.call(guarded.unit(0).bp == 5 and guarded.unit(1).bp == 5, "BP cap")


func _test_late_break_and_dead_targets() -> void:
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].max_shield = 1
	var battle: BattleEngine = BattleEngine.new(source, 7, true)
	battle.act(GameConstants.BattleAction.DEFEND)
	battle.enemy_step()
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash")
	_check.call(battle.turn_order() == [0, 1], "A late Break still cancels the next round")
	battle.act(GameConstants.BattleAction.DEFEND)
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.unit(2).actions_taken == 1 and battle.unit(2).shield == 1, "Late Break expires on schedule")
	source = _slimes.duplicate(true)
	source.foes[0].max_hp = 1
	battle = BattleEngine.new(source, 7, true)
	var event: Dictionary = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects.size() == 1 and event.effects[0].damage == 1, "Stop on lethal hit")
	_check.call(battle.turn_order() == [1, 3] and battle.act(GameConstants.BattleAction.ATTACK, 2).is_empty(), "Remove dead slots")


func _test_invalid_commands() -> void:
	var source: Dictionary = _boss.duplicate(true)
	source.heroes[0].stats.max_sp = 5
	source.skills.skill_iron_bash.sp_cost = 0
	var battle: BattleEngine = BattleEngine.new(source, 42)
	var actor: Dictionary = battle.unit(0)
	var before: Dictionary = battle.result()
	_check.call(battle.act(GameConstants.BattleAction.ESCAPE).is_empty(), "Boss escape is forbidden")
	_check.call(battle.act(GameConstants.BattleAction.ATTACK, -1).is_empty(), "Missing target")
	_check.call(battle.act(GameConstants.BattleAction.ATTACK, 1).is_empty(), "No friendly fire")
	_check.call(battle.act(GameConstants.BattleAction.ATTACK, 2, "", 2).is_empty(), "Insufficient BP")
	_check.call(battle.act(GameConstants.BattleAction.ATTACK, 2, "", -1).is_empty(), "Negative BP")
	_check.call(battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 1).is_empty(), "Insufficient SP")
	_check.call(battle.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash").is_empty(), "Wrong skill")
	_check.call(battle.act(GameConstants.BattleAction.ITEM, 1, "baked_small_fish").is_empty(), "Missing item")
	_check.call(battle.act(GameConstants.BattleAction.ITEM, 2, "roast_skewer").is_empty(), "Wrong item target")
	_check.call(battle.enemy_step().is_empty(), "Enemy cannot act early")
	_check.call(actor == battle.unit(0) and before == battle.result() and battle.current_actor() == 0, "Invalid actions must be atomic")


func _test_healing_and_items() -> void:
	var battle: BattleEngine = BattleEngine.new(_boss, 3, true)
	battle.act(GameConstants.BattleAction.DEFEND)
	var sweep: Dictionary = battle.enemy_step()
	_check.call(sweep.effects[0].damage == 23 and sweep.effects[1].damage == 37, "AoE uses each hero's DEF and guard")
	var heal: Dictionary = battle.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast", 1)
	_check.call(heal.effects[0].heal_hp == 23 and heal.effects[1].heal_hp == 37, "Party healing caps at max HP")
	_check.call(battle.unit(1).sp == 21 and battle.unit(1).bp == 0, "Healing costs charged once")
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].atk = 45
	var injured: BattleEngine = BattleEngine.new(source, 3, true)
	injured.act(GameConstants.BattleAction.ATTACK, 2)
	injured.enemy_step()
	heal = injured.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast", 1)
	_check.call(heal.effects[0].heal_hp == 74 and heal.effects[1].heal_hp == 74, "Healing uses the separate boost curve")
	var fish: BattleEngine = BattleEngine.new(_slimes, 1, true)
	fish.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	var item: Dictionary = fish.act(GameConstants.BattleAction.ITEM, 0, "baked_small_fish")
	_check.call(item.effects[0].heal_sp == 6 and fish.result().inventory.baked_small_fish == 1, "Restore SP, spend one item")


func _test_damage_edges() -> void:
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].def = 10000
	var wall: BattleEngine = BattleEngine.new(source, 3, true)
	var event: Dictionary = wall.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects[0].damage == 1 and event.effects[1].damage == 1, "High DEF minimum per hit")
	source.rules.critical_chance = 1
	source.foes[0].max_shield = 1
	wall = BattleEngine.new(source, 3)
	wall.act(GameConstants.BattleAction.ATTACK, 2)
	event = wall.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash", 1)
	_check.call(event.effects[0].critical and event.effects[0].damage == 1, "Apply minimum after crit, Boost, weakness and Break")
	source = _boss.duplicate(true)
	source.foes[0].max_shield = 1
	source.foes[0].weaknesses = ["wind", "bow"]
	var broken: BattleEngine = BattleEngine.new(source, 3, true)
	event = broken.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects[0].damage == 17 and event.effects[1].damage == 26, "Weakness applies once; Break buffs subsequent hits")
	source.rules.critical_chance = 1
	source.rules.variance = 0
	var crit: BattleEngine = BattleEngine.new(source, 3)
	event = crit.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(event.effects[0].critical and event.effects[0].damage == 42, "Critical damage multiplier")


func _test_defeat_and_escape() -> void:
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].atk = 1000
	var wipe: BattleEngine = BattleEngine.new(source, 5, true)
	wipe.act(GameConstants.BattleAction.DEFEND)
	wipe.enemy_step()
	_check.call(wipe.outcome == GameConstants.BattleOutcome.DEFEAT and wipe.current_actor() == -1, "Party wipe ends battle")
	_check.call(wipe.unit(0).hp == 0 and wipe.unit(1).hp == 0 and wipe.result().rewards.gold == 0, "No negative HP or payout")
	source = _slimes.duplicate(true)
	var normal: BattleEngine = BattleEngine.new(source, 5)
	_check.call(is_equal_approx(normal.escape_chance(), 0.71), "Escape uses living average SPD")
	source.rules.escape_max = 0
	source.rules.escape_min = 0
	var failed: BattleEngine = BattleEngine.new(source, 5)
	failed.act(GameConstants.BattleAction.ESCAPE)
	_check.call(failed.current_actor() == 1, "Failed escape spends turn")
	source.rules.escape_max = 1
	source.rules.escape_min = 1
	var escaped: BattleEngine = BattleEngine.new(source, 5)
	escaped.act(GameConstants.BattleAction.ESCAPE)
	_check.call(escaped.outcome == GameConstants.BattleOutcome.ESCAPED and escaped.result().rewards.exp == 0 and escaped.result().rewards.drops.is_empty(), "No escape rewards")


func _test_encounters() -> void:
	var first: Array[Dictionary] = _simulate(true, 99, false)
	_check.call(first == _simulate(true, 99, false), "Seeded actions and rewards must replay exactly")
	for boss: bool in [false, true]:
		var fixed: Array[Dictionary] = _simulate(boss, 0, true)
		var summary: Dictionary = fixed.back()
		if boss:
			_check.call(fixed[1].id == "heavy_sweep" and fixed[4].id == "wind_gust", "Rotate enemy skills on actual actions")
			_check.call(fixed[7].effects[0].damage == 112 and fixed[8].effects[0].damage == 63, "Boosted hits in Break")
		else:
			_check.call(summary.round == 2, "Two tutorial turns at nominal damage")
		var shortest: int = int(summary.round)
		var longest: int = shortest
		for battle_seed: int in range(64):
			var history: Array[Dictionary] = _simulate(boss, battle_seed, false)
			shortest = mini(shortest, int(history.back().round))
			longest = maxi(longest, int(history.back().round))
		print("Battle %s | fixed %d rounds | seeds 0..63: %d..%d rounds" % [
			"windmill_guardian" if boss else "windbell_slimes", summary.round, shortest, longest])


func _simulate(boss: bool, battle_seed: int, fixed: bool) -> Array[Dictionary]:
	var setup: Dictionary = _boss if boss else _slimes
	var battle: BattleEngine = BattleEngine.new(setup, battle_seed, fixed)
	var history: Array[Dictionary] = []
	var context: String = "boss=%s seed=%d fixed=%s" % [boss, battle_seed, fixed]
	var breaks: int = 0
	var boosted: bool = false
	for step: int in range(32):
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		var event: Dictionary
		if battle.current_actor() >= 2:
			event = battle.enemy_step()
		elif boss:
			event = _boss_action(battle)
		else:
			var target: int = 2 if battle.unit(2).hp > 0 else 3
			var skill: String = "skill_gale_shot" if battle.current_actor() == 0 else "skill_iron_bash"
			event = battle.act(GameConstants.BattleAction.SKILL, target, skill)
		if event.is_empty():
			_check.call(false, "Simulation stalled: " + context)
			break
		history.append(event)
		for effect: Dictionary in event.effects:
			if effect.get("break", false):
				breaks += 1
			_check.call(effect.get("hp", 0) >= 0 and effect.get("shield", 0) >= 0, "HP/shield bounds: " + context)
		boosted = boosted or event.boost > 0
	_check.call(battle.outcome == GameConstants.BattleOutcome.VICTORY and breaks > 0, "Must break and win: " + context)
	var summary: Dictionary = battle.result()
	history.append(summary)
	if boss:
		_check.call(boosted and summary.round >= 4 and summary.round <= 8, "Boss pacing: " + context)
		_check.call(summary.rewards == {"exp": 45, "gold": 80, "drops": {"old_gear": 1}}, "Boss rewards: " + context)
		_check.call(summary.inventory.roast_skewer == 1, "Exactly one skewer spent: " + context)
	else:
		_check.call(summary.rewards.drops.get("slime_gel") == 2, "One material for each defeated slime")
		_check.call(summary.round <= 4 and summary.rewards.exp == 28 and summary.rewards.gold == 32, "Slime pacing and rewards: " + context)
		for slot: int in [0, 1]:
			_check.call(battle.unit(slot).hp * 2 >= battle.unit(slot).max_hp, "Tutorial HP floor: " + context)
	_check.call(battle.act(GameConstants.BattleAction.DEFEND).is_empty() and battle.enemy_step().is_empty(), "Terminal action rejected")
	_check.call(summary == battle.result() and battle.next_order().is_empty(), "Terminal state and loot are stable")
	return history


func _boss_action(battle: BattleEngine) -> Dictionary:
	var raine: bool = battle.current_actor() == 0
	match battle.round_number:
		1:
			if raine:
				return battle.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
			return battle.act(GameConstants.BattleAction.ITEM, 0, "roast_skewer")
		2:
			return battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot" if raine else "skill_iron_bash")
		3:
			if raine:
				return battle.act(GameConstants.BattleAction.ATTACK, 2)
			return battle.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash", 2)
		_:
			if raine and battle.unit(0).bp >= 3:
				return battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 3)
			return battle.act(GameConstants.BattleAction.ATTACK, 2)


func _test_passives() -> void:
	var source: Dictionary = _slimes.duplicate(true)
	source.heroes[0].passives = {
		GameConstants.PASSIVE_OPENING_SURVEY: DataManager.get_item("cartographer_goggles").passive,
		GameConstants.PASSIVE_BREAK_PRIORITY: DataManager.get_item("green_wind_seal").passive,
	}
	source.known_weaknesses = {"wheat_slime": ["wind"]}
	var fight: BattleEngine = BattleEngine.new(source, 15, true)
	_check.call(fight.opening_reveal == "fire" and fight.result().known_weaknesses.wheat_slime.size() == 2, "Goggles reveal one unknown weakness")
	_check.call(source.known_weaknesses.wheat_slime == ["wind"], "Survey does not change source")
	source.known_weaknesses = fight.result().known_weaknesses
	var complete: BattleEngine = BattleEngine.new(source, 15, true)
	_check.call(complete.opening_reveal.is_empty(), "No duplicated discoveries")
	var hit: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 1)
	_check.call(hit.get("resonance", false) and fight.unit(0).bp == 1, "Break refunds BP after Boost")
	fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(fight.next_order().front() == 0, "Seal outranks defender in forecast")
	fight.enemy_step()
	_check.call(fight.current_actor() == 0 and fight.unit(0).bp == 1, "Seal priority and no normal recovery after Boost")
	source.foes.resize(1)
	source.foes[0].max_hp = 9999
	source.foes[0].max_shield = 1
	source.rules.bp_initial = source.rules.bp_cap
	fight = BattleEngine.new(source, 42, true)
	for step: int in range(20):
		if fight.round_number > 5:
			break
		if fight.current_actor() == 0:
			var turn: int = fight.round_number
			var event: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
			_check.call(event.get("resonance", false) == (turn in [1, 3]), "Seal triggers only on first two breaks")
		else:
			fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(fight.round_number == 6 and fight.unit(0).resonance_uses == 2 and fight.unit(0).bp == source.rules.bp_cap, "Two uses, BP cap and third break")
	_check.call(fight.current_actor() == 1, "No persistent priority after limit")


func _test_survey_opening() -> void:
	var longest: int = 0
	for battle_seed: int in range(64):
		var fight: BattleEngine = BattleEngine.new(_boss, battle_seed, false)
		fight.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
		fight.enemy_step()
		fight.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash")
		_check.call(fight.unit(2).shield == 3, "Fire strips one shield after survey")
		fight.act(GameConstants.BattleAction.ATTACK, 2, "", 2)
		_check.call(fight.unit(2).shield == 0 and fight.current_actor() == 1, "Three arrows break before the second sweep")
		fight.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash", 2)
		for step: int in range(6):
			if fight.outcome != GameConstants.BattleOutcome.ACTIVE:
				break
			if fight.current_actor() == 2:
				fight.enemy_step()
			else:
				fight.act(GameConstants.BattleAction.ATTACK, 2)
		longest = maxi(longest, fight.round_number)
		_check.call(fight.outcome == GameConstants.BattleOutcome.VICTORY and fight.unit(2).actions_taken == 1, "Survey and boost pacing, seed %d" % battle_seed)
	_check.call(longest <= 4, "Survey opener needs at most four rounds")
	print("Survey opener 64 seeds: guardian at most %d rounds" % longest)


func _test_direct_route() -> void:
	var shortest: int = 99
	var longest: int = 0
	var lowest: int = 999
	var most_actions: int = 0
	for battle_seed: int in range(64):
		var boss: Dictionary = _boss.duplicate(true)
		for setup: Dictionary in [_slimes, boss]:
			var fight: BattleEngine = BattleEngine.new(setup, battle_seed, false)
			for step: int in range(32):
				if fight.outcome != GameConstants.BattleOutcome.ACTIVE:
					break
				var slot: int = fight.current_actor()
				if slot >= 2:
					fight.enemy_step()
					continue
				var hero: Dictionary = fight.unit(slot)
				var skill: String = hero.skills[0]
				var target: int = 2 if fight.unit(2).hp > 0 else 3
				var boost: int = mini(2, hero.bp) if fight.round_number >= 3 else 0
				if hero.sp >= fight.skill_info(skill).sp_cost:
					fight.act(GameConstants.BattleAction.SKILL, target, skill, boost)
				else:
					fight.act(GameConstants.BattleAction.ATTACK, target, "", boost)
			_check.call(fight.outcome == GameConstants.BattleOutcome.VICTORY, "Direct route seed %d" % battle_seed)
			if setup.id == _slimes.id:
				for i: int in [0, 1]:
					boss.heroes[i].vitals = {"hp": fight.unit(i).hp, "sp": fight.unit(i).sp}
			else:
				shortest = mini(shortest, fight.round_number)
				longest = maxi(longest, fight.round_number)
				lowest = mini(lowest, mini(fight.unit(0).hp, fight.unit(1).hp))
				most_actions = maxi(most_actions, fight.unit(2).actions_taken)
	_check.call(shortest >= 2 and longest <= 5, "Reward breaking the guardian on the direct route")
	print("Direct route 64 seeds: guardian %d..%d rounds, lowest HP %d, at most %d enemy actions" % [shortest, longest, lowest, most_actions])
