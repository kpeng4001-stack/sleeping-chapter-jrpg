extends RefCounted

class ReplacedFiles extends "res://autoload/data_manager.gd":
	var broken: String

	func _read_document(path: String) -> Dictionary:
		var data: Dictionary = super._read_document(path)
		if broken == "":
			return data
		if path.ends_with("greenfield/rooms.json"):
			data.rooms[GameConstants.TOWN_ROOM_ID].name = "新草稿"
		match broken:
			"items":
				if data.has("items"):
					return {"items": {}}
			"skills":
				if data.has("skills"):
					data.skills[data.skills.keys()[0]].id = "wrong"
			"town_life":
				if data.has("town_life"):
					data.town_life.erase("residents")
			"town_life/sky":
				if data.has("town_life"):
					data.town_life.sky[0].erase("label")
			"journey":
				if data.has("journey"):
					data.journey.milestones = {"incomplete": {}}
			"journey/board":
				if data.has("journey"):
					data.journey.erase("commissions")
			"audio":
				if data.has("audio"):
					data.audio.levels.erase("music")
			"battle_rules":
				if data.has("battle_rules"):
					data.battle_rules.erase("growth")
			"encounters":
				if data.has("encounters"):
					data.extra = {}
			"rooms":
				if path.ends_with("red_canyon/rooms.json"):
					return {}
		return data

var _assert_true: Callable


func run(check: Callable) -> void:
	_assert_true = check
	_test_region_merge()
	_test_failed_reload()
	_assert_true.call(DataManager.reload_all().is_empty(), "Reload production data")
	_test_read_only_tables()
	_test_record_queries()
	_test_visual_requests()
	var icon_path: String = ProjectSettings.get_setting("application/config/icon")
	var icon: Texture2D = load(icon_path) as Texture2D
	_assert_true.call(icon_path == GameConstants.DEFAULT_PORTRAIT_PATH and icon != null and icon.get_width() == icon.get_height(), "Project icon shares the narrator compass")
	_test_input_actions()
	_test_journey()
	_test_story_visits()
	_test_story_checkpoints()
	_test_sky()
	_test_batch_notifications()
	_test_path_commit()
	_test_path_catalog()
	_test_handover()
	_test_invalid_inputs()
	_test_invalid_interactions()
	_test_invalid_effects()
	for group: String in ["interactables", "dialogues", "rooms", "skits"]:
		_check_effects(DataManager.get(group), group)
	_test_enemy_codex()
	_test_exploration_feedback()


func _test_visual_requests() -> void:
	var loader := ReplacedFiles.new()
	var town: Dictionary = DataManager.rooms[GameConstants.TOWN_ROOM_ID]
	var sheet: String = DataManager.npcs[town.npcs.front().npc_id].sprite_frames
	var texture: String = town.decorations.front().sprite_path
	var absent: String = texture.get_basename() + "_missing.png"
	var batch: PackedStringArray = [town.tileset, sheet, texture, sheet, "", absent]
	for npc: Dictionary in DataManager.npcs.values():
		batch.append(npc.sprite_frames)
	loader.prepare_visuals(batch)
	loader._process(0.0)
	_assert_true.call(loader._loading.size() <= loader.MAX_ART_REQUESTS and loader._upcoming.size() < batch.size(), "Limit concurrent preparations and drop duplicates")
	_assert_true.call(absent not in loader._loading and loader.load_tileset("") == null, "Do not schedule a missing file")
	var terrain: TileSet = loader.load_tileset(town.tileset)
	var frames: SpriteFrames = loader.load_sprite_frames(sheet)
	var icon: Texture2D = loader.load_texture(texture)
	_assert_true.call(terrain != null and terrain == loader.load_tileset(town.tileset), "Join and reuse the pending terrain")
	_assert_true.call(frames != null and frames == loader.load_sprite_frames(sheet), "Join and reuse pending sprite animation")
	_assert_true.call(icon != null and icon == loader.load_texture(texture), "Join and reuse a pending texture")
	loader.prepare_visuals(PackedStringArray([texture]))
	loader._process(0.0)
	_assert_true.call(loader._upcoming.keys() == [texture] and loader._pending.is_empty(), "New route replaces waiting work")
	loader._exit_tree()
	_assert_true.call(loader._loading.is_empty() and loader._upcoming.is_empty(), "Release completed and outstanding work on exit")
	loader.free()


