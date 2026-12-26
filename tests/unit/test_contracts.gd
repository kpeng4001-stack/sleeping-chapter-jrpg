extends RefCounted

var _assert_true: Callable


func run(check: Callable) -> void:
	_assert_true = check
	_test_region_merge()
	DataManager.reload_all()
	_test_read_only_tables()
	_test_record_queries()
	var icon_path: String = ProjectSettings.get_setting("application/config/icon")
	var icon: Texture2D = load(icon_path) as Texture2D
	_assert_true.call(icon_path == GameConstants.DEFAULT_PORTRAIT_PATH and icon != null and icon.get_width() == icon.get_height(), "Project icon shares the narrator compass")
	_test_input_actions()
	_test_journey()
	_test_batch_notifications()
	_test_handover()
	_test_invalid_inputs()
	_test_enemy_codex()
	_test_exploration_feedback()


func _test_journey() -> void:
	GameState.reset_new_game()
	var fresh: Dictionary = GameState.to_save_dict()
	_assert_true.call(GameState.journey_progress().papers.is_empty(), "No future pages during childhood")
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	var dawn: Dictionary = GameState.journey_progress()
	_assert_true.call(dawn.completed == ["home"] and dawn.current == "signature" and dawn.papers.size() == 3, "Only childhood and the night are recorded")
	_assert_true.call("登" in dawn.papers.back().note and "米娅" not in str(dawn), "No future orders")
	dawn.papers[0].note = ""
	GameState.set_flag("flag_joe_letter_01_done")
	_assert_true.call(GameState.journey_progress().papers[0].note != "" and GameState.journey_progress().goal == dawn.goal, "Read copies and optional errands cannot change progress")
	var legacy: Dictionary = fresh.duplicate(true)
	legacy.flags = {"flag_boss_windmill_defeated": true}
	GameState.from_save_dict(legacy)
	_assert_true.call("原图" in GameState.journey_progress().goal and "通行证" not in str(GameState.journey_progress()), "Victory checkpoint before handoff")
	legacy.flags = {"flag_prologue_seal_obtained": true}
	GameState.from_save_dict(legacy)
	var seal: Dictionary = GameState.journey_progress()
	_assert_true.call(seal.papers.size() == 8 and "米娅" in seal.papers.back().waiting and "第一条风信" not in str(seal), "Recover old permit and loan without gate spoilers")
	GameState.set_flag("flag_prologue_completed")
	GameState.set_flag("flag_prologue_completed")
	var finished: Dictionary = GameState.journey_progress()
	_assert_true.call(finished.completed == ["home", "signature"] and finished.papers.size() == 9 and finished.papers.back().id == "first_report", "Signed report is unique")
	GameState.from_save_dict(GameState.to_save_dict())
	_assert_true.call(GameState.journey_progress() == finished and "lunchboxes" not in str(finished), "Save restores only written pages")
	GameState.reset_new_game()


func _test_region_merge() -> void:
	var regions: RegionTables = RegionTables.new()
	var first: Dictionary = {"rooms": {"west": {"id": "west", "region": "plain", "target": "east"}}}
	var second: Dictionary = {"rooms": {"east": {"id": "east", "region": "ridge"}}}
	_assert_true.call(regions.add_shard("plain", "rooms", first).is_empty(), "Load initial shard")
	_assert_true.call(regions.add_shard("ridge", "rooms", second).is_empty(), "Load linked shard")
	var rooms: Dictionary = regions.sections.rooms
	_assert_true.call(rooms.keys() == ["west", "east"] and rooms.has(rooms.west.target), "Ordered regions and forward links")
	var conflict: Dictionary = {"rooms": {"other": {"id": "other", "region": "ridge"}, "west": {"id": "west", "region": "ridge"}}}
	_assert_true.call("west" in regions.add_shard("ridge", "rooms", conflict), "Report duplicate ID")
	_assert_true.call(not rooms.has("other") and rooms.west.region == "plain", "Reject whole conflicting shard")
	for bad: Variant in [null, {}, {"rooms": []}, {"rooms": {}, "unknown": {}}, {"rooms": {"x": {"id": "y"}}}, {"rooms": {"x": {"id": "x", "region": "plain"}}}]:
		_assert_true.call(not regions.add_shard("ridge", "rooms", bad).is_empty(), "Reject malformed or misplaced room")
	_assert_true.call(regions.add_shard("ridge", "dialogues", {"dialogues": {}}).is_empty(), "Empty dialogue section")


