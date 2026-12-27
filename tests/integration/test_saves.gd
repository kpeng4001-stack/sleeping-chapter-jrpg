extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _menu: SaveMenu
var _tree: SceneTree
var _store: SaveSystem
var _directory: String


func run(parent: Node, check: Callable, directory: String) -> void:
	_check = check
	_tree = parent.get_tree()
	_directory = directory
	_store = SaveSystem.new(directory)
	_test_files()
	_test_previous_directory()
	_store = SaveSystem.new(directory.path_join("session"))
	_prepare_state()
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = _store
	parent.add_child(_main)
	_menu = _main.save_menu
	await _frames()
	_test_save_ui()
	_test_new_process()
	await _test_load_ui()
	await _test_collisions()
	_test_changed_slot()
	await _test_legacy_handoff()
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()
	print("Save slots, atomic writes, backup recovery and cross-process load passed")


func _frames() -> void:
	for i: int in range(7):
		await _tree.physics_frame


func _file(name: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(_directory.path_join(name), FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _test_files() -> void:
	GameState.reset_new_game()
	var snapshot: Dictionary = GameState.capture_save(Vector2(192, 192), GameConstants.DIRECTION_DOWN)
	_check.call(_store.slots().size() == 4 and _store.read_slot(0).status == GameConstants.SlotStatus.EMPTY, "Four empty slots")
	_check.call(_store.write_slot(-1, snapshot) != OK and _store.write_slot(4, snapshot) != OK, "Reject invalid slots")
	for i: int in range(4):
		snapshot.gold = 20 + i
		_check.call(_store.write_slot(i, snapshot) == OK, "Write slot %d" % i)
		_check.call(_store.read_slot(i).data.gold == 20 + i, "Independent slot %d" % i)
	snapshot.gold = 81
	_check.call(_store.write_slot(1, snapshot) == OK, "Replace existing slot")
	_file("slot_1.json", "{truncated")
	var recovered: Dictionary = _store.read_slot(1)
	_check.call(recovered.get("recovered", false) and recovered.data.gold == 21, "Restore last verified backup")
	_check.call(_store.write_slot(1, snapshot) == OK and _store.read_slot(1).data.gold == 81, "Repair slot")
	_file("slot_2.json", JSON.stringify({"schema_version": GameConstants.SAVE_SCHEMA_VERSION + 1}))
	_check.call(_store.read_slot(2).status == GameConstants.SlotStatus.FUTURE and _store.write_slot(2, snapshot) != OK, "Never overwrite newer format")
	_file("slot_3.json", "[]")
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject JSON arrays")
	_file("slot_3.json", '{"schema_version":4,"gold":42}')
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject incomplete saves")
	_file("slot_3.json.tmp", "interrupted")
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Ignore stray temporary files")
	var damaged: Dictionary = _store.read_slot(1).data
	damaged.grades = {"thorn_bow": 1.5}
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject fractional equipment quality")
	damaged.erase("grades")
	damaged.respawn_at = {"road_grass": -1}
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject invalid patrol timestamp")
	damaged.erase("respawn_at")
	for bad: Variant in [[], {"geode": -1}, {"geode": 1.5}, {"geode": "2"}, {"geode": 2147483648}]:
		damaged.bestiary = bad
		_file("slot_3.json", JSON.stringify(damaged))
		_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject invalid monster records")
	damaged.erase("bestiary")
	damaged.lure_counts = {"cellar_star": -1}
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject invalid rare encounter progress")
	damaged.erase("lure_counts")
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.READY, "Accept v6 before patrols")
	damaged.vitals = {"raine": {"hp": "unknown", "sp": 1}}
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject malformed battle data")
	damaged = _store.read_slot(1).data
	damaged.equipped = {"green_wind_seal": 1}
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject malformed gear ownership")
	damaged = _store.read_slot(1).data
	damaged.training = {"raine": {"ranks": {"ink": 1.5}, "worn": ["ink"]}}
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "No fractional ranks on disk")
	damaged.training = {"raine": {"ranks": {}, "worn": [], "alternate": [false]}}
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject malformed mastery")
	damaged.training = {"raine": {"ranks": {}, "worn": []}}
	damaged.erase("tempered")
	damaged.erase("crafts")
	damaged.erase("reforged")
	damaged.erase("weapon_trials")
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.READY, "Accept pre-EX v6 builds")
	for invalid: Variant in [[], {"honey_shield": 3}, {"reed_bow": 1.5}]:
		damaged.weapon_trials = invalid
		_file("slot_3.json", JSON.stringify(damaged))
		_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject invalid weapon trial progress")
	damaged.erase("weapon_trials")
	for changes: Dictionary in [{"crafts": [3]}, {"reforged": []}, {"reforged": {"reed_bow": 1}}]:
		_file("slot_3.json", JSON.stringify(damaged.merged(changes)))
		_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject malformed craft fields")
	damaged.tempered = [3]
	_file("slot_3.json", JSON.stringify(damaged))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject damaged forge choices")
	var legacy: Dictionary = _store.read_slot(1).data
	legacy.erase("training")
	legacy.erase("secondary")
	_file("slot_3.json", JSON.stringify(legacy))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Require v6 build fields")
	legacy.schema_version = 5
	_file("slot_3.json", JSON.stringify(legacy))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.READY, "v5 needs no build fields")
	legacy.erase("equipped")
	_file("slot_3.json", JSON.stringify(legacy))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Require equipment map in v5")
	for key: String in ["player_position", "player_facing", "played_seconds"]:
		legacy.erase(key)
	legacy.schema_version = 3
	_file("slot_3.json", JSON.stringify(legacy))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.READY, "Accept v3 saves")
	legacy.schema_version = 2
	for key: String in ["party_exp", "vitals", "known_weaknesses"]:
		legacy.erase(key)
	_file("slot_3.json", JSON.stringify(legacy))
	_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.READY, "Accept v2 saves")
	var blocked: SaveSystem = SaveSystem.new(_directory.path_join("slot_2.json"))
	_check.call(blocked.write_slot(1, snapshot) != OK, "Surface filesystem write errors")
	_check.call(_store.read_slot(0).data.gold == 20, "Manual slot operations cannot touch auto")
	snapshot.flags = {"x".repeat(GameConstants.MAX_SAVE_BYTES): true}
	_check.call(_store.write_slot(1, snapshot) != OK and _store.read_slot(1).data.gold == 81, "Oversized saves cannot replace a valid slot")


