extends RefCounted

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_test_combat_pace()
	_test_habitats()
	_test_rotations()
	_test_patrol_budget()
	_test_full_sweep()
	_test_short_route()
	_test_m5_entry_builds()
	GameState.reset_new_game()


func _fight(battle: BattleEngine) -> void:
	for step: int in 64:
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		var slot: int = battle.current_actor()
		if slot >= 2:
			battle.enemy_step()
			continue
		var skill: String = "skill_gale_shot" if slot == 0 else "skill_iron_bash"
		var target: int = 2
		while battle.unit(target).hp == 0:
			target += 1
		var boost: int = mini(3, battle.unit(slot).bp) if battle.unit(target).shield == 0 else 0
		if battle.act(GameConstants.BattleAction.SKILL, target, skill, boost).is_empty():
			battle.act(GameConstants.BattleAction.ATTACK, target, "", boost)
	_check.call(battle.outcome == GameConstants.BattleOutcome.VICTORY, "Win the gear budget encounter")


func _win(room: String, id: String, battle_seed: int = 0) -> void:
	GameState.set_current_room(room)
	var battle: BattleEngine = GameState.begin_battle(id, battle_seed)
	_check.call(battle != null, "Start " + id)
	if battle == null:
		return
	_fight(battle)
	_check.call(GameState.finish_battle(battle), "Collect " + id)


func _pay(keeper: String, id: String, action: GameConstants.ShopAction, rank: int = 0) -> void:
	GameState.set_current_room(DataManager.get_interactable(keeper).room)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(GameState.trade(keeper, id, action, 0, rank), "Fund " + id + " at " + keeper)
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)


func _buy_pair(keeper: String) -> void:
	_pay(keeper, "reed_bow", GameConstants.ShopAction.BUY)
	_pay(keeper, "riveted_shield", GameConstants.ShopAction.BUY)
	_check.call(GameState.equip("reed_bow", "raine") and GameState.equip("riveted_shield", "hilda"), "Wear purchased pair")


func _guardian() -> void:
	GameState.set_flag("flag_ruin_wind_puzzle_solved")
	GameState.set_flag("flag_roland_headed_to_ruin")
	_win("room_old_windmill_ruin", "windmill_guardian")
	GameState.apply_actions_batch(DataManager.get_dialogue("dlg_borrow_seal").actions)
	GameState.set_flag(GameConstants.SIGNED_PASS)


func _test_combat_pace() -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.inventory = {"reed_bow": 1, "riveted_shield": 1}
	save.equipped = {"reed_bow": "raine", "riveted_shield": "hilda"}
	GameState.from_save_dict(save)
	var road: float = _sample("road_thicket", 2.0, 2.5)
	_sample("windmill_guardian", 2.9, 3.1)
	save.world_minutes = 1320
	GameState.from_save_dict(save)
	_check.call(_sample("road_thicket", 2.5, 3.5) > road, "Night road costs more HP with the same equipment")
	save.world_minutes = 600
	save.flags.flag_prologue_seal_obtained = true
	save.flags.flag_prologue_completed = true
	save.party_exp = 45
	GameState.from_save_dict(save)
	var lion: float = _sample("cellar_lion", 2.9, 3.5)
	var kiln: float = _sample("canyon_kiln", 2.9, 3.5)
	var rail: float = _sample("canyon_rail", 4.0, 5.0)
	_sample("ember_colossus", 4.0, 5.0)
	save.world_minutes = 1320
	GameState.from_save_dict(save)
	_check.call(_sample("cellar_lion", 2.9, 3.5, true) > lion, "Same lion costs more HP at night")
	_check.call(_sample("canyon_kiln", 2.9, 3.5, true) > kiln, "Same kiln patrol costs more HP at night")
	_check.call(_sample("canyon_rail", 5.0, 6.0, true) > rail, "Same rail patrol costs more HP at night")
	_check.call(_sample("cellar_lion", 4.5, 5.5) > lion, "Night lion and owl")
	_check.call(_sample("canyon_kiln", 5.0, 5.6) > kiln, "Night kiln rocks and slag")
	_check.call(_sample("canyon_rail", 4.3, 5.0) > rail, "Night rail rocks and drake")