func _test_read_only_tables() -> void:
	for table: String in ["rooms", "interactables", "dialogues"]:
		var expected: Dictionary = {}
		for directory: String in DataManager.REGION_DIRS.values():
			var path: String = directory.path_join(table + ".json")
			var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
			for key: String in parsed[table]:
				_assert_true.call(not expected.has(key), "Unique regional ID " + key)
				expected[key] = parsed[table][key]
		var source: Dictionary = DataManager.get(table)
		_assert_true.call(not source.is_empty() and source == expected and source.keys() == expected.keys(), "Merged table matches all files " + table)
		_check_read_only(source, table, true)
	for table: String in DataManager.DATA_PATHS:
		if table == "town_life":
			continue
		var source: Dictionary = DataManager.get("codex_entries" if table == "codex" else table)
		var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DataManager.DATA_PATHS[table]))
		var expected: Dictionary = parsed["entries" if table == "codex" else table]
		_assert_true.call(not source.is_empty() and source == expected, "Loaded table matches JSON " + table)
		_check_read_only(source, table, true)
	var original: Dictionary = DataManager.characters.raine
	_assert_true.call(original.stats.is_read_only() and original.skills.is_read_only(), "Nested config must be read-only")
	var copy: Dictionary = DataManager.get_character("raine")
	copy.stats.atk = 0
	copy.skills.clear()
	_assert_true.call(original.stats.atk > 0 and not original.skills.is_empty(), "Working copies remain writable and isolated")
	var shifts: Array = DataManager.town.periods("npc_postman_joe")
	shifts[0].stops.clear()
	_assert_true.call(not DataManager.town.periods("npc_postman_joe")[0].stops.is_empty(), "Schedule queries isolate stops")


func _test_record_queries() -> void:
	var malformed: Dictionary = {"text": "broken", "array": [], "empty": null}
	for key: String in malformed:
		_assert_true.call(DataManager._copy_record(malformed, key).is_empty(), "Reject non-record " + key)
	var getters: Dictionary = {
		"characters": DataManager.get_character,
		"path_actions": DataManager.get_path_action,
		"rooms": DataManager.get_room,
		"npcs": DataManager.get_npc,
		"interactables": DataManager.get_interactable,
		"shops": DataManager.get_shop,
		"dialogues": DataManager.get_dialogue,
		"books": DataManager.get_book,
		"skits": DataManager.get_skit,
		"codex_entries": DataManager.get_codex_entry,
		"items": DataManager.get_item,
		"skills": DataManager.get_skill,
		"enemies": DataManager.get_enemy,
		"encounters": DataManager.get_encounter,
	}
	for table: String in getters:
		var query: Callable = getters[table]
		var source: Dictionary = DataManager.get(table)
		var missing: Dictionary = query.call("__unknown__")
		_assert_true.call(missing.is_empty(), "Missing record should return {} for " + table)
		for key: String in source:
			var record: Dictionary = query.call(key)
			var path: String = table + "." + key
			_assert_true.call(record == source[key], "Query must match " + path)
			_check_read_only(record, path, false)
			record.clear()
			_assert_true.call(not source[key].is_empty() and query.call(key) == source[key], "Isolated query " + path)


func _test_input_actions() -> void:
	var script: GDScript = preload("res://scripts/core/constants.gd")
	var constants: Dictionary = script.get_script_constant_map()
	var actions: Array[String] = []
	for key: String in constants:
		if not key.begins_with("ACTION_"):
			continue
		var action: String = constants[key]
		_assert_true.call(not actions.has(action), "Duplicate input action " + action)
		actions.append(action)
		_assert_true.call(InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty(), "Missing binding " + action)
	_assert_true.call(actions.size() == 17, "Expected 17 registered player actions")