func _test_previous_directory() -> void:
	var folder: String = _directory.path_join("renamed")
	var renamed: SaveSystem = SaveSystem.new(folder, _directory)
	var old: Dictionary = renamed.read_slot(1)
	_check.call(old.get("legacy_directory", false) and old.data.gold == 81, "Find previous slot after project rename")
	_check.call(not DirAccess.dir_exists_absolute(folder), "Read legacy slots without creating a directory")
	var snapshot: Dictionary = GameState.capture_save(Vector2(192, 192), GameConstants.DIRECTION_DOWN)
	snapshot.gold = 93
	_check.call(renamed.write_slot(2, snapshot) != OK and renamed.read_slot(2).status == GameConstants.SlotStatus.FUTURE, "Protect future saves in previous directory")
	_check.call(renamed.write_slot(1, snapshot) == OK and renamed.read_slot(1).data.gold == 93, "New saves take precedence over legacy slots")
	_check.call(_store.read_slot(1).data.gold == 81 and not renamed.read_slot(1).has("legacy_directory"), "Never overwrite original save")
	_file("renamed/slot_1.json", "{truncated")
	var backup: Dictionary = renamed.read_slot(1)
	_check.call(backup.get("recovered", false) and backup.data.gold == 81 and not backup.has("legacy_directory"), "Preserve previous slot as the first backup")
	_file("renamed/auto.json", "{truncated")
	_check.call(renamed.read_slot(0).status == GameConstants.SlotStatus.DAMAGED, "Never hide a damaged new slot")
	_check.call(SaveSystem.new(folder).read_slot(3).status == GameConstants.SlotStatus.EMPTY, "Custom roots remain isolated")


func _prepare_state() -> void:
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.flags = {"flag_prologue_wakeup_done": true, "flag_wheat_town_intro_done": true, "flag_road_slimes_defeated": true}
	snapshot.current_room_id = "room_windbell_road"
	snapshot.inspect_counts = {"pickle_jar_01": 2, "road_stone_pillar": 1}
	snapshot.path_action_used = {"pickle_jar_01::inspect": true}
	snapshot.vitals = {"raine": {"hp": 107, "sp": 33}}
	snapshot.known_weaknesses = {"wheat_slime": ["wind"]}
	snapshot.inventory = {"roast_skewer": 2}
	snapshot.party_exp = 28
	snapshot.gold = 123
	snapshot.region_progress = {"greenfield": 39}
	snapshot.played_seconds = 3750
	snapshot.unlocked_books.append("book_greenfield_guide")
	GameState.from_save_dict(snapshot)