func _test_dawn_clues() -> void:
	GameState.begin_journey()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	var before: Dictionary = GameState.to_save_dict()
	_assert_true.call(GameState.journey_progress().papers.size() == 2 and DataManager.journey.inscription not in str(GameState.journey_progress()), "The journal cannot reveal the decree before looking outside")
	GameState.record_default_inspection("raine_window")
	_assert_true.call(GameState.journey_progress().papers.back().id == "menu", "Tracing the window adds the half menu")
	GameState.from_save_dict(before)
	GameState.set_current_room("room_raine_living")
	GameState.from_save_dict(GameState.to_save_dict())
	_assert_true.call(GameState.journey_progress().papers.size() == 2, "Leaving the attic and reloading do not imply tracing the window")
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.from_save_dict(GameState.to_save_dict())
	_assert_true.call(GameState.journey_progress().papers.back().id == "menu" and not GameState.has_explored("raine_window"), "The street supplies the missed clue without consuming the window visit")


func _test_journey() -> void:
	_test_dawn_clues()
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


func _test_story_visits() -> void:
	GameState.reset_new_game()
	var blank: Dictionary = GameState.to_save_dict()
	for flag: String in ["flag_seen_pickle_seal", "flag_prologue_seal_obtained", "flag_ch1_completed"]:
		var save: Dictionary = blank.duplicate(true)
		save.flags[flag] = true
		GameState.from_save_dict(save)
		_assert_true.call(GameState.has_flag("flag_seen_pickle_seal") and GameState.get_inspect_count("pickle_jar_01") == 1, "Recover a missing gate visit from " + flag)
		_assert_true.call(GameState.flags == save.flags and GameState.to_save_dict().flags == save.flags, "Implied visits do not backfill story flags")
		_assert_true.call(GameState.evaluate_condition({"flag": "flag_seen_pickle_seal"}, "") and GameState.quest_log().has("seventh_bell"), "Gate, route hints and quest visibility agree")
		_assert_true.call(GameState.get_item_count("green_wind_seal") == 0 and GameState.gold == blank.gold, "No replayed rewards on recovery")
		var repaired: Dictionary = GameState.to_save_dict()
		GameState.from_save_dict(repaired)
		_assert_true.call(GameState.to_save_dict() == repaired, "Restoring a gate visit is idempotent")
	blank.inspect_counts.pickle_jar_01 = 4
	GameState.from_save_dict(blank)
	_assert_true.call(GameState.has_flag("flag_seen_pickle_seal") and GameState.get_inspect_count("pickle_jar_01") == 4, "Keep existing counts and restore the east gate on earlier saves")
	_assert_true.call(GameState.to_save_dict().flags.is_empty(), "An old visit leaves the original flag map unchanged")
	GameState.reset_new_game()
	GameState.resolve_path_action("pickle_jar_01", "inspect")
	GameState.from_save_dict(GameState.to_save_dict())
	_assert_true.call(not GameState.has_flag("flag_seen_pickle_seal") and not GameState.has_explored("pickle_jar_01"), "A path inspection never substitutes for the story visit")
	GameState.set_flag("flag_ch1_boxes")
	_assert_true.call(not GameState.has_explored("canyon_boxes"), "Standalone chapter scenes still preserve ordinary visits")
	GameState.reset_new_game()


