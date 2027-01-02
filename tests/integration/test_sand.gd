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
	old.current_room_id = "room_canopy_village"
	old.flags = {
		"flag_ch4_completed": true,
		"flag_party_noah_joined": true,
		"flag_party_fina_joined": true,
		"flag_party_amu_joined": true,
	}
	old.party_ids = ["raine", "hilda", "noah", "amu"]
	old.recruited_ids = ["raine", "hilda", "noah", "fina", "amu"]
	GameState.from_save_dict(old)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	_main.audio_path = saves._directory.path_join("test_audio.cfg")
	parent.add_child(_main)
	_world = _main.world_map
	_box = _main.dialogue_box
	await _tree.process_frame
	await _move(Vector2(108, 294))
	_check.call(GameState.current_room_id == "room_sundial_oasis" and _box.is_dialogue_active(), "Arrive in Sundial Oasis from Canopy Village")
	_read()
	_check.call(GameState.has_flag("flag_ch5_arrived") and "codex_sundial_oasis" in GameState.unlocked_codex, "Oasis arrival sets flag and landmark codex")
	await _move(Vector2(108, 294))
	_check.call(GameState.current_room_id == "room_sunken_library" and _box.is_dialogue_active(), "Enter Sunken Library and uncover Eternal Spring truth")
	_read()
	_check.call(GameState.has_flag("flag_ch5_library_truth"), "Penitence Ledger truth unlocks Dry Riverbed path")
	await _move(Vector2(456, 294))
	await _move(Vector2(456, 294))
	_check.call(GameState.current_room_id == "room_sandship_port", "Enter Sandship Port")
	await _move(Vector2(288, 432))
	_check.call(GameState.current_room_id == "room_dry_riverbed", "Enter Dry Riverbed")
	await _approach("Obj_riverbed_sluice_lever")
	_read()
	_check.call(GameState.has_flag("flag_ch5_sluice_braced"), "Brace ancient sluice and reconcile Cora and Roland")
	_main._play_dialogue_by_id("dlg_sand_boss_intro", "sand_riverbed_boss")
	_read()
	_check.call(GameState.has_flag("flag_ch5_boss_intro") and _main.battle_ui.visible, "Boss intro launches Sand Construct fight")
	var boss_engine: BattleEngine = _main.battle_ui.battle
	_check.call(boss_engine != null and boss_engine.result().encounter_id == "sand_riverbed_boss", "Active battle is Sand Construct")
	boss_engine.outcome = GameConstants.BattleOutcome.VICTORY
	EventBus.battle_finished.emit(boss_engine)
	await _tree.process_frame
	_check.call(GameState.has_flag("flag_ch5_boss_defeated") and _box.is_dialogue_active(), "Victory triggers Sand Seal and Kasim departure")
	_read()
	_check.call(GameState.has_flag("flag_ch5_seal_obtained") and GameState.get_item_count("sand_wind_seal") == 1, "Receive sixth Wind Seal from Cora")
	_check.call(GameState.has_flag("flag_party_kasim_joined") and GameState.has_flag("flag_ch5_completed"), "Chapter 5 completes with Kasim joining")
	_check.call(GameState.recruited_ids.size() == 6 and "kasim" in GameState.recruited_ids, "All six main heroes recruited")
	var book: BookReaderUI = _main.book_reader_ui
	book.open_journal(4)
	await _tree.process_frame
	var panel: PartyPanel = book.party_panel
	_check.call(panel._profile.get_node("Members").get_child_count() == 6, "PartyPanel displays all 6 recruited main heroes")
	panel._choose(5)
	panel._toggle_roster()
	await _tree.process_frame
	_check.call("kasim" in GameState.party_ids, "Swap Kasim into active 4-hero party")
	book.close_journal()
	await _tree.process_frame
	var kasim_duel: Dictionary = GameState.resolve_path_action("riverbed_sparring_post", "duel")
	_check.call(kasim_duel.success and not kasim_duel.actions.is_empty(), "Active Kasim immediately uses Duel path action")
	for flag_name: String in [
		"flag_joe_letter_06_done",
		"flag_joe_letter_05_done",
		"flag_joe_letter_04_done",
		"flag_joe_letter_03_done",
		"flag_joe_letter_01_done",
	]:
		GameState.set_flag(flag_name)
	_check.call(not GameState.has_flag("flag_joe_all_letters_done") and GameState.get_item_count("caelring_compass") == 0, "Five of six letters do not trigger grand reward yet")
	GameState.set_flag("flag_joe_letter_02_done")
	_check.call(GameState.has_flag("flag_joe_all_letters_done") and GameState.get_item_count("caelring_compass") == 1, "Completing all six Joe letters in any order awards Caelring Compass")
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
	_check.call(false, "Sand conversation stalled")
	return seen
