extends RefCounted

const ROOM: String = "room_bell_meadow"
const FIGHTS: Array[String] = ["meadow_flock", "meadow_orchard", "meadow_mail", "meadow_nest"]

var _check: Callable


func run(parent: Node, check: Callable) -> void:
	_check = check
	GameState.reset_new_game()
	GameState.set_current_room(ROOM)
	var map: WorldMap = preload("res://scenes/world/world_map.tscn").instantiate()
	parent.add_child(map)
	await parent.get_tree().physics_frame
	var progress: int = GameState.get_region_progress("greenfield")
	for id: String in ["lina", "mira", "finn", "tov"]:
		var npc: String = "npc_" + id
		_check.call(map.entities_layer.has_node("Npc_" + npc), "Meadow NPC " + id)
		var spec: Dictionary = DataManager.get_npc(npc)
		var frames: SpriteFrames = DataManager.load_sprite_frames(spec.sprite_frames)
		for dir: String in ["down", "up", "left", "right"]:
			_check.call(frames.has_animation("idle_" + dir), "Meadow idle " + id + dir)
		_check.call(DataManager.get_portrait_texture(id).resource_path == spec.portrait, "Portrait " + id)
		_check.call(GameState.resolve_default_interaction(npc).stage_index == 0, "First meeting " + id)
		var result: Dictionary = GameState.resolve_path_action(npc, "inspect")
		_check.call(result.success, "Inspect " + id)
		GameState.apply_actions_batch(result.actions)
		_check.call("codex_" + id in GameState.unlocked_codex, "Inspect reveals " + id)
	_check.call(GameState.get_region_progress("greenfield") == progress, "Side story preserves exploration budget")
	for marker: Dictionary in DataManager.get_room(ROOM).npcs:
		var resident: Interactable = map.entities_layer.get_node("Npc_" + marker.npc_id)
		var query := PhysicsShapeQueryParameters2D.new()
		query.collision_mask = GameConstants.COLLISION_LAYER_WORLD_SOLID
		query.shape = resident.solid_shape.shape
		query.transform = resident.solid_shape.global_transform
		query.exclude = [resident.get_node("SolidBody").get_rid()]
		query.motion = Vector2(marker.pace_x, 0)
		var space: PhysicsDirectSpaceState2D = map.get_world_2d().direct_space_state
		_check.call(space.cast_motion(query)[0] == 1.0, "Meadow walk avoids solids " + marker.npc_id)
	var walking: Dictionary = {}
	for i: int in 160:
		map._physics_process(0.05)
		for id: String in ["lina", "mira", "finn", "tov"]:
			var person: Interactable = map.entities_layer.get_node("Npc_npc_" + id)
			if person.anim_sprite.animation.begins_with("walk_"):
				walking[id] = true
	_check.call(walking.size() == 4, "All four meadow residents take steps near their stations")
	for fight: String in FIGHTS:
		_check.call(map.entities_layer.has_node("Enemy_" + fight), "Field marker " + fight)
		for seed_id: int in range(16):
			var battle: BattleEngine = BattleEngine.new(GameState.get_battle_setup(fight), seed_id)
			_win(battle, fight)
	map.queue_free()
	await parent.get_tree().process_frame
	_test_ridge_patrols()
	_test_multi_level_reward()
	_test_cellar()
	_test_gear_streak()
	_test_field_loot()
	_test_patrol_picks()
	_test_repeatable_fights()
	_play_branch(0)
	_play_branch(1)
	GameState.reset_new_game()
	print("Chimes: four encounters x 16 seeds, both endings and reload passed")


func _win(battle: BattleEngine, fight: String) -> void:
	for turn: int in range(48):
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		var actor: Dictionary = battle.unit(battle.current_actor())
		if actor.enemy:
			battle.enemy_step()
			continue
		var target: int = 2
		while battle.unit(target).hp == 0:
			target += 1
		if actor.id == "raine" and actor.sp >= 6 and battle.unit(target).shield >= 2:
			battle.act(GameConstants.BattleAction.SKILL, target, "skill_gale_shot")
		else:
			battle.act(GameConstants.BattleAction.ATTACK, target, "", mini(actor.bp, GameConstants.EX_BP))
	_check.call(battle.outcome == GameConstants.BattleOutcome.VICTORY, "Defeat " + fight)