func _test_story_checkpoints() -> void:
	var route: Array[String] = [
		GameConstants.INTRO_DONE_FLAG, GameConstants.TOWN_INTRO_DONE_FLAG, "flag_seen_pickle_seal",
		"flag_ruin_wind_puzzle_solved", "flag_roland_headed_to_ruin", "flag_boss_windmill_defeated",
		"flag_bridge_redrawn", "flag_prologue_seal_obtained", GameConstants.SIGNED_PASS, "flag_ch1_arrived",
		"flag_ch1_boxes", "flag_ch1_signal", "flag_ch1_valve", "flag_ch1_track", "flag_ch1_brace",
		"flag_ch1_giant", "flag_ch1_seal_obtained", "flag_ch1_completed", "flag_ch2_arrived",
		"flag_ch2_shore", "flag_ch2_grass", "flag_ch2_abbey", "flag_ch2_rulers",
		"flag_ch2_window", "flag_ch2_glass_revealed", "flag_ch2_zealots", "flag_ch2_ice_thawed",
		"flag_ch2_boss_intro", "flag_ch2_boss_defeated", "flag_ch2_seal_obtained", "flag_ch2_completed",
		"flag_ch3_arrived", "flag_ch3_chalice_checked", "flag_ch3_auction_exposed", "flag_ch3_beacon_turned",
		"flag_ch3_boss_intro", "flag_ch3_boss_defeated", "flag_ch3_seal_obtained", "flag_ch3_completed",
		"flag_ch4_arrived", "flag_ch4_vents_checked", "flag_ch4_saen_rescued", "flag_ch4_plugs_pulled",
		"flag_ch4_airway_cleared", "flag_ch4_boss_intro", "flag_ch4_boss_defeated", "flag_ch4_seal_obtained",
		"flag_ch4_completed", "flag_ch5_arrived", "flag_ch5_library_truth", "flag_ch5_sluice_braced",
		"flag_ch5_boss_intro", "flag_ch5_boss_defeated", "flag_ch5_seal_obtained", "flag_ch5_completed",
		"flag_ch6_arrived", "flag_ch6_clock_synced", "flag_ch6_relay_solved", "flag_ch6_vigil_done",
		"flag_ch6_august_intro", "flag_ch6_august_defeated", "flag_ch6_phase2_ready", "flag_ch6_final_intro",
		"flag_ch6_final_defeated", "flag_compass_recalibrated", "flag_game_cleared"
	]
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	var guard: int = route.find("flag_boss_windmill_defeated")
	var seal_step: int = route.find("flag_prologue_seal_obtained")
	var giant: int = route.find("flag_ch1_giant")
	for i: int in route.size():
		var key: String = route[i]
		save.flags = {key: true}
		GameState.from_save_dict(save)
		for j: int in route.size():
			var recap: bool = i == guard and route[j] == "flag_roland_headed_to_ruin"
			_assert_true.call(GameState.has_flag(route[j]) == (j <= i and not recap), "Recover %s at %s" % [route[j], key])
		_assert_true.call(GameState.encounter_ready("windmill_guardian") == (i < guard), "Guardian at " + key)
		_assert_true.call(GameState.encounter_ready("ember_colossus") == (i < giant), "Colossus at " + key)
		var growth: Dictionary = GameState.progression("raine")
		var expected_exp: int = int(DataManager.battle_rules.growth.quest_exp.get(key, 0)) if i >= seal_step else 0
		_assert_true.call(growth.unlocked == (i >= seal_step) and growth.quest_exp == expected_exp, "Restore access without replaying experience at " + key)
		_assert_true.call(not GameState.has_flag("flag_joe_letter_01_done") and not GameState.has_flag("flag_meadow_home"), "No implied side quest")
		GameState.set_current_room("room_old_windmill_ruin")
		if i == guard:
			_assert_true.call("原图" in GameState.room_hint(), "Bridge hint after defeating the guardian")
		if i == giant:
			GameState.set_current_room("room_ember_hall")
			_assert_true.call("卸煤口" in GameState.room_hint(), "Hall hint after defeating the colossus")
		var migrated: Dictionary = GameState.to_save_dict()
		_assert_true.call(migrated.flags == save.flags and migrated.inventory == save.inventory and migrated.bestiary == save.bestiary, "Unchanged records at " + key)
		GameState.from_save_dict(migrated)
		_assert_true.call(GameState.to_save_dict() == migrated, "Stable checkpoint " + key)
		if key == "flag_ch1_completed":
			_assert_true.call(GameState.journey_progress().completed == ["home", "signature", "lunchboxes"], "Supper cannot point back to town or reveal the snow road")
	_assert_true.call(GameState.journey_progress().completed == ["home", "signature", "lunchboxes", "decree", "convoy", "tide", "sluice", "reply"], "Recover the latest travel notes")
	var final: Dictionary = GameState.to_save_dict()
	var copy: Dictionary = GameState.story_flags()
	_assert_true.call(copy.get("flag_ch1_valve", false) and copy.get("flag_ch1_completed", false), "Return both explicit and inferred gates")
	copy.clear()
	_assert_true.call(GameState.story_flags().size() == route.size(), "Story flag snapshot is isolated")
	var exp_before: int = GameState.progression("raine").quest_exp
	GameState.set_flag("flag_prologue_seal_obtained")
	_assert_true.call(GameState.to_save_dict() == final and GameState.progression("raine").quest_exp == exp_before, "Rewriting an implied completion must not grant retroactive EXP")
	save.erase("bestiary")
	GameState.from_save_dict(save)
	_assert_true.call(GameState.to_save_dict().bestiary.is_empty(), "No invented defeat count for a missing clear marker")
	save.flags = {"flag_ch1_valve": true, "flag_ch1_completed": false}
	GameState.from_save_dict(save)
	_assert_true.call(not GameState.has_flag("flag_ch1_track") and not GameState.has_flag("flag_ch1_completed"), "False flags are not checkpoints")
	_assert_true.call(not GameState.resolve_default_interaction("canyon_valve").entry.has("actions"), "No second ration on return")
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