func _test_save_ui() -> void:
	_check.call(not _menu.visible and _store.read_slot(0).status == GameConstants.SlotStatus.EMPTY, "Boot never writes autosave")
	_main.world_map.player.reset_trail(Vector2(345.25, 301.5))
	_main.world_map.player.restore_facing(GameConstants.DIRECTION_LEFT)
	_press(GameConstants.ACTION_SAVE_MENU)
	_check.call(_menu.visible and not _menu.loading and _menu.selected == 1 and not GameState.can_player_move(), "Manual menu defaults to first empty slot")
	_press(GameConstants.ACTION_MOVE_UP)
	_check.call(_menu.selected == 3, "Manual selection skips auto")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(not _menu.visible and _store.read_slot(1).data.gold == 123, "Write first manual slot")
	GameState.apply_actions_batch([{"type": GameConstants.EFFECT_ADD_GOLD, "amount": 7}])
	_press(GameConstants.ACTION_SAVE_MENU)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_menu.get_node("Confirm").visible, "Prompt before overwrite")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_menu.visible and not _menu.get_node("Confirm").visible and _store.read_slot(1).data.gold == 123, "Default confirmation cancels")
	_press(GameConstants.ACTION_CANCEL)


func _test_new_process() -> void:
	var lines: Array = []
	var args: PackedStringArray = [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"res://tests/integration/save_probe.tscn", "--", _directory.path_join("session"),
	]
	var code: int = OS.execute(OS.get_executable_path(), args, lines, true)
	var output: String = str(lines)
	_check.call(code == 0 and "CROSS-PROCESS LOAD PASSED" in output and "ERROR:" not in output and "WARNING:" not in output, "Cross-process load: " + output)
	_check.call(_store.read_slot(0).status == GameConstants.SlotStatus.EMPTY, "Continuing never overwrites auto")


func _test_load_ui() -> void:
	_main.world_map.load_room(GameConstants.TOWN_ROOM_ID, "from_road")
	await _frames()
	var auto: Dictionary = _store.read_slot(0).data
	_check.call(auto.current_room_id == GameConstants.TOWN_ROOM_ID and auto.player_position == [1250.0, 624.0], "Autosave captures destination spawn")
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_press(GameConstants.ACTION_LOAD_MENU)
	_check.call(_menu.visible and _menu.loading and not _main.book_reader_ui.is_journal_open(), "Journal to load menu")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_menu.visible and GameState.gold == 130, "Cancel load keeps progress")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	await _frames()
	_check.call(not _menu.visible and GameState.can_player_move() and GameState.gold == 123, "Confirmed load restores game")
	_check.call(_main.world_map.player.position == Vector2(345.25, 301.5), "Restore exact coordinates")
	_check.call(auto == _store.read_slot(0).data, "Manual load does not replace autosave")
	_press(GameConstants.ACTION_LOAD_MENU)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	await _frames()
	_check.call(GameState.current_room_id == GameConstants.TOWN_ROOM_ID and GameState.gold == 130, "Load autosave")
	_press(GameConstants.ACTION_SAVE_MENU)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_store.read_slot(1).data.gold == 130, "Confirm manual overwrite")


func _test_collisions() -> void:
	var snapshot: Dictionary = GameState.capture_save(Vector2(592, 544), GameConstants.DIRECTION_DOWN)
	_check.call(_store.write_slot(1, snapshot) == OK, "Write displaced save")
	_press(GameConstants.ACTION_LOAD_MENU)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	await _frames()
	_check.call(_main.world_map.player.position == Vector2(288, 286), "Blocked coordinates return to safe spawn")
	_check.call(not _main.world_map.restore_player([-200, 150], "bad"), "Reject invalid position")
	_check.call(_main.world_map.player.facing_dir == GameConstants.DIRECTION_DOWN, "Fallback facing")


func _test_changed_slot() -> void:
	var point: Vector2 = _main.world_map.player.position
	var before: Dictionary = GameState.capture_save(point, GameConstants.DIRECTION_DOWN)
	_press(GameConstants.ACTION_SAVE_MENU)
	_check.call(_menu.selected == 2 and _store.write_slot(2, before) == OK, "Another session fills the selected empty slot")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_menu.visible and not FileAccess.file_exists(_directory.path_join("session/slot_2.json.bak")), "Stale menu cannot overwrite a new file")
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_LOAD_MENU)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_menu.get_node("Confirm").visible, "Prompt for valid save before corruption")
	_file("session/slot_2.json", "{broken")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_menu.visible and not _menu.busy and GameState.to_save_dict() == before and _main.world_map.player.position == point, "Failed load keeps the current journey intact")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.can_player_move(), "Resume after failed load")


func _survey_click(point: Vector2) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.pressed = true
	_main.get_viewport().push_input(click, true)
	click.pressed = false
	_main.get_viewport().push_input(click, true)


