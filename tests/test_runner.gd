extends Node

var _save_root: String = "user://tests_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var _assertions: int = 0
var _failures: Array[String] = []


func _ready() -> void:
	call_deferred("_run_all_tests")


func _assert_true(cond: bool, msg: String) -> void:
	_assertions += 1
	if not cond:
		_failures.append(msg)
		push_error("[TEST FAIL] %s" % msg)


func _run_suite(script: GDScript, arguments: Array) -> void:
	var suite: RefCounted = script.new()
	var before: int = _assertions
	await suite.callv("run", arguments)
	var count: int = _assertions - before
	print("SUITE ASSERTIONS: %s %d" % [script.resource_path, count])
	_assert_true(count > 0, "Empty test suite " + script.resource_path)
	print("SUITE FINISHED: " + script.resource_path)


func _load_scripts(directory: String) -> void:
	for file: String in DirAccess.get_files_at(directory):
		if file.ends_with(".gd"):
			var path: String = directory.path_join(file)
			_assert_true(load(path) is GDScript, "Compile script " + path)
	for child: String in DirAccess.get_directories_at(directory):
		if not child.begins_with("."):
			_load_scripts(directory.path_join(child))


func _run_all_tests() -> void:
	for directory: String in ["res://autoload", "res://scripts", "res://tests"]:
		_load_scripts(directory)
	_test_data_manager_registries()
	await _run_suite(preload("res://tests/unit/test_contracts.gd"), [_assert_true])
	await _run_suite(preload("res://tests/unit/test_growth.gd"), [_assert_true])
	await _run_suite(preload("res://tests/unit/test_windbell_art.gd"), [_assert_true])
	GameState.reset_new_game()
	await _run_suite(preload("res://tests/unit/test_battle.gd"), [_assert_true])
	await _run_suite(preload("res://tests/integration/test_chimes.gd"), [self, _assert_true])
	await _run_suite(preload("res://tests/integration/test_prelude.gd"), [self, _assert_true, SaveSystem.new(_save_root.path_join("memory"))])
	await _run_suite(preload("res://tests/integration/test_market.gd"), [self, _assert_true, SaveSystem.new(_save_root.path_join("market"))])
	await _run_suite(preload("res://tests/integration/test_bestiary.gd"), [self, _assert_true, SaveSystem.new(_save_root.path_join("bestiary"))])
	await _run_suite(preload("res://tests/integration/test_quests.gd"), [self, _assert_true, SaveSystem.new(_save_root.path_join("quests"))])
	await _run_suite(preload("res://tests/integration/test_audio.gd"), [self, _assert_true, _save_root.path_join("audio")])
	await _run_suite(preload("res://tests/integration/test_commands.gd"), [self, _assert_true, SaveSystem.new(_save_root.path_join("commands"))])
	await _run_suite(preload("res://tests/integration/test_battle_motion.gd"), [self, _assert_true])
	await _run_suite(preload("res://tests/integration/test_town_life.gd"), [self, _assert_true, SaveSystem.new(_save_root.path_join("town"))])
	_test_game_state_progression_and_path_actions()
	_test_save_load_roundtrip_and_sanitization()
	await _test_main_scene_integration()
	await _run_suite(preload("res://tests/integration/test_world_spawns.gd"), [self, _assert_true])
	await _run_suite(preload("res://tests/integration/test_map_editor.gd"), [self, _assert_true])
	await _run_suite(preload("res://tests/integration/test_canyon.gd"), [self, _assert_true, SaveSystem.new(_save_root.path_join("canyon"))])
	await _run_suite(preload("res://tests/integration/test_battle_flow.gd"), [self, _assert_true, SaveSystem.new(_save_root.path_join("battles"))])
	await _run_suite(preload("res://tests/integration/test_saves.gd"), [self, _assert_true, _save_root.path_join("saves")])
	_clean_test_saves(_save_root)

	if _failures.is_empty():
		print("ALL RUNTIME TESTS PASSED!")
		get_tree().quit(0)
	else:
		print("RUNTIME TESTS FAILED (%d):" % _failures.size())
		for f in _failures:
			print(" - " + f)
		get_tree().quit(1)