func _test_failed_reload() -> void:
	var database := ReplacedFiles.new()
	database.broken = "items"
	_assert_true.call(not database.reload_all().is_empty() and database.rooms.is_empty() and database.town == null, "Bad initial data publishes no partial configuration")
	database.broken = ""
	_assert_true.call(database.reload_all().is_empty(), "Valid initial data")
	var rooms: Dictionary = database.rooms
	var items: Dictionary = database.items
	var steps: Dictionary = database.story_steps
	var town: TownSchedule = database.town
	for section: String in ["items", "skills", "town_life", "town_life/sky", "journey", "journey/board", "encounters", "rooms", "audio", "battle_rules"]:
		database.broken = section
		_assert_true.call(section.get_slice("/", 0) + ".json" in database.reload_all(), "Locate invalid " + section)
		_assert_true.call(is_same(database.rooms, rooms) and is_same(database.items, items), "Keep old records after bad " + section)
		_assert_true.call(is_same(database.story_steps, steps) and database.town == town, "Keep old indices after bad " + section)
	database.broken = "valid"
	_assert_true.call(database.reload_all().is_empty(), "Allow corrected files")
	_assert_true.call(database.rooms[GameConstants.TOWN_ROOM_ID].name == "新草稿" and not database.items.is_empty(), "Retry publishes all valid data")
	_assert_true.call(not is_same(database.story_steps, steps) and database.town != town, "New indices follow successful reload")
	database.free()
	_assert_true.call(DataManager.town.placement("missing").is_empty() and DataManager.town.periods("missing").is_empty(), "Unknown schedule queries are empty")


