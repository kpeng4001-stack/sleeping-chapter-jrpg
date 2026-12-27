extends "res://tests/integration/main_scene_suite.gd"

var _tree: SceneTree
var _check: Callable
var _world: WorldMap


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.party_exp = 45
	save.vitals = {"raine": {"hp": 1, "sp": 0}, "hilda": {"hp": 6, "sp": 1}}
	save.current_room_id = "room_copper_forge"
	for flag: String in [GameConstants.INTRO_DONE_FLAG, GameConstants.TOWN_INTRO_DONE_FLAG, "flag_prologue_seal_obtained", GameConstants.SIGNED_PASS]:
		save.flags[flag] = true
	GameState.from_save_dict(save)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	_main.audio_path = saves._directory.path_join("test_audio.cfg")
	parent.add_child(_main)
	_world = _main.world_map
	await _tree.process_frame
	_check.call(GameState.quest_log().main.done and "工坊" in GameState.journey_progress().goal, "Old signed saves point to the workshop")
	await _move(Vector2(63, 305))
	_check.call(GameState.current_room_id == "room_red_shift" and _main.dialogue_box.is_dialogue_active(), "Workshop leads to Mia")
	_read()
	_check.call(GameState.journey_progress().current == "lunchboxes" and not GameState.quest_log().main.done, "Start chapter at the shift room")
	await _move(Vector2(70, 258))
	_check.call(GameState.current_room_id == "room_red_shift" and _main.dialogue_box.is_dialogue_active(), "Count the boxes first")
	_read()
	await _talk("Obj_canyon_boxes", "flag_ch1_boxes")
	await _move(Vector2(70, 258))
	_check.call(GameState.current_room_id == "room_iron_pot", "Tavern opens")
	await _talk("Obj_canyon_valve")
	await _move(Vector2(70, 258))
	_check.call(GameState.current_room_id == "room_iron_pot" and _main.dialogue_box.is_dialogue_active(), "No steam vent before hearing the signal")
	_read()
	await _talk("Obj_canyon_pot", "flag_ch1_signal")
	_check.call(GameState.vitals.is_empty(), "Soup restores the injured party before going underground")
	var before: int = GameState.get_item_count("roast_skewer")
	await _talk("Obj_canyon_valve", "flag_ch1_valve")
	await _talk("Obj_canyon_valve")
	_check.call(GameState.get_item_count("roast_skewer") == before + 5, "Issue the rescue supplies only once")
	await _move(Vector2(70, 258))
	_read()
	_check.call(GameState.has_flag("flag_ch1_track") and GameState.get_region_progress("red_canyon") == 60, "Track scene and three milestones")
	await _rescue(saves)
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _move(point: Vector2) -> void:
	await _tree.create_timer(0.61).timeout
	_world.player.reset_trail(point)
	for i: int in 5:
		await _tree.physics_frame


func _read() -> void:
	for i: int in 50:
		if not _main.dialogue_box.is_dialogue_active():
			return
		_press(GameConstants.ACTION_INTERACT)
	_check.call(false, "Conversation stalled")


func _talk(id: String, flag: String = "") -> void:
	var obj: Node2D = _world.entities_layer.get_node_or_null(id)
	_check.call(obj != null, "Object exists " + id)
	if obj == null:
		return
	_world.player.reset_trail(obj.position + Vector2(0, 29))
	for i: int in 4:
		await _tree.physics_frame
	_check.call(_world.player.try_interact(), "Reach " + id)
	_read()
	if not flag.is_empty():
		_check.call(_main.save_system.read_slot(GameConstants.AUTO_SLOT).data.flags.get(flag, false), "Autosave " + flag)


func _fight(battle: BattleEngine) -> bool:
	for i: int in 40:
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		var slot: int = battle.current_actor()
		var actor: Dictionary = battle.unit(slot)
		if actor.enemy:
			battle.enemy_step()
			continue
		var skill: String = "skill_gale_shot" if slot == 0 else "skill_iron_bash"
		var target: int = 2 if battle.unit(2).hp > 0 else 3
		var boost: int = mini(3, actor.bp) if battle.unit(target).shield == 0 else 0
		if battle.act(GameConstants.BattleAction.SKILL, target, skill, boost).is_empty():
			battle.act(GameConstants.BattleAction.ATTACK, target, "", boost)
	return battle.outcome == GameConstants.BattleOutcome.VICTORY