func _cellar_rounds(id: String, seed_id: int) -> int:
	var battle: BattleEngine = GameState.begin_battle(id, seed_id)
	_check.call(battle != null, "Ready for " + id)
	if battle == null:
		return 0
	_win(battle, id)
	_check.call(GameState.finish_battle(battle) and not GameState.finish_battle(battle), "Single payout for " + id)
	var soup: Dictionary = GameState.resolve_default_interaction("cellar_soup").entry
	GameState.apply_actions_batch(soup.actions)
	_check.call(GameState.vitals.is_empty(), "Soup restores the party between patrols")
	return battle.round_number


func _escape_hare() -> void:
	var battle: BattleEngine = GameState.begin_battle("cellar_star", 19)
	if battle == null:
		_check.call(false, "Hare available after reload")
		return
	for turn: int in 24:
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		if battle.unit(battle.current_actor()).enemy:
			battle.enemy_step()
		else:
			battle.act(GameConstants.BattleAction.ESCAPE)
	_check.call(battle.outcome == GameConstants.BattleOutcome.ESCAPED, "Hare allows retreat")
	_check.call(GameState.finish_battle(battle) and GameState.encounter_ready("cellar_star"), "Retreat keeps the rare encounter")


func _test_multi_level_reward() -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.current_room_id = "room_wind_cellar"
	save.lure_counts = {"cellar_star": 3}
	GameState.from_save_dict(save)
	var payouts: Array[Array] = []
	var capture: Callable = func(changes: Array[Dictionary]) -> void: payouts.append(changes)
	EventBus.party_leveled.connect(capture)
	_cellar_rounds("cellar_star", 0)
	EventBus.party_leveled.disconnect(capture)
	_check.call(payouts.size() == 1 and payouts[0].size() == 2, "One pair of growth snapshots for a two-level victory")
	if payouts.size() == 1:
		for change: Dictionary in payouts[0]:
			_check.call(change.before.stats.level == 3 and change.after.stats.level == 5 and change.after.current == 49, "Hare carries both levels and leftover EXP")
			_check.call(change.after.points - change.before.points == 3 and change.after.bonuses.atk == 1, "Two levels and the bonus study point are awarded once")


func _test_cellar() -> void:
	GameState.reset_new_game()
	GameState.set_current_room(ROOM)
	for roll: int in 32:
		_win(BattleEngine.new(GameState.get_battle_setup("meadow_tusks"), roll), "Lv.3 optional boar")
	var save: Dictionary = GameState.to_save_dict()
	save.current_room_id = "room_wind_cellar"
	save.flags.flag_prologue_seal_obtained = true
	save.party_exp = 45
	save.erase("lure_counts")
	GameState.from_save_dict(save)
	_check.call("0 / 3" in GameState.room_hint() and GameState.begin_battle("cellar_star", 0) == null, "Legacy save starts without a hare")
	var start: Dictionary = GameState.get_battle_setup("canyon_kiln")
	var lion: Dictionary = GameState.get_battle_setup("cellar_lion")
	for roll: int in 32:
		_win(BattleEngine.new(lion, roll), "Lv.4 optional lion")
	var first: int = 0
	var last: int = 0
	var expected_exp: int = 45
	for cycle: int in 10:
		for id: String in ["cellar_lion", "cellar_grain", "cellar_watch", "cellar_star"]:
			for member: String in GameState.current_encounter(id).enemies:
				expected_exp += int(DataManager.enemies[member].exp_reward)
		last = _cellar_rounds("cellar_lion", 14)
		if cycle == 0:
			first = last
		_cellar_rounds("cellar_grain", cycle)
		GameState.from_save_dict(GameState.to_save_dict())
		_check.call("2 / 3" in GameState.room_hint() and not GameState.encounter_ready("cellar_star"), "Two wins survive reload")
		_cellar_rounds("cellar_watch", cycle)
		GameState.from_save_dict(GameState.to_save_dict())
		_check.call("北厅" in GameState.room_hint() and GameState.encounter_ready("cellar_star"), "Third win calls the hare")
		if cycle == 0:
			_escape_hare()
		_cellar_rounds("cellar_star", cycle)
		_check.call("0 / 3" in GameState.room_hint() and not GameState.encounter_ready("cellar_star"), "Hare resets the trail")
		var growth: Dictionary = GameState.progression("raine")
		_check.call(GameState.party_exp == expected_exp and growth.stats.level == [6, 8, 10, 11, 12, 13, 14, 15, 16, 16][cycle], "Cellar level after circuit %d" % (cycle + 1))
		save = GameState.to_save_dict()
		save.world_minutes += 18
		GameState.from_save_dict(save)
	_check.call(GameState.party_exp == expected_exp and expected_exp > 45 + 10 * 874 and GameState.bestiary_entry("star_hare").defeated == 10, "Full XP and one rare per circuit")
	_check.call(GameState.flags.keys() == ["flag_prologue_seal_obtained"] and last < first, "Training shortens the fight without advancing the story")
	GameState.set_current_room("room_ember_hall")
	var veteran: Dictionary = GameState.get_battle_setup("canyon_kiln")
	var archer: Dictionary = veteran.heroes[0].stats
	_check.call(archer.level == 16 and archer.atk > start.heroes[0].stats.atk and veteran.foes == start.foes, "Carry levels into a fixed-strength canyon")
	print("Cellar: ten circuits to Lv.%d, lion %d to %d rounds, %d EXP" % [archer.level, first, last, expected_exp])