func _test_read_only_tables() -> void:
	var ordered: Array[String] = []
	for chapter: Dictionary in DataManager.journey.milestones.values():
		for step: Dictionary in chapter.steps:
			ordered.append(step.flag)
			_assert_true.call(DataManager.story_steps[step.flag].title == chapter.title, "Match each story title")
	_assert_true.call(ordered == DataManager.story_steps.keys(), "Steps in route order")
	_check_read_only(DataManager.story_steps, "story_steps", true)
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
	_assert_true.call(DataManager.town.wake_times.is_read_only(), "Sleep choices stay read-only")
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
	_assert_true.call(actions.size() == 22, "Expected 22 registered player actions")
	_assert_true.call(InputMap.action_get_events(GameConstants.ACTION_RETURN_TITLE).any(func(key: InputEvent) -> bool: return key is InputEventKey and key.physical_keycode == KEY_T), "Title shortcut matches the in-game menu")
	var has_key: Callable = func(action: String, code: Key) -> bool:
		return InputMap.action_get_events(action).any(func(key: InputEvent) -> bool: return key is InputEventKey and key.physical_keycode == code)
	var has_joy: Callable = func(action: String, button: JoyButton) -> bool:
		return InputMap.action_get_events(action).any(func(ev: InputEvent) -> bool: return ev is InputEventJoypadButton and ev.button_index == button)
	var has_axis: Callable = func(action: String, axis: JoyAxis, sign_val: float) -> bool:
		return InputMap.action_get_events(action).any(func(ev: InputEvent) -> bool: return ev is InputEventJoypadMotion and ev.axis == axis and is_equal_approx(ev.axis_value, sign_val))
	_assert_true.call(has_key.call(GameConstants.ACTION_INTERACT, KEY_Z) and not has_key.call(GameConstants.ACTION_INTERACT, KEY_E), "Z confirms and E is reserved for boost and filters")
	_assert_true.call(has_key.call(GameConstants.ACTION_CANCEL, KEY_X) and has_key.call(GameConstants.ACTION_CANCEL, KEY_ESCAPE), "X and Esc cancel")
	_assert_true.call(has_key.call(GameConstants.ACTION_OPEN_JOURNAL, KEY_C) and has_key.call(GameConstants.ACTION_OPEN_JOURNAL, KEY_B), "C and B toggle the journal")
	_assert_true.call(has_key.call(GameConstants.ACTION_PATH_ACTION, KEY_TAB) and has_key.call(GameConstants.ACTION_PATH_ACTION, KEY_V) and not has_key.call(GameConstants.ACTION_PATH_ACTION, KEY_C), "Tab and V open path actions while C belongs to the menu")
	_assert_true.call(has_key.call(GameConstants.ACTION_BOOST_DEC, KEY_Q) and has_key.call(GameConstants.ACTION_BOOST_INC, KEY_E), "Q and E control boost and filter tabs")
	_assert_true.call(has_key.call(GameConstants.ACTION_DIALOGUE_LOG, KEY_L) and has_key.call(GameConstants.ACTION_FULLSCREEN, KEY_F11), "L opens dialogue history and F11 toggles fullscreen")
	_assert_true.call(has_joy.call(GameConstants.ACTION_INTERACT, JOY_BUTTON_A) and has_joy.call(GameConstants.ACTION_CANCEL, JOY_BUTTON_B), "Gamepad A confirms and B cancels")
	_assert_true.call(has_joy.call(GameConstants.ACTION_PATH_ACTION, JOY_BUTTON_Y) and has_joy.call(GameConstants.ACTION_OPEN_JOURNAL, JOY_BUTTON_X), "Gamepad Y opens path actions and X toggles journal")
	_assert_true.call(has_joy.call(GameConstants.ACTION_BOOST_DEC, JOY_BUTTON_LEFT_SHOULDER) and has_joy.call(GameConstants.ACTION_BOOST_INC, JOY_BUTTON_RIGHT_SHOULDER), "Gamepad LB and RB control boost and filter tabs")
	_assert_true.call(has_joy.call(GameConstants.ACTION_TOWN_GUIDE, JOY_BUTTON_BACK) and has_joy.call(GameConstants.ACTION_AUDIO_MENU, JOY_BUTTON_START), "Gamepad Back opens map and Start opens settings")
	_assert_true.call(has_joy.call(GameConstants.ACTION_MOVE_UP, JOY_BUTTON_DPAD_UP) and has_axis.call(GameConstants.ACTION_MOVE_UP, JOY_AXIS_LEFT_Y, -1.0), "Gamepad D-pad and left stick drive movement")
	_assert_true.call(has_axis.call(GameConstants.ACTION_SPRINT, JOY_AXIS_TRIGGER_RIGHT, 1.0) and has_axis.call(GameConstants.ACTION_OPEN_SKIT, JOY_AXIS_TRIGGER_LEFT, 1.0), "Gamepad triggers map to sprint and skits")
	_assert_true.call(has_joy.call(GameConstants.ACTION_DIALOGUE_LOG, JOY_BUTTON_RIGHT_STICK), "Gamepad right stick opens dialogue log")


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