func _sample(id: String, minimum: float, maximum: float, same_roster: bool = false) -> float:
	var setup: Dictionary = GameState.get_battle_setup(id)
	if same_roster:
		setup.foes = DataManager.get_battle_setup(id, GameState.party_ids).foes
		GameState._apply_roaming_time(setup, "night")
	var rounds: float = 0.0
	var lost: float = 0.0
	for battle_seed: int in 64:
		var battle: BattleEngine = BattleEngine.new(setup, battle_seed)
		_fight(battle)
		rounds += battle.round_number
		for slot: int in 2:
			lost += setup.heroes[slot].stats.max_hp - battle.unit(slot).hp
	_check.call(rounds / 64 >= minimum and rounds / 64 <= maximum, "Starter gear pace " + id)
	print("Shop gear %s at %s over 64 seeds: %.2f rounds, %.1f HP lost" % [id, TownSchedule.clock(GameState.day_minute()), rounds / 64, lost / 64])
	return lost / 64


func _test_habitats() -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.party_exp = 2000
	save.flags.flag_prologue_seal_obtained = true
	save.flags.flag_ch1_completed = true
	save.inventory = {"cable_bow": 1, "vent_shield": 1}
	save.equipped = {"cable_bow": "raine", "vent_shield": "hilda"}
	save.gear_misses = {"reed_whistle": 4, "antler_bell": 4, "kiln_scale": 4}
	GameState.from_save_dict(save)
	for id: String in ["road_reeds", "ridge_post", "cellar_parcel", "cellar_moon", "meadow_swarm", "meadow_petals", "meadow_crown", "canyon_nest", "canyon_shell", "canyon_roost"]:
		var setup: Dictionary = GameState.get_battle_setup(id)
		for roll: int in 16:
			var battle := BattleEngine.new(setup, roll)
			_fight(battle)
			var loot: Dictionary = battle.result().rewards.drops
			for foe: Dictionary in setup.foes:
				_check.call(loot.has(foe.drops[0].id), "Collect guaranteed material " + foe.id)
		for room: Dictionary in DataManager.rooms.values():
			for marker: Dictionary in room.get("encounters", []):
				if marker.id == id:
					_win(room.id, id)
		var record: Dictionary = GameState.to_save_dict()
		record.vitals = {}
		GameState.from_save_dict(record)
		if id in ["meadow_swarm", "canyon_nest"]:
			_check.call("1 / 2" in GameState.room_hint(), "Habitat remembers first win after reload")
		if id in ["meadow_crown", "canyon_roost"]:
			_check.call(not GameState.encounter_ready(id) and "0 / 2" in GameState.room_hint(), "Rare win resets its trail")
	for gear: String in ["reed_whistle", "antler_bell", "kiln_scale"]:
		_check.call(GameState.get_item_count(gear) == 1 and GameState.equip(gear, "raine"), "Guaranteed wild accessory " + gear)


func _test_rotations() -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.party_exp = 6000
	save.flags.flag_prologue_seal_obtained = true
	save.flags.flag_ch1_completed = true
	for room: Dictionary in DataManager.rooms.values():
		save.current_room_id = room.id
		for marker: Dictionary in room.get("encounters", []):
			if not marker.has("patrol"):
				continue
			var base: Dictionary = DataManager.get_encounter(marker.id)
			var seen: Array = []
			for minute: int in [600, 1320]:
				for pick: int in base.rotation.night.size():
					save.world_minutes = minute
					save.patrol_picks = {marker.id: pick}
					GameState.from_save_dict(save)
					var pack: Dictionary = GameState.current_encounter(marker.id)
					_check.call(pack.enemies not in seen and pack.get("gear_drop") == base.get("gear_drop"), "Distinct habitat roster with stable gear " + marker.id)
					seen.append(pack.enemies)
					var setup: Dictionary = GameState.get_battle_setup(marker.id)
					_check.call(setup.foes.map(func(foe: Dictionary) -> String: return foe.id) == pack.enemies, "Battle matches patrol " + marker.id)
					_check_patrol_rewards(setup)
	GameState.reset_new_game()