func _test_ridge_patrols() -> void:
	GameState.reset_new_game()
	GameState.set_current_room("room_old_windmill_ruin")
	var initial_gold: int = GameState.gold
	for id: String in ["ridge_watch", "ridge_stores"]:
		var setup: Dictionary = GameState.get_battle_setup(id)
		_check.call(setup.can_escape and setup.heroes[0].stats.level == 3, "Ridge patrol is optional before the bridge " + id)
		for roll: int in 64:
			_win(BattleEngine.new(setup, roll), id)
		var fight: BattleEngine = GameState.begin_battle(id, 12)
		_check.call(fight != null, "Patrol does not need a lowered bridge " + id)
		if fight == null:
			return
		_win(fight, id)
		_check.call(GameState.finish_battle(fight) and not GameState.finish_battle(fight), "One ridge payout " + id)
		var save: Dictionary = GameState.to_save_dict()
		GameState.from_save_dict(save)
		_check.call(not GameState.encounter_ready(id) and GameState.flags.is_empty(), "Cooldown without story progress " + id)
		_check.call(setup.foes[0].codex_id in GameState.unlocked_codex, "Ridge bestiary survives reload " + id)
	_check.call(GameState.party_exp == 49 and GameState.gold == initial_gold + 52, "Both ridge patrols pay separately")
	_check.call(GameState.get_item_count("iron_sand") == 2 and GameState.get_item_count("tough_fiber") == 1 and GameState.get_item_count("wind_dust") == 1, "Ridge materials")
	var later: Dictionary = GameState.to_save_dict()
	later.world_minutes += 30
	GameState.from_save_dict(later)
	_check.call(GameState.encounter_ready("ridge_stores") and not GameState.encounter_ready("ridge_watch"), "Independent ridge clocks")
	later.world_minutes += 6
	GameState.from_save_dict(later)
	_check.call(GameState.encounter_ready("ridge_watch") and GameState.current_encounter("windmill_guardian").is_empty(), "Patrol respawns while the bridge remains closed")