func _test_legacy_handoff() -> void:
	var legacy: Dictionary = _store.read_slot(0).data
	legacy.schema_version = 4
	legacy.erase("equipped")
	legacy.current_room_id = "room_windbell_road"
	legacy.flags.flag_boss_windmill_defeated = true
	legacy.flags.flag_compass_inspected = true
	legacy.player_position = [132.0, 304.0]
	legacy.inventory.old_gear = 1
	_file("session/slot_3.json", JSON.stringify(legacy))
	_press(GameConstants.ACTION_LOAD_MENU)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	await _frames()
	_check.call(_main.dialogue_box.is_dialogue_active() and not _main.battle_ui.visible, "v4 victory save resumes handoff")
	_check.call("桥搬到了下游" in _main.dialogue_box.text_label.text, "Old save gets intro recap")
	var compass_line: bool = false
	var drew_bridge: bool = false
	for i: int in range(45):
		if not _main.dialogue_box.is_dialogue_active():
			break
		var survey: BridgeSurvey = _main.dialogue_box.survey
		if survey.selecting:
			_survey_click(Vector2(500, 800))
			_check.call(survey.selecting and survey.selected == 0, "Outside click cannot advance")
			var hover: InputEventMouseMotion = InputEventMouseMotion.new()
			hover.position = Vector2(824, 260)
			_main.get_viewport().push_input(hover, true)
			_check.call(survey.selecting and survey.selected == 2, "Hover previews without committing")
			_survey_click(Vector2(540, 514))
			_check.call(survey.selecting and survey.selected == 1, "Clicking the shoal label leaves the chart open")
			_survey_click(Vector2(824, 260))
			_check.call(survey.tracing == 1 and not survey.drawing, "Click locks the site before release")
			continue
		if survey.tracing == 2 and not survey.drawing and _main.dialogue_box.text_label.visible_characters < 0:
			_survey_click(Vector2(500, 800))
			drew_bridge = survey.drawing
			continue
		compass_line = compass_line or "星纹" in _main.dialogue_box.text_label.text
		_press(GameConstants.ACTION_INTERACT)
	_check.call(drew_bridge and compass_line and GameState.can_player_move(), "Click to redraw, optional compass line and restored control")
	_check.call(GameState.gold == legacy.gold and GameState.get_item_count("old_gear") == 1, "No battle loot on migration")
	var gear: Dictionary = {"cartographer_goggles": "raine", "green_wind_seal": "raine"}
	_check.call(GameState.equipped == gear and _store.read_slot(0).data.equipped == gear, "Default gear and automatic save")
	var saved_point: Array = _store.read_slot(0).data.player_position
	_check.call(_main.world_map.player.position == Vector2(132, 304), "Staging preserves distant player position")
	_check.call(Vector2(saved_point[0], saved_point[1]) == Vector2(132, 304), "Staging preserves distant save position")
	_check.call(_store.read_slot(3).data.schema_version == 4, "Manual v4 file unchanged")
	var journal: BookReaderUI = _main.book_reader_ui
	journal.open_journal(2)
	journal._show_item_detail("green_wind_seal")
	journal.action_btn.pressed.emit()
	_check.call(GameState.equipped.get("green_wind_seal") == "hilda", "Transfer resonance to Hilda")
	journal._show_item_detail("cartographer_goggles")
	journal.action_btn.pressed.emit()
	journal.action_btn.pressed.emit()
	_check.call(not GameState.equipped.has("cartographer_goggles"), "Unequip goggles")
	journal.close_journal()
	_check.call(not GameState.equip("old_gear", "raine") and not GameState.equip("green_wind_seal", "unknown"), "Reject bad loadout")
	_check.call(_store.write_slot(1, GameState.to_save_dict()) == OK, "Save equipment")
	GameState.from_save_dict(_store.read_slot(1).data)
	var setup: Dictionary = GameState.get_battle_setup("meadow_flock")
	_check.call(setup.heroes[0].passives.is_empty() and setup.heroes[1].passives.has(GameConstants.PASSIVE_BREAK_PRIORITY), "Equipped passives survive v6 load")
	_main.world_map.load_room("room_old_windmill_ruin")
	await _frames()
	_check.call(GameState.has_flag("flag_ruin_wind_puzzle_solved") and _main.world_map.wall_layer.get_cell_source_id(Vector2i(12, 10)) == -1, "Legacy victory opens the bridge")
	_check.call(not _main.world_map.entities_layer.has_node("Enemy_windmill_guardian") and not _main.dialogue_box.is_dialogue_active(), "Legacy handoff never repeats at ruin")
	print("Prologue: v4 handoff, dialogue branches, loadout and v6 recovery passed")