func _test_data_manager_registries() -> void:
	_assert_true(DataManager.characters.size() == 6, "Expected 6 characters")
	_assert_true(DataManager.path_actions.size() == 6, "Expected 6 path actions")
	_assert_true(DataManager.rooms.size() == 24, "Expected 20 greenfield and four canyon rooms")
	_assert_true(DataManager.interactables.size() == 89, "Expected 79 greenfield and ten copper interactables")
	_assert_true(DataManager.shops.size() == 14, "Expected 7 interior vendors, 4 stands, 2 beds and copper forge")
	_assert_true(DataManager.books.size() == 3, "Expected 3 books")
	_assert_true(DataManager.skits.size() == 19, "Expected 19 skits")
	_assert_true(DataManager.codex_entries.size() == 22, "Expected 22 codex entries")
	_assert_true(DataManager.skills.size() == 47, "Expected 28 party and 19 enemy skills")
	_assert_true(DataManager.dialogues.size() == 17, "Expected 17 dialogues")
	_assert_true(DataManager.items.size() == 47, "Expected 45 existing items and two copper weapons")
	_assert_true(DataManager.enemies.size() == 18, "Expected 18 enemies")
	_assert_true(DataManager.npcs.size() == 25 and DataManager.encounters.size() == 21, "Expected 25 NPCs, seven fixed encounters and fourteen patrols")

	var jar_copy: Dictionary = DataManager.get_interactable("pickle_jar_01")
	jar_copy["display_name"] = "MUTATED"
	var jar_fresh: Dictionary = DataManager.get_interactable("pickle_jar_01")
	_assert_true(String(jar_fresh.get("display_name", "")) != "MUTATED", "DataManager must return defensive deep copies")


func _test_game_state_progression_and_path_actions() -> void:
	GameState.reset_new_game()
	_assert_true(GameState.party_ids.size() == 2, "Initial party should have 2 members")
	_assert_true(GameState.get_item_count("roast_skewer") == 3, "Initial roast_skewer should be 3")

	var first: Dictionary = GameState.resolve_default_interaction("pickle_jar_01")
	_assert_true(int(first.get("stage_index", -1)) == 0, "pickle_jar_01 first stage should be 0")
	GameState.record_default_inspection("pickle_jar_01")
	var second: Dictionary = GameState.resolve_default_interaction("pickle_jar_01")
	_assert_true(int(second.get("stage_index", -1)) == 1, "pickle_jar_01 second stage should be 1")
	GameState.record_default_inspection("pickle_jar_01")
	var third: Dictionary = GameState.resolve_default_interaction("pickle_jar_01")
	_assert_true(int(third.get("stage_index", -1)) == 2, "pickle_jar_01 third stage should be 2")

	var inspect_res: Dictionary = GameState.resolve_path_action("pickle_jar_01", "inspect")
	_assert_true(bool(inspect_res.get("success", false)), "Raine inspect on pickle_jar_01 should succeed")
	GameState.apply_actions_batch(inspect_res.get("actions", []))
	_assert_true("codex_pickle_jar" in GameState.unlocked_codex, "Inspect should unlock codex_pickle_jar")

	var inspect_repeat: Dictionary = GameState.resolve_path_action("pickle_jar_01", "inspect")
	_assert_true(not bool(inspect_repeat.get("success", true)), "Repeated inspect should be idempotent")

	var treat_res: Dictionary = GameState.resolve_path_action("pickle_jar_01", "treat")
	_assert_true(bool(treat_res.get("success", false)), "Hilda treat on pickle_jar_01 should succeed")
	_assert_true(GameState.get_item_count("roast_skewer") == 2, "Treat should consume 1 roast_skewer")
	GameState.apply_actions_batch(treat_res.get("actions", []))
	_assert_true(GameState.get_item_count("wind_pickle") == 1, "Treat should reward 1 wind_pickle")

	var joe_first: Dictionary = GameState.resolve_default_interaction("npc_postman_joe")
	GameState.apply_actions_batch(joe_first.get("entry", {}).get("actions", []))
	GameState.record_default_inspection("npc_postman_joe")
	_assert_true(GameState.has_flag("flag_joe_letter_01_started"), "Talking to Joe should start 1st letter quest")

	var gold_before: int = GameState.gold
	var barton_deliver: Dictionary = GameState.resolve_default_interaction("npc_mayor_barton")
	GameState.apply_actions_batch(barton_deliver.get("entry", {}).get("actions", []))
	GameState.record_default_inspection("npc_mayor_barton")
	_assert_true(GameState.has_flag("flag_joe_letter_01_done"), "Talking to Mayor Barton should finish letter quest")
	_assert_true(GameState.gold == gold_before + 35, "Letter delivery should grant +35 G")
	var barton_repeat: Dictionary = GameState.resolve_default_interaction("npc_mayor_barton")
	_assert_true((barton_repeat.get("entry", {}).get("actions", []) as Array).is_empty(), "Completed letter quest must not pay out twice")


