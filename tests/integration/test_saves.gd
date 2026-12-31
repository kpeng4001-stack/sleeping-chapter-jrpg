extends "res://tests/integration/main_scene_suite.gd"

const SessionFiles := preload("res://tests/integration/session_files.gd")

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
	_test_protected_files()
	_test_snapshot_limits()
	_store = SaveSystem.new(directory.path_join("session"))
	_prepare_state()
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = _store
	parent.add_child(_main)
	_menu = _main.save_menu
	await _frames()
	await _test_save_feedback()
	_test_legacy_summaries()
	_test_save_ui()
	_test_new_process()
	await _test_load_ui()
	await _test_collisions()
	_test_changed_slot()
	await _test_legacy_handoff()
	await _test_partial_chapter()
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
	for bad: Variant in [[], {"road_reeds": -1}, {"road_reeds": 0.5}, {"road_reeds": "1"}]:
		damaged.patrol_picks = bad
		_file("slot_3.json", JSON.stringify(damaged))
		_check.call(_store.read_slot(3).status == GameConstants.SlotStatus.DAMAGED, "Reject malformed patrol choices")
	damaged.erase("patrol_picks")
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


func _test_protected_files() -> void:
	var folder: String = _directory.path_join("protected")
	var store: SaveSystem = SaveSystem.new(folder)
	var snapshot: Dictionary = GameState.capture_save(Vector2(192, 192), GameConstants.DIRECTION_UP)
	var future: String = JSON.stringify({"schema_version": GameConstants.SAVE_SCHEMA_VERSION + 1, "keep": "future"})
	for slot: int in [GameConstants.AUTO_SLOT, 1]:
		var name: String = "auto.json" if slot == GameConstants.AUTO_SLOT else "slot_1.json"
		var path: String = folder.path_join(name)
		_check.call(store.write_slot(slot, snapshot) == OK, "Seed a readable primary")
		var primary: String = FileAccess.get_file_as_string(path)
		_file("protected/" + name + ".bak", future)
		var entry: Dictionary = store.read_slot(slot)
		_check.call(entry.status == GameConstants.SlotStatus.READY and entry.get("protected_backup", false), "Keep primary readable and report the protected backup")
		_check.call(store.write_slot(slot, snapshot.merged({"gold": 333}, true)) == ERR_UNAVAILABLE, "Protect a future backup under a valid primary")
		_check.call(FileAccess.get_file_as_string(path) == primary and FileAccess.get_file_as_string(path + ".bak") == future, "Neither primary nor backup changes on refusal")
	_check.call(DirAccess.make_dir_recursive_absolute(folder.path_join("slot_2.json")) == OK, "Obstruct slot with a directory")
	_check.call(store.read_slot(2).status == GameConstants.SlotStatus.UNREADABLE, "A directory in place of a slot is not an empty file")
	_check.call(store.write_slot(2, snapshot) != OK and not FileAccess.file_exists(folder.path_join("slot_2.json.tmp")), "An inaccessible slot cannot leave a pending write")
	_check.call(store.write_slot(3, snapshot) == OK, "A different slot remains usable")
	_check.call(DirAccess.make_dir_recursive_absolute(folder.path_join("slot_3.json.bak.tmp")) == OK, "Simulate backup I/O failure")
	_check.call(store.write_slot(3, snapshot.merged({"gold": 321}, true)) != OK and store.read_slot(3).data.gold == snapshot.gold, "Failed backup keeps the primary")
	_check.call(not FileAccess.file_exists(folder.path_join("slot_3.json.tmp")), "Remove the pending data when backup creation fails")