func _check_read_only(value: Variant, path: String, frozen: bool) -> void:
	if value is Dictionary:
		var object: Dictionary = value
		_assert_true.call(object.is_read_only() == frozen, "Unexpected dictionary mutability " + path)
		for key: String in object:
			_check_read_only(object[key], path + "." + key, frozen)
	elif value is Array:
		var entries: Array = value
		_assert_true.call(entries.is_read_only() == frozen, "Unexpected array mutability " + path)
		for i in range(entries.size()):
			_check_read_only(entries[i], "%s[%d]" % [path, i], frozen)


func _test_batch_notifications() -> void:
	GameState.reset_new_game()
	var observed: Array[int] = []
	var listener: Callable = func() -> void:
		observed.append(GameState.gold)
		if observed.size() == 1:
			GameState.record_default_inspection("raine_desk")
	EventBus.state_changed.connect(listener)
	GameState.apply_actions_batch([
		{"type": GameConstants.EFFECT_ADD_GOLD, "amount": 2},
		{"type": GameConstants.EFFECT_ADD_GOLD, "amount": 3},
	])
	EventBus.state_changed.disconnect(listener)
	_assert_true.call(observed == [GameConstants.DEFAULT_GOLD + 5], "One notification after batch, no recursive notification")
	GameState.reset_new_game()


func _test_handover() -> void:
	GameState.reset_new_game()
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	GameState.set_flag("flag_prologue_seal_obtained")
	var late: Dictionary = GameState.resolve_default_interaction("npc_roland").entry
	_assert_true.call(not late.has("choices"), "Missing kerchief leaves a lead, no exchange")
	var old: Dictionary = GameState.to_save_dict()
	old.schema_version = 4
	old.erase("equipped")
	old.inventory.roland_kerchief = 1
	old.inspect_counts = {"town_haystack": 2, "npc_roland": 8}
	GameState.from_save_dict(old)
	_assert_true.call(not GameState.get_interactable_summary("npc_roland").is_exhausted, "Show the offer even after repeated conversations")
	var offer: Dictionary = GameState.resolve_default_interaction("npc_roland").entry
	_assert_true.call(offer.get("choices", []).size() == 2, "Older saves can return an existing kerchief")
	if not offer.has("choices"):
		GameState.reset_new_game()
		return
	var actions: Array = offer.choices[0].actions
	GameState.set_flag("flag_prologue_seal_obtained", false)
	_assert_true.call(not GameState.resolve_default_interaction("npc_roland").entry.has("choices"), "No early exchange")
	GameState.apply_actions_batch(actions)
	_assert_true.call(GameState.inventory == old.inventory and GameState.gold == old.gold, "Recheck prerequisite at commit")
	GameState.set_flag("flag_prologue_seal_obtained")
	GameState.consume_item("roland_kerchief")
	GameState.apply_actions_batch(actions)
	_assert_true.call(not GameState.has_flag("flag_returned_roland_kerchief") and GameState.gold == old.gold and GameState.get_item_count("roast_skewer") == old.inventory.roast_skewer, "Missing item cannot pay out")
	GameState.from_save_dict(old)
	var observations: Array[Array] = []
	var listener: Callable = func() -> void:
		observations.append([GameState.has_flag("flag_returned_roland_kerchief"), GameState.get_item_count("roland_kerchief"), GameState.get_item_count("roast_skewer"), GameState.gold])
	EventBus.state_changed.connect(listener)
	GameState.apply_actions_batch(actions)
	EventBus.state_changed.disconnect(listener)
	_assert_true.call(observations == [[true, 0, old.inventory.roast_skewer + 2, old.gold + 40]], "Observe one complete handover")
	_assert_true.call(GameState.get_interactable_summary("npc_roland").is_exhausted, "Clear offer marker when finished")
	var claimed: Dictionary = GameState.to_save_dict()
	claimed.inventory.roland_kerchief = 1
	GameState.from_save_dict(claimed)
	GameState.apply_actions_batch(actions)
	_assert_true.call(not GameState.resolve_default_interaction("npc_roland").entry.has("choices"), "Completed quest wins over duplicate inventory")
	_assert_true.call(GameState.inventory == claimed.inventory and GameState.gold == claimed.gold, "Stale handover cannot spend or award twice")
	GameState.reset_new_game()