func _test_path_commit() -> void:
	GameState.reset_new_game()
	var target: String = "pickle_jar_01"
	var key: String = target + "::treat"
	var stock: int = GameState.get_item_count("roast_skewer")
	var observations: Array[Array] = []
	var repeats: Array[bool] = []
	var listener: Callable = func() -> void:
		observations.append([GameState.path_action_used.get(key, false), GameState.get_item_count("roast_skewer")])
		if observations.size() == 1:
			repeats.append(GameState.resolve_path_action(target, "treat").success)
	EventBus.state_changed.connect(listener)
	var paid: Dictionary = GameState.resolve_path_action(target, "treat")
	var survey: Dictionary = GameState.resolve_path_action(target, "inspect")
	var repeat: Dictionary = GameState.resolve_path_action(target, "inspect")
	EventBus.state_changed.disconnect(listener)
	_assert_true.call(paid.success and survey.success and not repeat.success and repeat.actions.is_empty(), "One successful response for each independent action")
	_assert_true.call(observations == [[true, stock - 1], [true, stock - 1]], "Each success publishes a complete path action once, including free inspections")
	_assert_true.call(repeats == [false] and GameState.get_item_count("roast_skewer") == stock - 1, "A state listener cannot double-charge a treat")
	_assert_true.call(GameState.get_item_count("wind_pickle") == 0, "Dialogue completes before the gift")
	GameState.apply_actions_batch(paid.actions)
	GameState.from_save_dict(GameState.to_save_dict())
	var replayed: Dictionary = GameState.resolve_path_action(target, "treat")
	_assert_true.call(not replayed.success and replayed.actions.is_empty() and GameState.get_item_count("wind_pickle") == 1, "Reload cannot repeat the exchange")
	GameState.reset_new_game()
	var alone: Dictionary = GameState.to_save_dict()
	alone.party_ids = ["raine"]
	GameState.from_save_dict(alone)
	_assert_true.call(not GameState.resolve_path_action(target, "treat").success and GameState.get_item_count("roast_skewer") == stock, "Missing party member cannot spend items")
	GameState.reset_new_game()
	GameState.consume_item("roast_skewer", stock)
	var empty: Dictionary = GameState.resolve_path_action(target, "treat")
	_assert_true.call(not empty.success and not empty.lines.is_empty() and not GameState.path_action_used.has(key), "No food leaves the chance open")
	GameState.reset_new_game()
	GameState.set_current_room("room_windbell_road")
	var battle: BattleEngine = GameState.begin_battle("windbell_slimes", 3)
	_assert_true.call(battle != null and not GameState.resolve_path_action(target, "treat").success and not GameState.path_action_used.has(key), "Battle snapshot excludes competing path actions")
	GameState.reset_new_game()


