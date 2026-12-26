extends Node

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")

var _failures: Array[String] = []
var _checks_run: int = 0


func _ready() -> void:
	call_deferred("_run_all_tests")


func _assert_true(condition: bool, message: String) -> void:
	_checks_run += 1
	if not condition:
		_failures.append(message)


func _assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	_checks_run += 1
	if actual != expected:
		_failures.append("%s (expected=%s, actual=%s)" % [message, str(expected), str(actual)])


func _run_all_tests() -> void:
	_test_data_manager_integrity()
	_test_game_state_progression_and_effects()
	_test_save_load_roundtrip_and_resilience()
	_test_all_data_contracts()
	await _test_main_scene_integration_smoke()

	if _failures.is_empty():
		print("ALL TESTS PASSED (%d assertions)" % _checks_run)
		get_tree().quit(0)
	else:
		print("TESTS FAILED (%d/%d assertions failed):" % [_failures.size(), _checks_run])
		for f: String in _failures:
			print("  - " + f)
		get_tree().quit(1)


func _test_data_manager_integrity() -> void:
	_assert_eq(DataManager.interactables.size(), 12, "Expected 12 interactables")
	_assert_eq(DataManager.books.size(), 3, "Expected 3 books")
	_assert_eq(DataManager.codex_entries.size(), 5, "Expected 5 codex entries")
	_assert_eq(DataManager.items.size(), 5, "Expected 5 items")
	_assert_eq(DataManager.enemies.size(), 3, "Expected 3 enemies")

	var bed_copy: Dictionary = DataManager.get_interactable("bed")
	bed_copy["display_name"] = "MUTATED"
	var bed_fresh: Dictionary = DataManager.get_interactable("bed")
	_assert_true(String(bed_fresh.get("display_name", "")) != "MUTATED", "DataManager must return defensive deep copies")


func _test_game_state_progression_and_effects() -> void:
	GameState.reset_state()

	var emit_count: Array[int] = [0]
	var counter_cb: Callable = func() -> void: emit_count[0] += 1
	EventBus.state_changed.connect(counter_cb)

	var s0: Dictionary = GameState.resolve_interactable_stage("bed")
	_assert_eq(int(s0.get("stage_index", -1)), 0, "bed starts at stage 0")
	GameState.complete_interactable_stage("bed", s0["stage"] as Dictionary, false)

	var s1: Dictionary = GameState.resolve_interactable_stage("bed")
	_assert_eq(int(s1.get("stage_index", -1)), 1, "bed advances to stage 1")
	GameState.complete_interactable_stage("bed", s1["stage"] as Dictionary, false)

	var s2: Dictionary = GameState.resolve_interactable_stage("bed")
	_assert_eq(int(s2.get("stage_index", -1)), 2, "bed advances to stage 2")
	emit_count[0] = 0
	GameState.apply_effects((s2["stage"] as Dictionary).get("effects", []))
	_assert_eq(emit_count[0], 1, "apply_effects must batch state_changed into a single emit")
	GameState.complete_interactable_stage("bed", s2["stage"] as Dictionary, false)

	_assert_eq(GameState.gold, GameConstants.DEFAULT_GOLD + 15, "bed stage 2 grants 15 gold")
	_assert_eq(int(GameState.inventory.get("crumb_biscuit", 0)), 1, "bed stage 2 grants crumb_biscuit")
	_assert_true("codex_biscuit_relic" in GameState.unlocked_codex, "bed stage 2 unlocks codex_biscuit_relic")

	GameState.apply_effects([{ "type": GameConstants.EFFECT_UNLOCK_CODEX, "codex_id": "codex_biscuit_relic" }])
	_assert_eq(GameState.unlocked_codex.size(), 1, "unlock_codex must be idempotent")

	var s3: Dictionary = GameState.resolve_interactable_stage("bed")
	_assert_eq(int(s3.get("stage_index", -1)), 3, "bed reaches final loop stage 3")
	GameState.complete_interactable_stage("bed", s3["stage"] as Dictionary, false)
	var s4: Dictionary = GameState.resolve_interactable_stage("bed")
	_assert_eq(int(s4.get("stage_index", -1)), 3, "bed stays on final loop stage 3")

	var door_before: Dictionary = GameState.resolve_interactable_stage("door")
	_assert_true(not bool(door_before.get("is_override", false)), "door uses normal stage before 8 explored objects")

	var ids_to_explore: Array[String] = [
		"alarm_clock", "bookshelf", "desk", "window", "poster", "wardrobe", "plant"
	]
	for obj_id: String in ids_to_explore:
		var resolved: Dictionary = GameState.resolve_interactable_stage(obj_id)
		GameState.complete_interactable_stage(obj_id, resolved["stage"] as Dictionary, false)

	var door_after: Dictionary = GameState.resolve_interactable_stage("door")
	_assert_true(bool(door_after.get("is_override", false)), "door switches to override stage after 8 explored objects")

	EventBus.state_changed.disconnect(counter_cb)