func _check_patrol_rewards(setup: Dictionary) -> void:
	var battle := BattleEngine.new(setup, 3)
	_fight(battle)
	var rewards: Dictionary = battle.result().rewards
	var gold: int = 0
	var experience: int = 0
	for foe: Dictionary in setup.foes:
		gold += int(foe.gold_reward)
		experience += int(foe.exp_reward)
		_check.call(rewards.drops.has(foe.drops[0].id), "Actual monster materials " + foe.id)
	_check.call(rewards.exp == experience and rewards.gold == gold, "Roster pays its own rewards")


func _test_patrol_budget() -> void:
	GameState.reset_new_game()
	for id: String in ["windbell_slimes", "road_grass", "road_thicket"]:
		_win("room_windbell_road", id)
	_check.call(GameState.gold == 136 and GameState.get_item_count("iron_sand") == 2, "Road budget before the meadow")
	_buy_pair("npc_brann")
	for id: String in ["reed_bow", "riveted_shield"]:
		_pay("npc_brann", id, GameConstants.ShopAction.SERVICE, 1)
	_check.call(GameState.gold == 10 and not GameState.inventory.has("iron_sand"), "Both first ranks leave change")
	for id: String in ["meadow_breeze", "meadow_swarm"]:
		_win("room_bell_meadow", id)
	GameState.set_current_room("room_red_anvil")
	var full: Dictionary = GameState.shop_quote("npc_brann", "reed_bow", GameConstants.ShopAction.SERVICE, 3)
	_check.call(not String(full.reason).is_empty(), "Four patrols leave the final rank for later")
	_pay("npc_brann", "reed_bow", GameConstants.ShopAction.SERVICE, 2)
	_check.call(GameState.gold == 36 and not GameState.inventory.has("iron_sand"), "Four patrols unlock one improved affix")
	_pay("inn_west_bed", "", GameConstants.ShopAction.REST)
	_guardian()
	_check.call(GameState.gold == 116, "Carry unspent gold through the guardian")


func _test_full_sweep() -> void:
	var minimum: int = 999
	var maximum: int = 0
	var total: int = 0
	var weapons: int = 0
	for route: int in 64:
		GameState.reset_new_game()
		var first: int = route * 7
		_win("room_windbell_road", "road_grass", first)
		_win("room_windbell_road", "road_thicket", first + 1)
		_win("room_bell_meadow", "meadow_breeze", first + 2)
		_win("room_bell_meadow", "meadow_swarm", first + 3)
		_buy_pair("npc_brann")
		_pay("npc_brann", "reed_bow", GameConstants.ShopAction.SERVICE, 2)
		_pay("inn_west_bed", "", GameConstants.ShopAction.REST)
		_win("room_bell_meadow", "meadow_tusks", first + 4)
		_win("room_old_windmill_ruin", "ridge_watch", first + 5)
		_win("room_old_windmill_ruin", "ridge_stores", first + 6)
		var sand: int = GameState.get_item_count("iron_sand") + 3
		minimum = mini(minimum, sand)
		maximum = maxi(maximum, sand)
		total += sand
		weapons += GameState.get_item_count("thorn_bow") + GameState.get_item_count("honey_shield")
		_check.call(sand >= 7 and GameState.gold == 106, "Guaranteed income after two purchases and the bow upgrade")
		_pay("npc_brann", "reed_bow", GameConstants.ShopAction.SERVICE, 3)
		_check.call(GameState.gold == 46 and GameState.get_item_count("iron_sand") == sand - 7, "One max weapon without repeats or material purchases")
	print("Greenfield 64 sweeps: iron %d..%d mean %.2f, %d weapon drops" % [minimum, maximum, total / 64.0, weapons])