func _test_gear_streak() -> void:
	GameState.reset_new_game()
	GameState.set_current_room("room_windbell_road")
	var save: Dictionary = GameState.to_save_dict()
	save.erase("gear_misses")
	GameState.from_save_dict(save)
	_check.call(GameState.get_battle_setup("road_grass").get("gear_misses") == 0, "Old saves start without missed drops")
	save.gear_misses = {"wheat_pendant": 3, "thorn_bow": 2, "unknown": 1, "reed_bow": 1, "fluff_knot": 1.5, "honey_shield": 5, "route_pin": 1}
	save.inventory.route_pin = 1
	GameState.from_save_dict(save)
	_check.call(GameState.to_save_dict().get("gear_misses") == {"wheat_pendant": 3, "thorn_bow": 2}, "Keep only whole, valid miss counts for missing field gear")
	var setup: Dictionary = GameState.get_battle_setup("road_grass")
	var seed_id: int = 0
	for trial: int in 32:
		var probe: BattleEngine = BattleEngine.new(setup, trial)
		_win(probe, setup.id)
		if not probe.result().rewards.has("gear"):
			seed_id = trial
			break
	var battle: BattleEngine = GameState.begin_battle(setup.id, seed_id)
	_win(battle, setup.id)
	_check.call(battle.result().rewards.get("gear_remaining") == 1 and GameState.get_battle_setup("ridge_stores").get("gear_misses") == 3, "Result previews the guarantee without claiming")
	_check.call(GameState.finish_battle(battle) and not GameState.finish_battle(battle), "Count one miss per victory")
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(GameState.to_save_dict())))
	GameState.set_current_room("room_old_windmill_ruin")
	_check.call(GameState.get_battle_setup("ridge_stores").get("gear_misses") == 4, "Same equipment shares progress across locations and reload")
	var ridge: BattleEngine = GameState.begin_battle("ridge_stores", 12)
	_win(ridge, "ridge_stores")
	_check.call(GameState.finish_battle(ridge) and GameState.get_item_count("wheat_pendant") == 1 and GameState.to_save_dict().get("gear_misses") == {"thorn_bow": 2}, "Acquiring the pendant clears its counter alone")


func _test_field_loot() -> void:
	GameState.reset_new_game()
	GameState.set_current_room("room_windbell_road")
	var sand: int = 0
	var best: int = -1
	for tier: int in [-1, 0, 2, 1, 2]:
		var setup: Dictionary = GameState.get_battle_setup("road_thicket")
		var chosen: int = -1
		for trial: int in range(512):
			var probe: BattleEngine = BattleEngine.new(setup, trial)
			_win(probe, setup.id)
			if probe.result().rewards.get("gear", {}).get("tier", -1) == tier:
				chosen = trial
				break
		_check.call(chosen >= 0, "Find seed for tier %d" % tier)
		if chosen < 0:
			return
		var fight: BattleEngine = GameState.begin_battle(setup.id, chosen)
		_win(fight, setup.id)
		var rewards: Dictionary = fight.result().rewards
		_check.call(rewards.get("gear", {}).get("tier", -1) == tier, "Seed reproduces the loot roll")
		sand += 3 if best >= 0 else 1
		best = maxi(tier, best)
		_check.call(GameState.finish_battle(fight) and not GameState.finish_battle(fight), "Loot claimed once")
		_check.call(GameState.get_item_count("iron_sand") == sand and GameState.get_item_count("thorn_bow") == int(best >= 0), "Duplicates return material, never a second copy")
		if tier == 0:
			_check.call(GameState.equip("thorn_bow", "raine"), "Wear the ordinary bow")
		var save: Dictionary = GameState.to_save_dict()
		if tier == 0:
			save.enhancements = {"thorn_bow": 1}
		save.world_minutes = save.respawn_at[setup.id]
		GameState.from_save_dict(JSON.parse_string(JSON.stringify(save)))
		if best >= 0:
			_check.call(GameState.equipped_stats("raine").atk == GameState.progression("raine").stats.atk + 4 + best and GameState.equipped.thorn_bow == "raine", "Keep highest quality and equipped owner through reload")
	_check.call(GameState.item_info("thorn_bow").quality == "稀有" and DataManager.get_item("thorn_bow").passive.value == 3, "Grade only affects the owned copy")
	var corrupt: Dictionary = GameState.to_save_dict()
	corrupt.grades = {"thorn_bow": 99, "iron_sand": 2, "missing": 1}
	GameState.from_save_dict(corrupt)
	_check.call(GameState.to_save_dict().grades.is_empty() and GameState.equipped_stats("raine").atk == GameState.progression("raine").stats.atk + 4, "Discard invalid or orphan grades")