func _test_path_catalog() -> void:
	var paid: int = 0
	var free: int = 0
	for target: String in DataManager.interactables:
		var specs: Dictionary = DataManager.interactables[target].path_actions
		for id: String in specs:
			GameState.reset_new_game()
			var spec: Dictionary = specs[id]
			var actor: String = String(spec.get("actor", ""))
			if not actor.is_empty() and actor not in GameState.party_ids:
				_assert_true.call(not GameState.resolve_path_action(target, id).success, "Unrecruited actor blocked for " + target + " / " + id)
				GameState.join_party(actor)
				if actor not in GameState.party_ids:
					GameState.set_active_party(["raine", "hilda", actor])
			var cost: String = spec.get("cost_item", "")
			var stock: int = GameState.get_item_count(cost)
			if cost.is_empty():
				free += 1
			else:
				paid += 1
				if stock == 0:
					GameState.apply_actions_batch([{"type": GameConstants.EFFECT_ADD_ITEM, "id": cost}])
					stock = 1
			var result: Dictionary = GameState.resolve_path_action(target, id)
			var label: String = target + " / " + id
			_assert_true.call(result.success and not result.lines.is_empty() and result.actions == spec.get("actions", []), "Action response " + label)
			_assert_true.call(not GameState.resolve_path_action(target, id).success, "Action cannot repeat " + label)
			_assert_true.call(cost.is_empty() or GameState.get_item_count(cost) == stock - 1, "Pay once " + label)
			for action: Dictionary in GameState.get_party_path_actions(target):
				_assert_true.call(action.used == (action.id == id) and action.has_reaction == specs.has(action.id), "Live menu " + label)
	_assert_true.call(free > 0 and paid > 0, "Exercise paid and free paths")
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


func _test_invalid_interactions() -> void:
	GameState.reset_new_game()
	var target: String = "raine_desk"
	for condition: Dictionary in [{"flga": "flag_seen"}, {"equals": true}, {"inspect_count_eq": false}, {"inspect_count_gte": -2}, {"min_explored_objects": -1}, {"flag": " ", "equals": false}, {"inspect_count_eq": 0.5}]:
		_assert_true.call(not GameState.evaluate_condition(condition, target), "Do not show lines behind invalid conditions " + str(condition))
	_assert_true.call(GameState.evaluate_condition({"inspect_count_eq": 0, "has_item": "roast_skewer"}, target), "Combine valid conditions")
	_assert_true.call(not GameState.evaluate_condition({"flag": "flag_seen", "equals": []}, target) and not GameState.evaluate_condition({"time_of_day": []}, target), "Malformed condition values are never coerced")
	GameState.record_default_inspection("unknown")
	GameState.mark_skit_watched("skit_cat")
	GameState.mark_skit_watched("unknown")
	_assert_true.call(GameState.watched_skits.is_empty(), "Only available camp stories can be marked as seen")
	_assert_true.call(not GameState.has_explored("unknown") and GameState.get_interactable_summary("unknown").is_empty(), "Unknown targets never become visits")
	var old: Dictionary = GameState.to_save_dict()
	old.watched_skits = ["skit_lamp", "skit_cat", "skit_cat"]
	old.inspect_counts.cat_dough = 1
	GameState.from_save_dict(old)
	_assert_true.call(GameState.watched_skits == ["skit_cat"] and GameState.get_unwatched_skits().is_empty(), "Recover old unlocks before reconciling watched stories")
	GameState.reset_new_game()


func _check_effects(value: Variant, path: String) -> void:
	if value is Dictionary:
		for key: String in value:
			if key == "actions":
				_assert_true.call(GameState._valid_actions(value[key]), "Accept shipped actions " + path)
			else:
				_check_effects(value[key], path + "." + key)
	elif value is Array:
		for i: int in value.size():
			_check_effects(value[i], "%s[%d]" % [path, i])