func _test_short_route() -> void:
	GameState.reset_new_game()
	_guardian()
	_check.call(GameState.gold == 130 and GameState.get_item_count("iron_sand") == 0, "Shortest signed route")
	GameState.set_current_room("room_copper_forge")
	GameState.record_default_inspection("copper_bellows")
	_buy_pair("copper_anvil")
	_pay("copper_anvil", "reed_bow", GameConstants.ShopAction.REFORGE)
	_pay("copper_anvil", "iron_sand", GameConstants.ShopAction.BUY)
	_pay("copper_anvil", "riveted_shield", GameConstants.ShopAction.SERVICE, 1)
	_check.call(GameState.gold == 0 and GameState.item_info("reed_bow").passive.value == 7 and GameState.item_info("riveted_shield").passive.value == 5, "Free first craft and one shield rank fit the rescue budget")
	_pay("inn_west_bed", "", GameConstants.ShopAction.REST)
	GameState.set_flag("flag_ch1_valve")
	GameState.set_flag("flag_ch1_brace")
	_win("room_ember_hall", "ember_colossus")
	GameState.set_flag("flag_ch1_completed")
	for id: String in ["canyon_kiln", "canyon_rail"]:
		_pay("inn_west_bed", "", GameConstants.ShopAction.REST)
		_win("room_ember_hall", id)
	_check.call(GameState.gold == 313 and GameState.get_item_count("iron_sand") == 3, "Colossus and two ore patrols")
	_pay("copper_anvil", "reed_bow", GameConstants.ShopAction.SERVICE, 2)
	_check.call(GameState.gold == 273 and not GameState.inventory.has("iron_sand"), "Ore loop funds two ranks without buying iron")


func _fight_build(battle: BattleEngine, build_name: String) -> void:
	for step: int in 64:
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		var slot: int = battle.current_actor()
		if slot >= 2:
			battle.enemy_step()
			continue
		var alive_foes: int = 0
		var target: int = -1
		for foe_slot: int in range(2, battle.result().units.size()):
			if battle.unit(foe_slot).hp > 0:
				alive_foes += 1
				if target < 0:
					target = foe_slot
		var unit: Dictionary = battle.unit(slot)
		var broken: bool = battle.unit(target).shield == 0
		var boost: int = mini(3, unit.bp) if broken else 0
		var skill: String = "skill_gale_shot" if slot == 0 else "skill_iron_bash"
		var use_target: int = target
		if build_name == "break_burst":
			if slot == 0 and alive_foes > 1 and not broken:
				skill = "skill_fork_arrow"
				use_target = -1
			elif slot == 1 and not broken and unit.hp * 10 < unit.max_hp * 7:
				skill = "skill_pan_flip"
		elif build_name == "synergy_sustain":
			if slot == 1 and not broken and (battle.unit(0).hp * 2 < battle.unit(0).max_hp or unit.hp * 2 < unit.max_hp):
				skill = "skill_skillet_feast"
				use_target = -1
				boost = mini(1, unit.bp)
		elif build_name == "advanced_tactics":
			if slot == 1 and battle.round_number == 1 and battle.unit(0).hp > 0:
				skill = "skill_cover"
				use_target = 0
				boost = 0
			elif slot == 0 and battle.round_number == 1 and alive_foes > 1:
				skill = "skill_redirect"
		if battle.act(GameConstants.BattleAction.SKILL, use_target, skill, boost).is_empty():
			battle.act(GameConstants.BattleAction.ATTACK, target, "", boost)
	_check.call(battle.outcome == GameConstants.BattleOutcome.VICTORY, "Win M5 encounter with build " + build_name)