func _test_patrol_picks() -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.current_room_id = "room_windbell_road"
	save.world_minutes = 1320
	save.party_exp = 6000
	save.patrol_picks = {"missing": 1, "road_reeds": 1.5, "road_grass": 3, "road_thicket": 1, "windbell_slimes": 1}
	GameState.from_save_dict(save)
	_check.call(GameState.to_save_dict().patrol_picks == {"road_thicket": 1}, "Ignore invalid or obsolete patrol choices")
	_check.call(DataManager.get_encounter("road_grass", "night", -1).is_empty() and DataManager.get_encounter("road_grass", "day", 3).is_empty(), "Invalid pick rejected")
	var battle: BattleEngine = GameState.begin_battle("road_grass", 3)
	_win(battle, "Night mole")
	_check.call(GameState.finish_battle(battle) and GameState.bestiary_entry("mail_mole").defeated == 1, "Actual companion recorded")
	_check.call("codex_mail_mole" in GameState.unlocked_codex, "Actual companion unlocks codex")
	save.erase("patrol_picks")
	GameState.from_save_dict(save)
	_check.call(GameState.current_encounter("road_grass").enemies == ["wheat_slime", "mail_mole"], "Old saves use initial night lineup")


func _test_repeatable_fights() -> void:
	GameState.reset_new_game()
	var expected_exp: int = 0
	var initial_gold: int = GameState.gold
	var expected_gold: int = initial_gold
	for area: String in ["room_windbell_road", ROOM]:
		GameState.set_current_room(area)
		for marker: Dictionary in DataManager.get_room(area).encounters:
			if marker.id not in ["road_grass", "road_thicket", "meadow_breeze", "meadow_swarm"]:
				continue
			var previous: Array = []
			for cycle: int in range(2):
				var encounter: Dictionary = GameState.current_encounter(marker.id)
				_check.call(previous != encounter.enemies, "New lineup after cooldown " + marker.id)
				previous = encounter.enemies
				var battle: BattleEngine = GameState.begin_battle(marker.id, cycle)
				_check.call(battle != null, "Ready to roam " + marker.id)
				if battle == null:
					return
				_win(battle, marker.id)
				var drops: Dictionary = battle.result().rewards.drops
				for foe: String in encounter.enemies:
					for drop: Dictionary in DataManager.get_enemy(foe).drops:
						if drop.chance == 1.0:
							_check.call(drops.get(drop.id, 0) >= encounter.enemies.count(foe), "Every field enemy gives its own reagent " + foe)
					expected_exp += int(DataManager.get_enemy(foe).exp_reward)
					expected_gold += int(DataManager.get_enemy(foe).gold_reward)
				_check.call(GameState.finish_battle(battle) and not GameState.finish_battle(battle), "Each fresh patrol pays once")
				_check.call(GameState.party_exp == expected_exp and GameState.gold == expected_gold and GameState.flags.is_empty(), "Wild rewards never write quest flags")
				var save: Dictionary = GameState.to_save_dict()
				save.world_minutes += encounter.respawn_minutes - 0.5
				GameState.from_save_dict(save)
				_check.call(not GameState.encounter_ready(marker.id), "Wait the entire interval")
				save.world_minutes += 0.5
				GameState.from_save_dict(save)
	_check.call(GameState.party_exp == expected_exp and expected_exp >= 256 and expected_exp <= 278 and GameState.progression("raine").stats.level == 4, "Level up before the guardian with two circuits")
	_check.call(not GameState.encounter_ready("unknown"), "Unknown encounters stay unavailable")
	_check.call(GameState.gold == expected_gold and expected_gold - initial_gold >= 255 and expected_gold - initial_gold <= 284, "Two rounds pay for both outfits")
	_test_guardian_gear(expected_gold)