func _test_invalid_effects() -> void:
	GameState.reset_new_game()
	var initial: Dictionary = GameState.to_save_dict()
	var received: Array[String] = []
	var listener: Callable = func(id: String, _qty: int) -> void:
		received.append(id)
		if received.size() == 1:
			GameState.apply_actions_batch([{"type": GameConstants.EFFECT_ADD_ITEM, "id": id}])
	EventBus.item_received.connect(listener)
	GameState.apply_actions_batch([{"type": GameConstants.EFFECT_ADD_ITEM, "id": "roland_kerchief"}])
	EventBus.item_received.disconnect(listener)
	_assert_true.call(received == ["roland_kerchief"] and GameState.get_item_count("roland_kerchief") == 1, "Reward listeners cannot grant a nested batch")
	initial.inventory.roland_kerchief = 1
	initial.flags.flag_prologue_seal_obtained = true
	for bad: Variant in [
		false, {"type": "add_item", "id": "missing"}, {"type": "add_item", "id": "linen", "qty": 1.5},
		{"type": "add_item", "id": "linen", "qyt": 2}, {"type": "add_gold", "amount": -4},
		{"type": "unlock_book", "id": "missing"}, {"type": "unlock_codex", "id": "missing"},
		{"type": "add_map_progress", "region": "missing", "amount": 50},
		{"type": "set_flag", "key": " ", "value": true}, {"type": "set_flag", "key": "flag_seen", "value": "false"}
	]:
		GameState.from_save_dict(initial)
		var before: Dictionary = GameState.to_save_dict()
		GameState.apply_actions_batch([{"type": GameConstants.EFFECT_ADD_GOLD, "amount": 3}, bad])
		_assert_true.call(before == GameState.to_save_dict(), "Reject an invalid batch before applying its first effect " + str(bad))
	for reward: Dictionary in [{"type": "add_item", "id": "missing"}, {"type": "add_gold", "amount": -7}, {"type": "set_flag", "key": "other"}]:
		GameState.from_save_dict(initial)
		var before: Dictionary = GameState.to_save_dict()
		var action: Dictionary = GameState.resolve_default_interaction("npc_roland").entry.choices[0].actions[0]
		action.rewards.append(reward)
		GameState.apply_actions_batch([action])
		_assert_true.call(before == GameState.to_save_dict(), "Reject all malformed rewards before taking the kerchief")
	GameState.set_current_room("room_windbell_road")
	var battle: BattleEngine = GameState.begin_battle("windbell_slimes", 9)
	var stock: int = GameState.get_item_count("roast_skewer")
	GameState.apply_actions_batch([{"type": GameConstants.EFFECT_ADD_ITEM, "id": "roast_skewer"}])
	_assert_true.call(battle != null and GameState.get_item_count("roast_skewer") == stock and not GameState.consume_item("roast_skewer"), "Story effects and consumption cannot change an active battle bag")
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
			_assert_true.call("探索度 +%d%%　合计 %d%%" % [current - before, current] in notices, "Actual progress gain for " + id)
	_assert_true.call(total >= 100, "Greenfield exploration can reach 100%")
	notices.clear()
	GameState.apply_actions_batch([{"type": GameConstants.EFFECT_ADD_MAP_PROGRESS, "amount": 1}])
	_assert_true.call(notices.is_empty(), "No phantom gain at cap")
	EventBus.toast_requested.disconnect(capture)
	GameState.reset_new_game()


func _test_sky() -> void:
	var schedule: TownSchedule = DataManager.town
	var expected: Dictionary = {0: "深夜", 240: "拂晓", 300: "黎明", 390: "清晨", 480: "早晨", 600: "上午", 720: "正午", 810: "午后", 930: "下午", 1020: "傍晚", 1080: "黄昏", 1140: "入夜", 1230: "夜晚", 1350: "夜深"}
	for minute: int in expected:
		var here: Dictionary = schedule.sky(minute)
		var before: Dictionary = schedule.sky(minute - 0.01)
		var after: Dictionary = schedule.sky(minute + 0.01)
		_assert_true.call(here.label == expected[minute] and here == schedule.sky(minute + 1440), "Sky phase repeats at %d" % minute)
		_assert_true.call(before.color.is_equal_approx(after.color) and before.sun.is_equal_approx(after.sun), "No jump at %d" % minute)
	var dawn: Dictionary = schedule.sky(420)
	var dusk: Dictionary = schedule.sky(1080)
	_assert_true.call(dawn.sun.y < 0.0 and dusk.sun.y > 0.0, "Light comes from opposite sides at dawn and dusk")
	_assert_true.call(schedule.sky(720).sun.x > dusk.sun.x and dusk.sun.x > schedule.sky(0).sun.x, "Noon is brighter than dusk and night")
	_assert_true.call(dawn.color != schedule.sky(420.25).color, "Sub-minute lighting")