func _test_save_load_roundtrip_and_resilience() -> void:
	GameState.reset_state()
	GameState.apply_effects([
		{ "type": GameConstants.EFFECT_ADD_GOLD, "amount": 40 },
		{ "type": GameConstants.EFFECT_GIVE_ITEM, "item_id": "lucky_sock", "count": 2 },
		{ "type": GameConstants.EFFECT_UNLOCK_BOOK, "book_id": "book_slacker_guide" },
		{ "type": GameConstants.EFFECT_UNLOCK_CODEX, "codex_id": "codex_slime" },
		{ "type": GameConstants.EFFECT_SET_FLAG, "flag": "test_flag" },
	])
	var snapshot: Dictionary = GameState.to_save_dict()
	_assert_eq(int(snapshot.get("schema_version", 0)), GameConstants.SAVE_SCHEMA_VERSION, "save includes schema_version")

	GameState.reset_state()
	GameState.from_save_dict(snapshot)
	_assert_eq(GameState.gold, GameConstants.DEFAULT_GOLD + 40, "roundtrip preserves gold")
	_assert_eq(int(GameState.inventory.get("lucky_sock", 0)), 2, "roundtrip preserves inventory")
	_assert_true("book_slacker_guide" in GameState.unlocked_books, "roundtrip preserves books")
	_assert_true("codex_slime" in GameState.unlocked_codex, "roundtrip preserves codex")
	_assert_true(GameState.has_flag("test_flag"), "roundtrip preserves flags")

	var dirty_save: Dictionary = {
		"schema_version": 1,
		"current_room_id": "deleted_room",
		"inventory": { "deleted_item": 5, "lucky_sock": 1 },
		"unlocked_books": ["deleted_book", "book_slacker_guide"],
		"unlocked_codex": ["deleted_codex", "codex_slime"],
		"gold": -99,
	}
	GameState.from_save_dict(dirty_save)
	_assert_eq(GameState.current_room_id, GameConstants.DEFAULT_ROOM_ID, "invalid room falls back to default")
	_assert_eq(GameState.gold, 0, "negative gold clamped to 0")
	_assert_true(not GameState.inventory.has("deleted_item"), "invalid item filtered on load")
	_assert_eq(GameState.unlocked_books.size(), 1, "invalid book filtered on load")
	_assert_eq(GameState.unlocked_codex.size(), 1, "invalid codex filtered on load")


func _test_all_data_contracts() -> void:
	for obj_key: Variant in DataManager.interactables.keys():
		var obj: Dictionary = DataManager.interactables[obj_key] as Dictionary
		var stages: Array = obj.get("stages", [])
		_assert_true(not stages.is_empty(), "interactable %s has stages" % str(obj_key))
		var all_stages: Array = []
		all_stages.append_array(stages)
		all_stages.append_array(obj.get("override_stages", []))
		for st_var: Variant in all_stages:
			var st: Dictionary = st_var as Dictionary
			var lines: Array = st.get("lines", [])
			_assert_true(not lines.is_empty(), "stage has lines in %s" % str(obj_key))
			for line_var: Variant in lines:
				var line: Dictionary = line_var as Dictionary
				var mood: String = String(line.get("mood", GameConstants.MOOD_NEUTRAL))
				_assert_true(mood in GameConstants.VALID_MOODS, "valid mood %s" % mood)
			for eff_var: Variant in st.get("effects", []):
				var eff: Dictionary = eff_var as Dictionary
				var etype: String = String(eff.get("type", ""))
				_assert_true(etype in GameConstants.VALID_EFFECT_TYPES, "valid effect type %s" % etype)


func _test_main_scene_integration_smoke() -> void:
	GameState.reset_state()
	var main_node: Node = MAIN_SCENE.instantiate()
	add_child(main_node)
	await get_tree().process_frame
	await get_tree().process_frame

	var entities: Node = main_node.get_node("WorldViewportContainer/WorldViewport/RoomBedroom/RoomRoot/Entities")
	var interact_count: int = 0
	var cat_node: Interactable = null
	for child: Node in entities.get_children():
		if child is Interactable:
			interact_count += 1
			var inter_node: Interactable = child as Interactable
			if inter_node.interactable_id == "cat_cushion":
				cat_node = inter_node
	_assert_eq(interact_count, 12, "RoomBedroom spawns 12 Interactable nodes from rooms.json")
	_assert_true(cat_node != null, "cat_cushion interactable exists")

	var dlg: DialogueBox = main_node.get_node("UILayer/UIRoot/DialogueBox") as DialogueBox
	_assert_true(dlg.is_dialogue_active(), "intro dialogue opens on launch")
	_assert_eq(GameState.ui_mode, GameConstants.UIMode.DIALOGUE, "ui_mode is DIALOGUE during intro")

	var guard: int = 0
	while dlg.is_dialogue_active() and guard < 20:
		dlg.advance_or_complete_for_test()
		guard += 1
	_assert_true(not dlg.is_dialogue_active(), "intro dialogue closes cleanly")
	_assert_eq(GameState.ui_mode, GameConstants.UIMode.EXPLORE, "ui_mode restores to EXPLORE")
	_assert_true(GameState.has_flag(GameConstants.INTRO_DONE_FLAG), "intro_done flag set after intro")

	for _step: int in range(3):
		cat_node.interact()
		guard = 0
		while dlg.is_dialogue_active() and guard < 20:
			dlg.advance_or_complete_for_test()
			guard += 1
	_assert_eq(GameState.ui_mode, GameConstants.UIMode.EXPLORE, "ui_mode restores after choice branch")
	_assert_eq(int(GameState.inventory.get("cat_mint_candy", 0)), 1, "choice branch rewards cat_mint_candy")

	var book_ui: BookReaderUI = main_node.get_node("UILayer/UIRoot/BookReaderUI") as BookReaderUI
	book_ui.open_journal(0)
	_assert_eq(GameState.ui_mode, GameConstants.UIMode.JOURNAL, "ui_mode switches to JOURNAL")
	book_ui.open_journal(1)
	book_ui.open_journal(2)
	book_ui.close_journal()
	_assert_eq(GameState.ui_mode, GameConstants.UIMode.EXPLORE, "ui_mode restores after closing journal")

	main_node.queue_free()
	await get_tree().process_frame