func _test_snapshot_limits() -> void:
	var store: SaveSystem = SaveSystem.new(_directory.path_join("numbers"))
	var snapshot: Dictionary = GameState.to_save_dict()
	_check.call(store.write_slot(1, snapshot) == OK, "Seed safe save before checking malformed updates")
	for bad: Dictionary in [{"gold": 1.0e80}, {"inventory": {"roast_skewer": 1.0e40}}, {"party_exp": 1.0e20}, {"played_seconds": 1.0e90}]:
		_check.call(store.write_slot(1, snapshot.merged(bad, true)) == ERR_INVALID_DATA, "Refuse lossy or overflowing integer " + str(bad.keys()[0]))
	for bad: Dictionary in [{"tertiary": [false]}, {"keepsakes": {"raine": 5}}, {"gear_misses": {"reed_bow": -1}}]:
		_check.call(store.write_slot(1, snapshot.merged(bad, true)) == ERR_INVALID_DATA, "Reject malformed gear fields " + str(bad.keys()[0]))
	_check.call(store.read_slot(1).data.gold == snapshot.gold and not FileAccess.file_exists(_directory.path_join("numbers/slot_1.json.bak")), "Invalid writes cannot displace a good slot")
	var broken: Dictionary = snapshot.duplicate(true)
	broken.saved_at = "2026-07-01 19:15:20"
	broken.gold = 1.0e80
	_file("numbers/slot_2.json", JSON.stringify(broken))
	_check.call(store.read_slot(2).status == GameConstants.SlotStatus.DAMAGED, "Reject out-of-range integers when reading disk")
	broken.inventory = {"roast_skewer": 3.75}
	broken.player_position = [INF, 50.0]
	GameState.from_save_dict(broken)
	_check.call(GameState.gold == GameConstants.DEFAULT_GOLD and GameState.get_item_count("roast_skewer") == 0, "Do not convert invalid numbers into currency or inventory")
	_check.call(GameState.player_position.is_empty(), "Discard non-finite positions before restoring the world")
	for attempt: int in 12:
		snapshot.gold = 400 + attempt
		_check.call(store.write_slot(3, snapshot) == OK and store.read_slot(3).data.gold == snapshot.gold, "Rotate the backup over repeated writes")
	_file("numbers/slot_3.json", "{broken")
	_check.call(store.read_slot(3).get("recovered", false) and store.read_slot(3).data.gold == 410, "Repeated saves retain the previous complete snapshot")
	GameState.from_save_dict(snapshot)


func _test_legacy_summaries() -> void:
	var original: Dictionary = GameState.to_save_dict()
	var store: SaveSystem = SaveSystem.new(_directory.path_join("protected"))
	_menu.open(store.slots(), false)
	_menu._select(1)
	_check.call(_menu._action.disabled and "备份" in _menu._hint.text, "Explain why a readable record cannot overwrite a protected backup")
	_menu._switch(true)
	_menu._select(1)
	_check.call(not _menu._action.disabled, "Continue from the good primary")
	_menu.close()
	_menu.open(store.slots(), true, true)
	_press(GameConstants.ACTION_NEW_GAME)
	_check.call("无法自动保存" in _menu.get_node("Confirm/Box/Note").text, "Starting a new game explains protected autosaves")
	_press(GameConstants.ACTION_CANCEL)
	_menu.close()
	for version: int in [1, 2, 3]:
		var data: Dictionary = original.duplicate(true)
		data.schema_version = version
		data.party_ids = ["removed", "raine", "raine", "hilda"]
		data.saved_at = "unexpected date"
		data.played_seconds = 129
		data.player_position = [330, 250]
		data.player_facing = "left"
		data.party_exp = 10000
		_file("protected/slot_3.json", JSON.stringify(data))
		var entry: Dictionary = store.read_slot(3)
		_check.call(entry.status == GameConstants.SlotStatus.READY, "Old schema with extra keys remains readable v%d" % version)
		GameState.from_save_dict(entry.data)
		_check.call(GameState.player_position.is_empty() and GameState.played_seconds == 0 and GameState.player_facing == GameConstants.DIRECTION_DOWN, "Position and clock start in v4")
		_check.call(GameState.party_exp == (10000 if version == 3 else 0) and GameState.party_ids == ["raine", "hilda"], "Versioned experience and unique valid team")
		_menu.open(store.slots(), true)
		var card: Button = _menu._cards[3]
		var faces: HBoxContainer = card.get_node("Faces")
		_check.call(faces.get_child_count() == 2 and faces.get_child(1).texture.resource_path == DataManager.characters.hilda.portrait, "Show the two distinct restored heroes")
		_check.call("旧版存档" in card.get_node("Summary/Date").text and "00:00:00" in card.get_node("Summary/Date").text, "Legacy summary ignores fields added by a later format")
		_check.call(("Lv.%d " % GameState.progression("raine").stats.level) in card.get_node("Summary/Stats").text, "Slot level matches restored party")
		_menu.close()
	GameState.from_save_dict(original)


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


