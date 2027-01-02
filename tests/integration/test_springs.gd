extends "res://tests/integration/main_scene_suite.gd"

var _tree: SceneTree
var _check: Callable
var _world: WorldMap
var _box: DialogueBox


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	var old: Dictionary = GameState.to_save_dict()
	old.current_room_id = "room_copper_forge"
	old.flags = {"flag_prologue_completed": true}
	GameState.from_save_dict(old)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	_main.audio_path = saves._directory.path_join("test_audio.cfg")
	parent.add_child(_main)
	_world = _main.world_map
	_box = _main.dialogue_box
	await _tree.process_frame
	await _move(Vector2(515, 305))
	check.call(GameState.current_room_id == "room_copper_forge" and "封井钟" in _read(), "The truck waits until after supper")
	old.flags = {"flag_ch1_completed": true}
	GameState.from_save_dict(old)
	_world.load_room(old.current_room_id)
	await _tree.process_frame
	check.call("东门" in GameState.journey_progress().goal and GameState.journey_progress().papers.size() == 12, "Old supper save can find the truck without writing the letter")
	await _move(Vector2(515, 305))
	check.call(GameState.current_room_id == "room_frost_springs" and _box.is_dialogue_active(), "Truck enters White Mist Springs")
	check.call(_world._outdoor and _world._street_lamps.size() == 5 and _world.ambience_particles.amount == 108, "Snow and five lamps follow the outdoor sky")
	check.call(_world._stage != null and _world.entities_layer.has_node("Npc_npc_noah"), "The two travelers meet Noah on the street")
	var first: String = _read()
	check.call("eggs" in first and "半里" in first and "莱恩" in first and "续借条" not in first and "六车" not in first, "Only known clues on a minimal save")
	var arrival: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	check.call(arrival.flags.get("flag_ch2_arrived", false) and GameState.journey_progress().papers.back().id == "snow_post", "The letter is sent after the introduction")
	for history: int in [1, 2, 3]:
		var visit: Dictionary = old.duplicate(true)
		visit.current_room_id = "room_frost_springs"
		if history & 1:
			visit.unlocked_skits.append("skit_noah_lost")
		if history & 2:
			visit.unlocked_books.append("book_sol_chronicle")
		GameState.from_save_dict(visit)
		_world.load_room(visit.current_room_id)
		await _tree.process_frame
		_main._resume_room_story()
		var extra: String = _read()
		check.call(("续借条" in extra) == bool(history & 1) and ("六车" in extra) == bool(history & 2), "Independent greenfield callbacks %d" % history)
	GameState.from_save_dict(arrival)
	_world.load_room(arrival.current_room_id)
	await _tree.process_frame
	check.call(not _box.is_dialogue_active() and "牧童" in GameState.room_hint(), "Reload skips the delivery and points east")
	var chart: TownGuide = _main.town_guide
	_key(KEY_M)
	check.call(chart.visible and chart._zoom == TownGuide.Zoom.REGION and chart._site == "room_frost_springs", "The map locates the springs after loading the letter")
	_key(KEY_X)
	await _approach("Npc_npc_noah")
	check.call("牵羊" in _read() and not GameState.has_flag("flag_ch2_grass"), "Meeting Noah early cannot skip the survey")
	for option: int in [0, 2, 0]:
		await _approach("Obj_frost_shepherd")
		_read(option)
		check.call(not GameState.has_flag("flag_ch2_shore") and GameState.get_region_progress("frost_mirror") == 0, "Wrong routes and backing out are safe")
	check.call(not GameState.get_interactable_summary("frost_shepherd").is_exhausted, "The unsolved crossing stays marked after retries")
	await _approach("Obj_frost_shepherd")
	check.call("手套" in _read(1) and GameState.has_flag("flag_ch2_shore"), "Take the thawed shore")
	var shore: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	check.call(shore.flags.get("flag_ch2_shore", false) and not shore.flags.has("flag_ch2_grass"), "Save the correct branch before returning to Noah")
	if shore.flags.has("flag_ch2_shore"):
		GameState.from_save_dict(shore)
		_world.load_room(shore.current_room_id)
		await _tree.process_frame
	check.call("蓝门帘" in GameState.room_hint() and not GameState.quest_log().main.done, "Guide back to the curtain after the survey")
	await _approach("Npc_npc_noah")
	var guide: Interactable = _world.entities_layer.get_node("Npc_npc_noah")
	check.call(not guide.visible and _world._stage != null and _world._stage.has_node("npc_noah"), "Noah leaves the curtain to sketch beside the lamb")
	check.call("grass" in _read() and GameState.journey_progress().papers.back().id == "pasture_map", "Redraw on the reverse of the worksheet")
	check.call(guide.visible and _world._stage == null, "Restore the guide after drawing")
	check.call(not GameState.quest_log().main.done and "codex_noah" in GameState.unlocked_codex and GameState.party_ids == ["raine", "hilda"], "Noah is a local guide before the abbey")
	check.call(saves.read_slot(GameConstants.AUTO_SLOT).data.flags.get("flag_ch2_grass", false), "Keep the finished map")
	await _approach("Npc_npc_noah")
	check.call("测雪尺" in _read(), "No second map")
	await _approach("Obj_frost_shepherd")
	check.call("嚼慢点" in _read() and GameState.get_region_progress("frost_mirror") == 10, "Return to the lamb without duplicate credit")
	await _move(Vector2(284, 446))
	check.call(GameState.current_room_id == "room_copper_forge" and _world.ambience_particles.amount == 24, "Back to the forge without snow")
	await _move(Vector2(515, 305))
	check.call(GameState.current_room_id == "room_frost_springs" and not _box.is_dialogue_active() and GameState.journey_progress().papers.size() == 14, "No repeated arrival or duplicate papers")
	await _play_abbey_and_sanctum(saves)
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _play_abbey_and_sanctum(saves: SaveSystem) -> void:
	await _move(Vector2(288, 186))
	_check.call(GameState.current_room_id == "room_cold_bell_abbey" and _box.is_dialogue_active(), "Enter Cold Bell Abbey")
	_read()
	_check.call(GameState.has_flag("flag_ch2_abbey") and "codex_cold_bell_abbey" in GameState.unlocked_codex, "Abbey arrival records landmark")
	await _approach("Obj_abbey_snow_rulers")
	_read()
	_check.call(GameState.has_flag("flag_ch2_rulers"), "Measure all twelve snow rulers")
	await _approach("Obj_abbey_sealed_window")
	_read()
	_check.call(GameState.has_flag("flag_ch2_window"), "Pry open the thirteenth dark window")
	await _approach("Obj_abbey_ledger_desk")
	_check.call("崩口" in _read() and GameState.has_flag("flag_ch2_glass_revealed") and "book_star_errata" in GameState.unlocked_books, "Expose projection glass slide and unlock errata book")
	await _move(Vector2(288, 174))
	_check.call(GameState.current_room_id == "room_ice_corridor" and _box.is_dialogue_active(), "Enter Ice Corridor and meet zealots")
	_read()
	_check.call(GameState.has_flag("flag_ch2_zealots") and "book_mask_antifog" in GameState.unlocked_books, "Zealot scene unlocks antifog guide")
	await _approach("Obj_ice_vent_west")
	_read()
	_check.call(GameState.has_flag("flag_ch2_steam_west"), "Open west geothermal steam vent")
	await _approach("Obj_ice_mirror_center")
	_read(1)
	_check.call(not GameState.has_flag("flag_ch2_ice_thawed"), "Wrong prism aim leaves door frozen")
	await _approach("Obj_ice_mirror_center")
	_read(0)
	_check.call(GameState.has_flag("flag_ch2_ice_thawed"), "Aim star prism north to thaw sanctum gate")
	await _move(Vector2(288, 166))
	_check.call(GameState.current_room_id == "room_frost_sanctum", "Enter Frost Mirror Sanctum")
	_main._play_dialogue_by_id("dlg_frost_boss_intro", "frost_sanctum_boss")
	_read()
	_check.call(GameState.has_flag("flag_ch2_boss_intro") and _main.battle_ui.visible, "Boss intro launches Frost Mirror Spirit battle")
	var boss_engine: BattleEngine = _main.battle_ui.battle
	_check.call(boss_engine != null and boss_engine.result().encounter_id == "frost_sanctum_boss", "Active battle is Frost Mirror Spirit")
	boss_engine.outcome = GameConstants.BattleOutcome.VICTORY
	EventBus.battle_finished.emit(boss_engine)
	await _tree.process_frame
	_check.call(GameState.has_flag("flag_ch2_boss_defeated") and _box.is_dialogue_active(), "Victory triggers August confrontation")
	var outro_text: String = _read()
	_check.call("奉敕登岛" in outro_text and GameState.has_flag("flag_ch2_seal_obtained") and GameState.get_item_count("frost_wind_seal") == 1 and "codex_august" in GameState.unlocked_codex, "Receive Frost Wind Seal and proceed directly to crossing out the decree")
	_check.call(GameState.has_flag("flag_party_noah_joined") and GameState.has_flag("flag_ch2_completed"), "Chapter 2 completes with Noah joining")
	_check.call(GameState.party_ids == ["raine", "hilda", "noah"] and GameState.recruited_ids == ["raine", "hilda", "noah"], "Noah joins active party as third member")
	_check.call(GameState.quest_log().main.done, "Chapter 2 main milestone completes cleanly")
	_check.call(_world._extra_followers.size() >= 1 and _world._extra_followers[0].visible, "Third party member trails behind in multi-follower train")
	_check.call(_main.hud.get_node("BottomBar/PartyPanel/Companion2Face").visible, "HUD displays third party member badge")
	var noah_research: Dictionary = GameState.resolve_path_action("frost_altar_stone", "research")
	_check.call(noah_research.success and not noah_research.actions.is_empty(), "Noah can immediately use Research path action")
	var cleared_save: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	_check.call(cleared_save.party_ids == ["raine", "hilda", "noah"] and cleared_save.recruited_ids == ["raine", "hilda", "noah"], "Autosave persists three-hero party")
	var three_setup: Dictionary = GameState.get_battle_setup("frost_patrol_west")
	var three_engine: BattleEngine = BattleEngine.new(three_setup, 77)
	_main.battle_ui.open(three_engine)
	await _tree.process_frame
	_check.call(_main.battle_ui._party_rows[2].portrait.visible and _main.battle_ui.cast._sprites.size() >= 3, "Battle UI renders three active heroes cleanly")
	_main.battle_ui.hide()
	_main.battle_ui.battle = null
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)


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


func _read(choice: int = -1) -> String:
	var seen: String = ""
	for i: int in 64:
		if not _box.is_dialogue_active():
			return seen
		if _box._waiting_for_choice:
			_check.call(choice >= 0, "Unexpected route choice")
			if _world._stage != null:
				_check.call(_box.choices_panel.get_rect().end.y < 450.0, "Keep the child, lamb and shore visible during route selection")
			_box._select_choice(choice if choice >= 0 else 2)
		else:
			seen += _box._lines[_box._line_index].text + _box._sketch
			_box.click_text()
	_check.call(false, "Springs conversation stalled")
	return seen
