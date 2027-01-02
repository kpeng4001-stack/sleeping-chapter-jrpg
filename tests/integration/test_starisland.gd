extends "res://tests/integration/main_scene_suite.gd"

var _tree: SceneTree
var _world: WorldMap
var _box: DialogueBox
var _check: Callable


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	var old: Dictionary = GameState.to_save_dict()
	old.current_room_id = "room_sandship_port"
	old.flags = {
		"flag_ch5_completed": true,
		"flag_party_noah_joined": true,
		"flag_party_fina_joined": true,
		"flag_party_amu_joined": true,
		"flag_party_kasim_joined": true,
	}
	old.party_ids = ["raine", "hilda", "noah", "kasim"]
	old.recruited_ids = ["raine", "hilda", "noah", "fina", "amu", "kasim"]
	old.inspect_counts = {"npc_postman_joe": 1}
	GameState.from_save_dict(old)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	_main.audio_path = saves._directory.path_join("test_audio.cfg")
	parent.add_child(_main)
	_world = _main.world_map
	_box = _main.dialogue_box
	await _tree.process_frame
	await _move(Vector2(456, 294))
	_check.call(GameState.current_room_id == "room_star_pier" and _box.is_dialogue_active(), "Sail from Sandship Port to Central Star Island Pier")
	_read()
	_check.call(GameState.has_flag("flag_ch6_arrived") and "codex_star_island" in GameState.unlocked_codex, "Star Pier arrival sets flag and island codex")
	await _move(Vector2(288, 178))
	_check.call(GameState.current_room_id == "room_wind_eye_tower", "Enter Reversed Wind Eye Tower")
	await _approach("Obj_tower_star_clock")
	_read()
	_check.call(GameState.has_flag("flag_ch6_clock_synced"), "Raine, Hilda and Noah sync star clocks and vent heat well")
	await _approach("Obj_tower_gilded_plaque")
	_read()
	_check.call(GameState.has_flag("flag_ch6_relay_solved"), "Fina pries gilded plaque and Amu reads reversed airway")
	await _move(Vector2(288, 178))
	_check.call(GameState.current_room_id == "room_nightwatch_hall" and _box.is_dialogue_active(), "Enter Nightwatch Hall and share six bowls before the summit")
	_read()
	_check.call(GameState.has_flag("flag_ch6_vigil_done"), "Nightwatch vigil completes")
	await _approach("Obj_vigil_astronomer_desk")
	_read()
	_check.call("book_chief_astronomer" in GameState.unlocked_books, "Unlock 18th canonical book at astronomer desk")
	await _move(Vector2(288, 178))
	_check.call(GameState.current_room_id == "room_astrolabe_summit", "Ascend to Astrolabe Summit")
	_main._play_dialogue_by_id("dlg_star_august_intro", "star_august_boss")
	_read()
	_check.call(GameState.has_flag("flag_ch6_august_intro") and _main.battle_ui.visible, "Phase 1 launches High Priest August encounter")
	var phase1: BattleEngine = _main.battle_ui.battle
	_check.call(phase1 != null and phase1.result().encounter_id == "star_august_boss", "Active battle is Phase 1 August")
	phase1.outcome = GameConstants.BattleOutcome.VICTORY
	EventBus.battle_finished.emit(phase1)
	await _tree.process_frame
	_check.call(GameState.has_flag("flag_ch6_august_defeated") and _box.is_dialogue_active(), "Phase 1 victory triggers dead-lock bridge dialogue")
	_read()
	_check.call(GameState.has_flag("flag_ch6_phase2_ready"), "Phase 2 Final Astrolabe unlocks")
	_main._play_dialogue_by_id("dlg_star_final_intro", "star_final_boss")
	_read()
	_check.call(GameState.has_flag("flag_ch6_final_intro") and _main.battle_ui.visible, "Phase 2 launches Final Astrolabe encounter")
	var phase2: BattleEngine = _main.battle_ui.battle
	_check.call(phase2 != null and phase2.result().encounter_id == "star_final_boss", "Active battle is Phase 2 Final Astrolabe")
	phase2.outcome = GameConstants.BattleOutcome.VICTORY
	EventBus.battle_finished.emit(phase2)
	await _tree.process_frame
	_check.call(GameState.has_flag("flag_ch6_final_defeated") and _box.is_dialogue_active(), "Phase 2 victory triggers recalibration finale")
	var outro_text: String = _read()
	_check.call("尚未踏勘" in outro_text and GameState.has_flag("flag_compass_recalibrated") and GameState.get_item_count("star_crest") == 1, "Recalibrate Astrolabe, leave outer sea blank, and receive Star Crest")
	var guide: TownGuide = _main.town_guide
	guide.toggle(_world.player.position)
	guide.change_zoom(-1)
	_check.call(guide._zoom == TownGuide.Zoom.WORLD, "Switch TownGuide to World Map view")
	var gf_center: Vector2 = Vector2(102, 122) + Vector2(876, 701) * Vector2(TownGuide.LANDS["greenfield"][1])
	guide.click_at(gf_center)
	for i: int in 8:
		await _tree.process_frame
	_check.call(GameState.current_room_id == "room_wheat_town", "World Map click fast-travels straight back to Wheat Town")
	var joe_reply: Dictionary = GameState.resolve_default_interaction("npc_postman_joe")
	_check.call(not joe_reply.is_empty() and joe_reply.entry.has("actions"), "Postman Joe holds Father's Outer-Sea Letter epilogue")
	GameState.apply_actions_batch(joe_reply.entry.actions)
	_check.call(GameState.has_flag("flag_game_cleared") and "codex_outer_sea_reply" in GameState.unlocked_codex, "Reading Father's reply completes campaign and opens post-game free roam")
	_check.call(GameState.can_fast_travel("room_astrolabe_summit") and GameState.can_fast_travel("room_sundial_oasis"), "Post-game preserves full seven-region fast travel")
	for scene_id: String in ["dlg_star_arrival", "dlg_star_vigil", "dlg_star_august_intro", "dlg_star_phase2_bridge", "dlg_star_final_intro", "dlg_star_recalibrate"]:
		var scene: Dictionary = DataManager.get_dialogue(scene_id)
		_check.call(scene.has("staging") and (scene.staging.actors as Array).size() == 6, "Finale cutscene stages all six main heroes: " + scene_id)
	for hero_id: String in DataManager.characters:
		var hero: Dictionary = DataManager.get_character(hero_id)
		_check.call(not hero.get("bio_updates", []).is_empty(), "Character archive has milestone bio updates: " + hero_id)
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _move(point: Vector2) -> void:
	await _tree.create_timer(0.61).timeout
	_world.player.reset_trail(point)
	for i: int in 5:
		await _tree.physics_frame


func _approach(id: String) -> void:
	var obj: Node2D = _world.entities_layer.get_node_or_null(id)
	_check.call(obj != null, "Find " + id)
	if obj == null:
		return
	_world.player.reset_trail(obj.position + Vector2(0, 28))
	for i: int in 4:
		await _tree.physics_frame
	_check.call(_world.player.try_interact(), "Talk to " + id)


func _read() -> String:
	var seen: String = ""
	for i: int in 64:
		if not _box.is_dialogue_active():
			return seen
		seen += _box._lines[_box._line_index].text
		_box.click_text()
	_check.call(false, "Star Island conversation stalled")
	return seen