func _test_save_feedback() -> void:
	var entries: Array[Dictionary] = _store.slots()
	var record: Dictionary = GameState.to_save_dict()
	record.saved_at = "2026-05-08 12:30:04"
	entries[0] = {"status": GameConstants.SlotStatus.READY, "data": record}
	entries[1] = {"status": GameConstants.SlotStatus.READY, "data": record, "recovered": true}
	entries[3] = {"status": GameConstants.SlotStatus.FUTURE}
	_menu.open(entries, true, true)
	_check.call(not _menu.has_node("Help") and not _menu.has_node("Confirm/Box/Help") and "↑↓" in _menu._hint.text and "Z" in _menu._hint.text, "Normal save selection displays concise key guidance in the hint slot")
	_check.call(_menu.get_node("Confirm/Box").theme_type_variation == &"ModalCard", "Save confirmation uses 9-slice modal card")
	_check.call(_menu._cards[0].theme_type_variation == &"SaveCardSelected" and _menu._cards[1].theme_type_variation == &"SaveCardNormal", "Save slots use dedicated card styles")
	var portrait: TextureRect = _menu._cards[1].get_node("Faces").get_child(0) as TextureRect
	_check.call(portrait.material == SaveMenu.LOCKET, "Save card portraits use circular locket frame")
	_check.call(_menu._action.text.contains("继续旅程"), "Startup action matches the keyboard command")
	await _frames()
	_click(_menu._cards[1].get_node("Faces").get_child(0).get_global_rect().get_center())
	_check.call(_menu.selected == 1 and not _menu.busy and "备份" in _menu._hint.text, "Clicking a portrait selects without loading")
	_click(_menu._cards[2].get_node("Summary/Room").get_global_rect().get_center())
	_check.call(_menu.selected == 2 and _menu._action.disabled and "记录旅程" not in _menu._cards[2].get_node("Summary/Stats").text, "Empty startup slots never offer to write")
	for slot: int in _menu._cards.size():
		_check.call(_menu._cards[slot].get_node("Stamp").visible == (slot == 2), "Pin follows selection even on empty slots")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_check.call(_menu._action.disabled and "版本" in _menu._hint.text, "Explain why a future save cannot load")
	_press(GameConstants.ACTION_NEW_GAME)
	_check.call("新" in _menu.get_node("Confirm/Box/Yes").text and not _menu._yes, "New game prompt names the action and defaults to cancel")
	_click(_menu._cards[0].get_global_rect().get_center())
	_click(_menu.get_node("Board/Settings").get_global_rect().get_center())
	_check.call(_menu._confirm.visible and _menu.selected == 3 and not _main.audio_menu.visible, "Modal blocks cards and settings")
	_click(_menu.get_node("Confirm/Box/No").get_global_rect().get_center())
	_check.call(not _menu._confirm.visible and _menu.selected == 3, "Cancel returns to the same slot")
	_menu.close()
	_menu.open(entries, false)
	_check.call(_menu.selected == 2 and not _menu._action.disabled, "Switching to write restores empty slots")
	_press(GameConstants.ACTION_MOVE_UP)
	_check.call("备份" in _menu._hint.text and "覆盖" in _menu._action.text, "Warn before replacing a recovered record")
	_click(_menu._action.get_global_rect().get_center())
	_check.call(_menu._confirm.visible and "备份" in _menu.get_node("Confirm/Box/Note").text and "覆盖" in _menu.get_node("Confirm/Box/Yes").text, "Overwrite identifies backup")
	_press(GameConstants.ACTION_CANCEL)
	_click(_menu.get_node("Board/Load").get_global_rect().get_center())
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_menu._confirm.visible and "自动" in _menu.get_node("Confirm/Box/Title").text and "读取" in _menu.get_node("Confirm/Box/Yes").text, "Load confirmation identifies auto slot")
	_press(GameConstants.ACTION_CANCEL)
	_menu.close()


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
	_check.call(code == 0 and "CROSS-PROCESS LOAD PASSED" in output and SessionFiles.log_issue(output).is_empty(), "Cross-process load: " + output)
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
	snapshot.world_minutes = 1320.0
	_check.call(_store.write_slot(1, snapshot) == OK, "Write displaced save")
	_press(GameConstants.ACTION_LOAD_MENU)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	await _frames()
	_check.call(_main.sound.music.current_id == "lamplight" and _main.sound.ambience.current_id == "crickets", "Loading a night save replaces daytime sound before the next clock tick")
	_check.call(_main.world_map.player.position == Vector2(288, 286), "Blocked coordinates return to safe spawn")
	_check.call(not _main.world_map.restore_player([-200, 150], "bad"), "Reject invalid position")
	_check.call(_main.world_map.player.facing_dir == GameConstants.DIRECTION_DOWN, "Fallback facing")
	var town: Dictionary = DataManager.get_room(GameConstants.TOWN_ROOM_ID)
	snapshot.player_position = town.portals[0].pos.duplicate()
	snapshot.player_facing = GameConstants.DIRECTION_UP
	_check.call(_store.write_slot(1, snapshot) == OK, "Save a position under a moved doorway")
	_press(GameConstants.ACTION_LOAD_MENU)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	await _frames()
	var player: Player = _main.world_map.player
	_check.call(GameState.current_room_id == town.id and player.position == MapGeometry.vector(town.player_spawn), "Invalid portal position falls back without changing rooms")
	_check.call(player.facing_dir == GameConstants.DIRECTION_UP and GameState.can_player_move(), "Keep saved facing and input after fallback")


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