func _test_invalid_inputs() -> void:
	var before: int = GameState.get_item_count("roast_skewer")
	for qty: int in [-1, 0, before + 1]:
		_assert_true.call(not GameState.consume_item("roast_skewer", qty), "Reject invalid quantity")
	_assert_true.call(GameState.get_item_count("roast_skewer") == before, "Failed consumption cannot change inventory")
	var data: Dictionary = GameState.to_save_dict()
	data.party_ids = [null, 1, {}, "raine", "raine", "hilda"]
	data.unlocked_books = [false, [], "book_battle_memo", "book_battle_memo"]
	GameState.from_save_dict(data)
	_assert_true.call(GameState.party_ids == ["raine", "hilda"], "Restore only known, distinct party IDs")
	_assert_true.call(GameState.unlocked_books == ["book_battle_memo"], "Restore only known, distinct books")
	GameState.reset_new_game()


func _test_enemy_codex() -> void:
	for id: String in DataManager.enemies:
		var enemy: Dictionary = DataManager.get_enemy(id)
		if enemy.get("codex_id", "") == "":
			continue
		var entry: Dictionary = DataManager.get_codex_entry(enemy.codex_id)
		var tags: PackedStringArray = []
		for tag: String in enemy.weaknesses:
			tags.append(GameConstants.BATTLE_TAGS[tag])
		var stats: String = "护盾 %d · 弱点：%s" % [enemy.max_shield, " / ".join(tags)]
		_assert_true.call(entry.title == enemy.name and entry.subtitle.ends_with(stats), "Codex matches battle data for " + id)
		if entry.subtitle.begins_with("Lv."):
			_assert_true.call(entry.subtitle.begins_with("Lv.%d · " % enemy.level), "Codex level for " + id)


func _test_exploration_feedback() -> void:
	GameState.reset_new_game()
	var region: String = GameConstants.DEFAULT_REGION_ID
	var notices: Array[String] = []
	var capture: Callable = func(message: String, accent: String) -> void:
		if accent == GameConstants.TOAST_INFO:
			notices.append(message)
	EventBus.toast_requested.connect(capture)
	var total: int = GameState.get_region_progress(region)
	for id: String in DataManager.interactables:
		var data: Dictionary = DataManager.get_interactable(id)
		if not data.get("path_actions", {}).has("inspect") or DataManager.get_room(data.room).region != region:
			continue
		var before: int = GameState.get_region_progress(region)
		var result: Dictionary = GameState.resolve_path_action(id, "inspect")
		var effects: Array = result.get("actions", [])
		for effect: Dictionary in effects:
			if effect.type == GameConstants.EFFECT_ADD_MAP_PROGRESS and effect.get("region", region) == region:
				total += int(effect.amount)
		notices.clear()
		GameState.apply_actions_batch(effects)
		var current: int = GameState.get_region_progress(region)
		_assert_true.call(current == mini(total, 100), "Exploration total for " + id)
		if current > before:
			_assert_true.call("区域探索度 +%d%%（当前 %d%%）" % [current - before, current] in notices, "Actual progress gain for " + id)
	_assert_true.call(total >= 100, "Greenfield exploration can reach 100%")
	notices.clear()
	GameState.apply_actions_batch([{"type": GameConstants.EFFECT_ADD_MAP_PROGRESS, "amount": 1}])
	_assert_true.call(notices.is_empty(), "No phantom gain at cap")
	EventBus.toast_requested.disconnect(capture)
	GameState.reset_new_game()