func _rescue(saves: SaveSystem) -> void:
	for id: String in ["canyon_bells", "canyon_kiln", "canyon_rail"]:
		_check.call(not _world.entities_layer.has_node("Enemy_" + id) and GameState.begin_battle(id, 0) == null, "Keep the rescue route clear of " + id)
	var setup: Dictionary = GameState.get_battle_setup("ember_colossus")
	_check.call(setup.heroes.size() == 2 and setup.heroes[0].stats.level == 4 and setup.foes[0].max_shield == 6, "Minimum route with two heroes and no optional fights")
	for i: int in 64:
		_check.call(_fight(BattleEngine.new(setup, i)), "Break with bow then boost, seed %d" % i)
	await _move(Vector2(284, 246))
	_read()
	var ui: BattleUI = _main.battle_ui
	_check.call(ui.visible and GameState.has_flag("flag_ch1_brace"), "Meet the colossus")
	if not ui.visible:
		return
	_check.call(_fight(ui.battle), "Win in the hall")
	ui._next_turn()
	_press(GameConstants.ACTION_INTERACT)
	var checkpoint: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	_check.call(checkpoint.flags.get("flag_ch1_giant", false) and not checkpoint.flags.has("flag_ch1_seal_obtained"), "Victory saved before the loan")
	_read()
	_check.call(GameState.has_flag("flag_ch1_seal_obtained") and not GameState.has_flag("flag_ch1_completed"), "Supper remains a separate visit")
	GameState.from_save_dict(checkpoint)
	_world.load_room("room_ember_hall")
	await _tree.process_frame
	_main._resume_room_story()
	_read()
	_check.call(GameState.has_flag("flag_ch1_seal_obtained") and GameState.gold == checkpoint.gold and GameState.get_region_progress("red_canyon") == 80, "Reload completes the loan without second payout")
	await _move(Vector2(506, 258))
	await _move(Vector2(506, 258))
	_check.call(GameState.current_room_id == "room_red_shift" and "upstairs" not in GameState.quest_log(), "Return to Mia")
	await _talk("Npc_npc_mia", "flag_ch1_completed")
	await _talk("Npc_npc_mia")
	_check.call(GameState.vitals.is_empty(), "Shared supper restores both heroes")
	var tasks: Dictionary = GameState.quest_log()
	_check.call(tasks.main.done and "upstairs" in tasks and "late_supper" in tasks and GameState.get_region_progress("red_canyon") == 100, "Supper opens both tales without Greenfield prerequisites")
	_check.call(GameState.journey_progress().papers.size() == 12 and GameState.party_ids.size() == 2, "Three keepsakes, Mia stays on duty")
	await _move(Vector2(506, 258))
	_check.call(GameState.current_room_id == "room_copper_forge", "Workshop remains accessible")
	_world.load_room("room_ember_hall")
	await _tree.process_frame
	_check.call(_world.entities_layer.has_node("Enemy_canyon_bells") and not _world.entities_layer.has_node("Enemy_ember_colossus"), "Revisits offer repeatable trials without replaying the boss")
	var after_supper: Dictionary = GameState.to_save_dict()
	var moves: Dictionary = {"canyon_kiln": ["valve_snap", "slag_splash"], "canyon_rail": ["rail_rush", "crystal_roll"]}
	for id: String in moves:
		_check.call(_world.entities_layer.has_node("Enemy_" + id), "Visible after supper " + id)
		var field: FieldEnemy = _world.entities_layer.get_node("Enemy_" + id)
		field.hide()
		field.advance(0.1, Vector2(441, 258))
		_check.call(field._members.size() == 2 and field._members[0].flip_h and field._members[1].flip_h, "Both foundry foes face east " + id)
		field.advance(10.0, Vector2(441, 258))
		field.advance(0.1, Vector2(441, 258))
		_check.call(not field._members[0].flip_h and not field._members[1].flip_h, "Both turn west " + id)
		var pair: BattleEngine = GameState.begin_battle(id, 17)
		_check.call(pair != null and pair.enemy_intent(2) == moves[id][0] and pair.enemy_intent(3) == moves[id][1], "Distinct intent " + id)
		if pair != null:
			var cast: BattleCast = _main.battle_ui.cast
			cast.setup(pair)
			for slot: int in [2, 3]:
				var foe: Sprite2D = cast._sprites[slot] as Sprite2D
				_check.call(not foe.flip_h, "Left-facing foundry sprite must face the party: " + pair.unit(slot).id)
			var sand: int = GameState.get_item_count("iron_sand")
			_check.call(_fight(pair) and GameState.finish_battle(pair), "Win patrol " + id)
			_check.call(not GameState.encounter_ready(id) and GameState.encounter_ready("canyon_bells") and GameState.get_item_count("iron_sand") > sand, "Independent cooldown and loot " + id)
		GameState.from_save_dict(after_supper)
	var patrol: BattleEngine = GameState.begin_battle("canyon_bells", 5)
	_check.call(patrol != null and patrol.unit(2).shield > 0, "Patrol available after supper")
	if patrol != null:
		_check.call(_fight(patrol) and GameState.finish_battle(patrol), "Complete a second fight in the canyon")
		_check.call(not GameState.encounter_ready("canyon_bells") and GameState.has_flag("flag_ch1_completed"), "Revisit patrol has its own cooldown")