func _click(point: Vector2) -> void:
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
			_click(Vector2(500, 800))
			_check.call(survey.selecting and survey.selected == 0, "Outside click cannot advance")
			var hover: InputEventMouseMotion = InputEventMouseMotion.new()
			hover.position = Vector2(824, 260)
			_main.get_viewport().push_input(hover, true)
			_check.call(survey.selected == 0, "Stationary pointer preserves keyboard site")
			hover.relative = Vector2.RIGHT
			_main.get_viewport().push_input(hover, true)
			_check.call(survey.selecting and survey.selected == 2, "Hover previews without committing")
			_click(Vector2(540, 514))
			_check.call(survey.selecting and survey.selected == 1, "Clicking the shoal label leaves the chart open")
			_click(Vector2(824, 260))
			_check.call(survey.tracing == 1 and not survey.drawing, "Click locks the site before release")
			continue
		if survey.tracing == 2 and not survey.drawing and _main.dialogue_box.text_label.visible_characters < 0:
			_click(Vector2(500, 800))
			drew_bridge = survey.drawing
			continue
		compass_line = compass_line or "星纹" in _main.dialogue_box.text_label.text
		_press(GameConstants.ACTION_INTERACT)
	_check.call(drew_bridge and compass_line and GameState.can_player_move() and GameState.has_flag("flag_bridge_redrawn"), "Click to redraw, optional compass line and restored control")
	_check.call(GameState.gold == legacy.gold and GameState.get_item_count("old_gear") == 1, "No battle loot on migration")
	var saved_point: Array = _store.read_slot(0).data.player_position
	_check.call(_main.world_map.player.position == Vector2(132, 304), "Staging preserves distant player position")
	_check.call(Vector2(saved_point[0], saved_point[1]) == Vector2(132, 304), "Staging preserves distant save position")
	_main.world_map.load_room(GameConstants.TOWN_ROOM_ID, "from_road")
	await _frames()
	_check.call(_main.dialogue_box.is_dialogue_active(), "Returning to Wheat Town triggers seal handoff on migrated v4 save")
	for i: int in range(45):
		if not _main.dialogue_box.is_dialogue_active():
			break
		_press(GameConstants.ACTION_INTERACT)
	var gear: Dictionary = {"cartographer_goggles": "raine", "green_wind_seal": "raine"}
	_check.call(GameState.equipped == gear and _store.read_slot(0).data.equipped == gear, "Default gear and automatic save")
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


func _test_partial_chapter() -> void:
	var legacy: Dictionary = GameState.to_save_dict()
	legacy.flags = {"flag_ch1_completed": true}
	legacy.current_room_id = "room_ember_hall"
	legacy.player_position = DataManager.get_room(legacy.current_room_id).player_spawn
	_check.call(_store.write_slot(1, legacy) == OK, "Write late save missing earlier story flags")
	_press(GameConstants.ACTION_LOAD_MENU)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	await _frames()
	var world: WorldMap = _main.world_map
	_check.call(GameState.current_room_id == legacy.current_room_id and GameState.can_player_move() and not world.entities_layer.has_node("Enemy_ember_colossus"), "Stay past the rescue without forcing another fight")
	_check.call(_main.sound.music._wanted == 1, "Region score follows the recovered loan")
	world.load_room("room_old_windmill_ruin", "from_cellar")
	await _frames()
	_check.call(world.wall_layer.get_cell_source_id(Vector2i(12, 10)) == -1 and not world.entities_layer.has_node("Enemy_windmill_guardian"), "Legacy cellar return cannot strand the party north of the bridge")
	_check.call(GameState.flags == legacy.flags and GameState.can_player_move(), "No raw flags written or handoff repeated")