func _test_guardian_gear(initial_gold: int) -> void:
	for keeper: String in ["npc_brann", "npc_iris"]:
		GameState.set_current_room(DataManager.get_interactable(keeper).room)
		GameState.set_ui_mode(GameConstants.UIMode.SHOP)
		for id: String in DataManager.get_shop(keeper).goods:
			_check.call(GameState.trade(keeper, id, GameConstants.ShopAction.BUY), "Buy with field rewards " + id)
		GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	_check.call(GameState.gold == initial_gold - 178, "Paired outfits cost 178 G")
	_check.call(GameState.equip("reed_bow", "raine") and GameState.equip("quilt_band", "raine"), "Protect the archer")
	_check.call(GameState.equip("riveted_shield", "hilda") and GameState.equip("iron_wrist", "hilda"), "Boost the shield bearer")
	GameState.set_current_room(DataManager.get_interactable("inn_west_bed").room)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(GameState.trade("inn_west_bed", "", GameConstants.ShopAction.REST, 0), "Recover before fighting the guardian")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
	var archer: Dictionary = setup.heroes[0].stats
	var guard: Dictionary = setup.heroes[1].stats
	_check.call(archer.atk == 24 and archer.def == 13 and guard.atk == 21 and guard.def == 25, "Level and both outfits apply before the seal")
	for battle_seed: int in range(16):
		_win(BattleEngine.new(setup, battle_seed), "guardian after field training")


func _play_branch(branch: int) -> void:
	GameState.reset_new_game()
	GameState.set_current_room(ROOM)
	var order: Array = FIGHTS.duplicate()
	if branch == 1:
		order.reverse()
	for fight: String in order:
		var battle: BattleEngine = GameState.begin_battle(fight, branch)
		_check.call(battle != null, "Encounter starts " + fight)
		if battle == null:
			return
		_win(battle, fight)
		_check.call(GameState.finish_battle(battle), "Settle " + fight)
		_check.call(GameState.begin_battle(fight, 0) == null, "No duplicate " + fight)
		for foe: String in DataManager.get_encounter(fight).enemies:
			_check.call(DataManager.get_enemy(foe).codex_id in GameState.unlocked_codex, "Register " + foe)
	for npc: String in ["npc_finn", "npc_mira", "npc_lina"]:
		_check.call(not GameState.resolve_default_interaction("npc_tov").entry.has("choices"), "Wait for testimony")
		var entry: Dictionary = GameState.resolve_default_interaction(npc).entry
		GameState.apply_actions_batch(entry.get("actions", []))
		_check.call(not GameState.resolve_default_interaction(npc).entry.has("actions"), "Single reward " + npc)
	var ending: Dictionary = GameState.resolve_default_interaction("npc_tov").entry
	_check.call(ending.get("choices", []).size() == 2, "Two ways to hang the bell")
	if not ending.has("choices"):
		return
	var before_bell: Dictionary = {}
	for npc: String in ["npc_lina", "npc_mira", "npc_finn"]:
		before_bell[npc] = GameState.resolve_default_interaction(npc).entry.lines
	var before: int = GameState.gold
	GameState.apply_actions_batch(ending.actions + ending.choices[branch].actions)
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(GameState.to_save_dict())))
	var growth: Dictionary = GameState.progression("raine")
	_check.call(growth.exp == 234 and growth.stats.level == 4 and not growth.unlocked, "Both endings grant 100 EXP, study waits for seal")
	_check.call(GameState.gold == before + 35 and GameState.has_flag("flag_meadow_home"), "Keep ending")
	_check.call(GameState.has_flag("flag_meadow_high") == (branch == 0) and GameState.has_flag("flag_meadow_low") == (branch == 1), "Exclusive bell location")
	for npc: String in ["npc_lina", "npc_mira", "npc_finn"]:
		var after: Dictionary = GameState.resolve_default_interaction(npc).entry
		_check.call(after.lines != before_bell[npc] and not after.has("actions"), "Recall the bell without paying twice at " + npc)
		_check.call(after.condition.flag == ("flag_meadow_high" if branch == 0 else "flag_meadow_low"), "Remember the bell height at " + npc)
	_check.call(not GameState.resolve_default_interaction("npc_tov").entry.has("actions"), "No duplicate ending reward")
	_check.call(GameState.resolve_default_interaction("road_signpost_01").stage_index == 0, "Road sign responds")
	_check.call("skit_hoof_print" in GameState.unlocked_skits and "skit_seventh_note" in GameState.unlocked_skits, "Camp stories")
	_check.call(not GameState.has_flag("flag_boss_windmill_defeated"), "Keep main story independent")