func _test_save_load_roundtrip_and_sanitization() -> void:
	GameState.reset_new_game()
	GameState.apply_actions_batch([
		{ "type": GameConstants.EFFECT_ADD_GOLD, "amount": 40 },
		{ "type": GameConstants.EFFECT_UNLOCK_BOOK, "id": "book_greenfield_guide" },
		{ "type": GameConstants.EFFECT_UNLOCK_SKIT, "id": "skit_shield_egg" },
	])
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot["unlocked_books"].append("book_nonexistent_dirty")
	snapshot["inventory"]["item_deleted_dirty"] = 99

	GameState.reset_new_game()
	GameState.from_save_dict(snapshot)
	_assert_true(GameState.gold == GameConstants.DEFAULT_GOLD + 40, "Saved gold should restore")
	_assert_true("book_greenfield_guide" in GameState.unlocked_books, "Valid book should restore")
	_assert_true("book_nonexistent_dirty" not in GameState.unlocked_books, "Dirty book should be filtered")
	_assert_true(GameState.get_item_count("item_deleted_dirty") == 0, "Dirty item should be filtered")


func _test_main_scene_integration() -> void:
	GameState.reset_new_game()
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert_true(main_packed != null, "main.tscn must load")
	var main_node: Node = main_packed.instantiate()
	main_node.save_system = SaveSystem.new(_save_root.path_join("intro"))
	add_child(main_node)

	await get_tree().process_frame
	await get_tree().process_frame

	var world_map: WorldMap = main_node.get_node("WorldViewportContainer/WorldViewport/WorldMap") as WorldMap
	var dlg: DialogueBox = main_node.get_node("UILayer/UIRoot/DialogueBox") as DialogueBox
	var pa_menu: PathActionMenu = main_node.get_node("UILayer/UIRoot/PathActionMenu") as PathActionMenu
	var book_ui: BookReaderUI = main_node.get_node("UILayer/UIRoot/BookReaderUI") as BookReaderUI

	var viewport: SubViewport = main_node.world_viewport
	var container: SubViewportContainer = main_node.world_viewport_container
	_assert_true(viewport.size == Vector2i(540, 480) and container.stretch_shrink == 2 and container.stretch, "Pixel viewport at 2x")
	_assert_true(container.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and viewport.snap_2d_transforms_to_pixel and viewport.snap_2d_vertices_to_pixel, "Pixel sampling and snapping")
	_assert_true(ProjectSettings.get_setting("display/window/size/viewport_width") == 1080 and ProjectSettings.get_setting("display/window/size/viewport_height") == 960, "HD viewport dimensions")
	_assert_true(main_node.has_node("SfxPlayer"), "Main scene must include SfxPlayer")
	_assert_true(main_node.prelude.visible and not GameState.can_player_move(), "New journey starts on the old bridge")
	for action: String in ["cancel", "cancel", "open_save_menu", "open_journal", "cancel", "interact"]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		get_viewport().push_input(event, true)
	_assert_true(not main_node.prelude.visible and not main_node.save_menu.visible and not book_ui.visible, "Skip stays modal")
	_assert_true(dlg.is_dialogue_active(), "Intro wakeup dialogue should open on start")
	_assert_true(dlg.stage_badge.text.is_empty(), "Wakeup has no generic event tag")
	_assert_true("HP" in main_node.hud.party_label.text and "Tab" not in main_node.hud.party_label.text, "Exploration strip is reserved for vitals")
	_assert_true(_count_interactables(world_map) == 7, "Raine house should spawn 7 interactables")
	var desk: Interactable = world_map.entities_layer.get_node("Obj_raine_desk")
	_assert_true(desk.prop_sprite.draw.is_connected(desk._draw_oilpaper), "Desk retains the paper extension after skipping")
	_assert_true(world_map.ground_layer.get_used_cells().size() > 100, "Raine house should populate 32x32 2.5D TileMapLayer")
	_assert_true(world_map.player.anim_sprite.sprite_frames.has_animation("run_left"), "Player must load 4-dir walk/run SpriteFrames")
	_assert_true(world_map.player.anim_sprite.sprite_frames.get_frame_count("walk_down") == 8, "Walk cycle must have 8 timing frames")
	_assert_true(world_map.lights_layer.get_child_count() > 0, "Raine house should spawn PointLight2D atmosphere lights")

	world_map.load_room(GameConstants.TOWN_ROOM_ID, "from_house")
	await get_tree().process_frame
	_assert_true(_count_interactables(world_map) == 29, "Wheat town should spawn 19 props and 10 NPCs at 10 AM")
	_assert_true(world_map.ground_layer.get_used_cells().size() == 46 * 74, "Wheat town should be a large scrollable 2.5D map")
	_assert_true(world_map.player.camera.limit_right >= 1400, "Camera2D must scroll across large Wheat Town")
	_assert_true(world_map.collision_bodies.get_child_count() > 10, "Wheat town buildings and trees must spawn Y-sort base colliders")
	_assert_true(world_map.lights_layer.get_child_count() >= 8, "Wheat town should spawn lamp & Wind Seal PointLight2D lights")
	_assert_true(world_map.cloud_shadow_overlay.visible, "Outdoor Wheat town should enable drifting cloud shadows")

	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	pa_menu.open_for_target(GameState.get_interactable_summary("pickle_jar_01"))
	_assert_true(pa_menu.is_menu_open(), "PathActionMenu should open for pickle_jar_01")
	pa_menu.close_menu()

	GameState.apply_actions_batch([
		{ "type": GameConstants.EFFECT_UNLOCK_BOOK, "id": "book_greenfield_guide" },
		{ "type": GameConstants.EFFECT_UNLOCK_CODEX, "id": "codex_pickle_jar" },
		{ "type": GameConstants.EFFECT_UNLOCK_SKIT, "id": "skit_shield_egg" },
	])
	var entries: Array[Array] = [DataManager.books.keys(), DataManager.codex_entries.keys(), GameState.inventory.keys(), DataManager.skits.keys()]
	var unlocked: Array[Array] = [GameState.unlocked_books, GameState.unlocked_codex, GameState.inventory.keys(), GameState.unlocked_skits]
	for tab_i in range(8):
		book_ui.open_journal(tab_i)
		_assert_true(book_ui.is_journal_open() and book_ui._active_tab == tab_i, "Journal tab %d" % tab_i)
		_assert_true(book_ui.party_panel.visible == (tab_i in [4, 5]), "Party view on journal tab %d" % tab_i)
		if tab_i < entries.size():
			_check_journal_entries(book_ui, entries[tab_i], unlocked[tab_i])
	book_ui.close_journal()
	_assert_true(not book_ui.is_journal_open(), "Journal must close")

	main_node.queue_free()
	await get_tree().process_frame


func _check_journal_entries(book: BookReaderUI, entries: Array, unlocked: Array) -> void:
	_assert_true(book.list_vbox.get_child_count() == entries.size(), "All journal entries are listed")
	for row: Button in book.list_vbox.get_children():
		var id: String = row.get_meta("id")
		_assert_true(entries[row.get_index()] == id, "List order for " + id)
		_assert_true(not row.text.is_empty() and row.text == row.tooltip_text, "Tooltip for " + id)
		_assert_true(row.disabled == (id not in unlocked), "Availability of " + id)
		if row.disabled:
			_assert_true(row.pressed.get_connections().is_empty(), "No action for locked entry " + id)
		else:
			row.pressed.emit()
			_assert_true(book._row == row.get_index(), "Select the clicked entry " + id)


func _count_interactables(world_map: WorldMap) -> int:
	var entities: Node = world_map.get_node("MapRoot/Entities")
	var count: int = 0
	for child in entities.get_children():
		if child is Interactable:
			count += 1
	return count


func _clean_test_saves(path: String) -> void:
	if not path.begins_with(_save_root) or not DirAccess.dir_exists_absolute(path):
		return
	for directory: String in DirAccess.get_directories_at(path):
		_clean_test_saves(path.path_join(directory))
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