func _verify_m5_build(save: Dictionary, route: Dictionary, build: Dictionary) -> void:
	GameState.from_save_dict(save)
	var r_ranks: Dictionary = build.raine_ranks.duplicate()
	var r_worn: Array = build.raine_worn.duplicate()
	var h_ranks: Dictionary = build.hilda_ranks.duplicate()
	var h_worn: Array = build.hilda_worn.duplicate()
	if route.points == 6 and build.name == "break_burst":
		r_ranks["skill_fork_arrow"] = 2
		r_ranks["rangefinder"] = 1
		r_worn = ["rangefinder", "familiar"]
		h_ranks["skill_pan_flip"] = 2
		h_ranks["warmth"] = 1
		h_worn = ["warmth", "banked"]
	_check.call(GameState.set_study("raine", r_ranks, r_worn), "Apply M5 Raine build %s on %s" % [build.name, route.name])
	_check.call(GameState.set_study("hilda", h_ranks, h_worn), "Apply M5 Hilda build %s on %s" % [build.name, route.name])
	if route.points == 4 or build.name == "break_burst":
		_check.call(GameState.study_plan("raine").left == 0 and GameState.study_plan("hilda").left == 0, "Exact point spend for %s/%s" % [route.name, build.name])
	var setup: Dictionary = GameState.get_battle_setup("ember_colossus")
	var rounds: float = 0.0
	var lost: float = 0.0
	for battle_seed: int in 64:
		var battle: BattleEngine = BattleEngine.new(setup, battle_seed)
		_fight_build(battle, build.name)
		_check.call(battle.round_number <= 7, "M5 colossus pace %s/%s seed %d" % [route.name, build.name, battle_seed])
		rounds += battle.round_number
		for slot: int in 2:
			lost += setup.heroes[slot].stats.max_hp - battle.unit(slot).hp
	print("M5 %s / %s -> colossus 64 seeds: %.2f rounds, %.1f HP lost" % [route.name, build.name, rounds / 64.0, lost / 64.0])
	for patrol: String in ["canyon_kiln", "canyon_rail"]:
		var psetup: Dictionary = GameState.get_battle_setup(patrol)
		for pseed: int in 16:
			var pbattle: BattleEngine = BattleEngine.new(psetup, pseed)
			_fight_build(pbattle, build.name)
			_check.call(pbattle.round_number <= 7, "M5 patrol %s %s/%s" % [patrol, route.name, build.name])


func _test_m5_entry_builds() -> void:
	var routes: Array[Dictionary] = [
		{"name": "main_only", "exp": 45, "bell": false, "level": 4, "current": 0, "points": 4},
		{"name": "with_slimes", "exp": 73, "bell": false, "level": 4, "current": 28, "points": 4},
		{"name": "full_six", "exp": 207, "bell": false, "level": 4, "current": 162, "points": 4},
		{"name": "full_six_bell", "exp": 207, "bell": true, "level": 5, "current": 28, "points": 6},
	]
	var builds: Array[Dictionary] = [
		{
			"name": "break_burst",
			"raine_ranks": {"skill_fork_arrow": 1, "familiar": 1},
			"raine_worn": ["familiar"],
			"hilda_ranks": {"skill_pan_flip": 1, "banked": 1},
			"hilda_worn": ["banked"],
		},
		{
			"name": "synergy_sustain",
			"raine_ranks": {"skill_gale_shot": 2, "skill_survey_eye": 2, "co_draw": 1, "ink": 1},
			"raine_worn": ["co_draw", "ink"],
			"hilda_ranks": {"skill_iron_bash": 2, "skill_skillet_feast": 2, "apron": 1, "extra": 1},
			"hilda_worn": ["apron", "extra"],
		},
		{
			"name": "advanced_tactics",
			"raine_ranks": {"skill_redirect": 1, "familiar": 1, "relay": 1},
			"raine_worn": ["familiar", "relay"],
			"hilda_ranks": {"skill_cover": 1, "banked": 1, "apron": 1},
			"hilda_worn": ["banked", "apron"],
		},
	]
	for route: Dictionary in routes:
		GameState.reset_new_game()
		var save: Dictionary = GameState.to_save_dict()
		save.party_exp = int(route.exp)
		save.flags.flag_prologue_seal_obtained = true
		save.flags.flag_prologue_completed = true
		save.flags.flag_ch1_valve = true
		save.flags.flag_ch1_brace = true
		save.flags.flag_ch1_completed = true
		if route.bell:
			save.flags.flag_meadow_home = true
		save.inventory = {"reed_bow": 1, "riveted_shield": 1}
		save.equipped = {"reed_bow": "raine", "riveted_shield": "hilda"}
		save.current_room_id = "room_ember_hall"
		GameState.from_save_dict(save)
		for actor: String in ["raine", "hilda"]:
			var g: Dictionary = GameState.progression(actor)
			_check.call(g.stats.level == route.level and g.current == route.current and g.points == route.points, "M5 entry %s %s level/EXP/points" % [route.name, actor])
		for build: Dictionary in builds:
			_verify_m5_build(save, route, build)
