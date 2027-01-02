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
	old.current_room_id = "room_coral_harbor"
	old.flags = {"flag_ch3_completed": true, "flag_party_noah_joined": true, "flag_party_fina_joined": true}
	old.party_ids = ["raine", "hilda", "noah", "fina"]
	old.recruited_ids = ["raine", "hilda", "noah", "fina"]
	GameState.from_save_dict(old)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	_main.audio_path = saves._directory.path_join("test_audio.cfg")
	parent.add_child(_main)
	_world = _main.world_map
	_box = _main.dialogue_box
	await _tree.process_frame
	await _move(Vector2(112, 356))
	_check.call(GameState.current_room_id == "room_canopy_village" and _box.is_dialogue_active(), "Arrive in Canopy Village from Perla Harbor")
	_read()
	_check.call(GameState.has_flag("flag_ch4_arrived") and "codex_canopy_village" in GameState.unlocked_codex, "Canopy arrival sets flag and landmark codex")
	await _move(Vector2(456, 294))
	_check.call(GameState.current_room_id == "room_glow_herbs", "Enter Glow Herb Slope")
	await _approach("Obj_herbs_root_plug")
	_read()
	_check.call(GameState.has_flag("flag_ch4_vents_checked"), "Inspect dry wooden plugs blocking breathing roots")
	await _move(Vector2(456, 294))
	_check.call(GameState.current_room_id == "room_marsh_boardwalk" and _box.is_dialogue_active(), "Enter Marsh Boardwalk and rescue Saen")
	_read()
	_check.call(GameState.has_flag("flag_ch4_saen_rescued") and "codex_saen" in GameState.unlocked_codex, "Third potion drop floats upward revealing root draft")
	await _move(Vector2(108, 294))
	_check.call(GameState.current_room_id == "room_glow_herbs", "Rush back to Glow Herb Slope")
	await _approach("Obj_herbs_root_plug")
	_read()
	_check.call(GameState.has_flag("flag_ch4_plugs_pulled"), "Pull out hand-carved root plugs")
	await _move(Vector2(456, 294))
	await _move(Vector2(288, 178))
	_check.call(GameState.current_room_id == "room_root_sanctum", "Enter Giant Root Sanctum")
	await _approach("Obj_root_air_vent")
	_read()
	_check.call(GameState.has_flag("flag_ch4_airway_cleared"), "Clear blocked root airway")
	_main._play_dialogue_by_id("dlg_forest_boss_intro", "forest_root_boss")
	_read()
	_check.call(GameState.has_flag("flag_ch4_boss_intro") and _main.battle_ui.visible, "Boss intro launches Sleepless Ancient Tree Guard fight")
	var boss_engine: BattleEngine = _main.battle_ui.battle
	_check.call(boss_engine != null and boss_engine.result().encounter_id == "forest_root_boss", "Active battle is Ancient Tree Guard")
	boss_engine.outcome = GameConstants.BattleOutcome.VICTORY
	EventBus.battle_finished.emit(boss_engine)
	await _tree.process_frame
	_check.call(GameState.has_flag("flag_ch4_boss_defeated") and _box.is_dialogue_active(), "Victory triggers Forest Seal and Amu departure")
	_read()
	_check.call(GameState.has_flag("flag_ch4_seal_obtained") and GameState.get_item_count("forest_wind_seal") == 1, "Receive Forest Wind Seal")
	_check.call(GameState.has_flag("flag_party_amu_joined") and GameState.has_flag("flag_ch4_completed"), "Chapter 4 completes with Amu joining")
	_check.call(GameState.recruited_ids == ["raine", "hilda", "noah", "fina", "amu"] and GameState.party_ids == ["raine", "hilda", "noah", "fina"], "Fifth companion enters standby roster while active party stays capped at 4")
	var book: BookReaderUI = _main.book_reader_ui
	book.open_journal(4)
	await _tree.process_frame
	var panel: PartyPanel = book.party_panel
	_check.call(panel._profile.get_node("Members").get_child_count() == 5, "PartyPanel lists all 5 recruited companions")
	panel._choose(4)
	await _tree.process_frame
	_check.call(panel._roster_btn.visible and "编入出战" in panel._roster_btn.text, "Standby companion exposes recruit-to-active button")
	panel._toggle_roster()
	await _tree.process_frame
	_check.call(GameState.party_ids == ["raine", "hilda", "noah", "amu"] and "移出编队" in panel._roster_btn.text, "Swap Amu into active 4-hero squad via PartyPanel")
	_check.call(_world._extra_follower_ids.size() == 2 and _world._extra_follower_ids[1] == "amu", "World walking train immediately swaps 4th hero to Amu")
	book.open_journal(GameConstants.STATUS_PAGE)
	await _tree.process_frame
	var status: HeroStatus = book._status
	status._turn(4)
	_check.call(status._hero.id == "amu", "HeroStatus browses all 5 recruited companions")
	book.close_journal()
	await _tree.process_frame
	var amu_soothe: Dictionary = GameState.resolve_path_action("root_breath_altar", "soothe")
	_check.call(amu_soothe.success and not amu_soothe.actions.is_empty(), "Active Amu immediately uses Soothe path action")
	var saved: Dictionary = GameState.to_save_dict()
	GameState.reset_new_game()
	GameState.from_save_dict(saved)
	_check.call(GameState.recruited_ids == ["raine", "hilda", "noah", "fina", "amu"] and GameState.party_ids == ["raine", "hilda", "noah", "amu"], "Save/load roundtrip preserves 5-hero roster and swapped active party")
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
	_check.call(false, "Forest conversation stalled")
	return seen
