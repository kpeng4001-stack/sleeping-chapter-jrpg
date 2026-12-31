class_name SaveSystem
extends RefCounted

var _directory: String
var _legacy_directory: String


func _init(directory: String = GameConstants.SAVE_DIRECTORY, legacy_directory: String = "") -> void:
	_directory = directory
	_legacy_directory = legacy_directory
	if directory == GameConstants.SAVE_DIRECTORY and legacy_directory.is_empty():
		var root: String = OS.get_user_data_dir()
		if root.get_base_dir().get_file() == "app_userdata" and root.get_file() != GameConstants.LEGACY_PROJECT_NAME:
			_legacy_directory = root.get_base_dir().path_join(GameConstants.LEGACY_PROJECT_NAME).path_join(directory.get_file())


func _path(slot: int) -> String:
	if slot < GameConstants.AUTO_SLOT or slot > GameConstants.MANUAL_SLOTS:
		return ""
	var filename: String = "auto.json" if slot == GameConstants.AUTO_SLOT else "slot_%d.json" % slot
	return _directory.path_join(filename)


func slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot: int in range(GameConstants.MANUAL_SLOTS + 1):
		result.append(read_slot(slot))
	return result


func read_slot(slot: int) -> Dictionary:
	var path: String = _path(slot)
	if path.is_empty():
		return {"status": GameConstants.SlotStatus.UNREADABLE}
	var current: Dictionary = _read_pair(path)
	if current.status != GameConstants.SlotStatus.EMPTY or _legacy_directory.is_empty():
		return current
	var previous: Dictionary = _read_pair(_legacy_directory.path_join(path.get_file()))
	if previous.status == GameConstants.SlotStatus.READY:
		previous["legacy_directory"] = true
	return previous


func _read_pair(path: String) -> Dictionary:
	var primary: Dictionary = _read_file(path)
	if SaveRecord.write_protected(primary):
		return primary
	var backup: Dictionary = _read_file(path + ".bak")
	if primary.status == GameConstants.SlotStatus.READY:
		if SaveRecord.write_protected(backup):
			primary["protected_backup"] = true
		return primary
	if backup.status == GameConstants.SlotStatus.READY:
		backup["recovered"] = true
	return primary if backup.status == GameConstants.SlotStatus.EMPTY else backup


func _read_file(path: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(path):
		return {"status": GameConstants.SlotStatus.UNREADABLE}
	if not FileAccess.file_exists(path):
		return {"status": GameConstants.SlotStatus.EMPTY}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"status": GameConstants.SlotStatus.UNREADABLE}
	if file.get_length() > GameConstants.MAX_SAVE_BYTES:
		return {"status": GameConstants.SlotStatus.DAMAGED}
	var parsed: JSON = JSON.new()
	if parsed.parse(file.get_as_text()) != OK or not parsed.data is Dictionary:
		return {"status": GameConstants.SlotStatus.DAMAGED}
	var data: Dictionary = parsed.data
	var version: Variant = data.get("schema_version")
	if (version is int or version is float) and version > GameConstants.SAVE_SCHEMA_VERSION and version == floor(version):
		return {"status": GameConstants.SlotStatus.FUTURE}
	if not _whole(version) or version < 1 or not _valid_snapshot(data, true):
		return {"status": GameConstants.SlotStatus.DAMAGED}
	return {"status": GameConstants.SlotStatus.READY, "data": data}


func _whole(value: Variant) -> bool:
	return SaveRecord.integer(value, -1) >= 0


func _string_list(value: Variant) -> bool:
	if not value is Array:
		return false
	for entry: Variant in value:
		if not entry is String:
			return false
	return true


func _valid_snapshot(data: Dictionary, allow_legacy: bool = false) -> bool:
	if not data.get("current_room_id") is String or not _whole(data.get("gold")):
		return false
	for key: String in ["party_ids", "unlocked_books", "unlocked_codex", "unlocked_skits", "watched_skits"]:
		if not _string_list(data.get(key)):
			return false
	if data.has("morning"):
		var valid_stage: bool = data.morning is String and (data.morning in MorningRoute.STAGES or (allow_legacy and data.morning in MorningRoute.LEGACY_STAGES))
		if not valid_stage or data.party_ids != ["raine"]:
			return false
	if data.party_ids.is_empty():
		return false
	for key: String in ["inspect_counts", "inventory", "region_progress", "flags", "path_action_used"]:
		if not data.get(key) is Dictionary:
			return false
		for value: Variant in data[key].values():
			if key in ["flags", "path_action_used"]:
				if not value is bool:
					return false
			elif not _whole(value):
				return false
	for key: String in ["tempered", "crafts", "tertiary"]:
		if data.has(key) and not _string_list(data[key]):
			return false
	for key: String in ["reforged", "keepsakes"]:
		if data.has(key) and (not data[key] is Dictionary or not _string_list(data[key].values())):
			return false
	for key: String in ["grades", "enhancements", "weapon_trials", "bestiary", "lure_counts", "patrol_picks", "gear_misses"]:
		if data.has(key):
			if not data[key] is Dictionary:
				return false
			for level: Variant in data[key].values():
				if not _whole(level) or (key == "bestiary" and level > GameConstants.MAX_DEFEATED) or (key == "weapon_trials" and (level < 1 or level > 2)):
					return false
	if data.has("commissions") and not CommissionBoard.valid(data.commissions):
		return false
	if data.has("tracked_quest") and not data.tracked_quest is String:
		return false
	if data.has("respawn_at"):
		if not data.respawn_at is Dictionary:
			return false
		for deadline: Variant in data.respawn_at.values():
			if not (deadline is int or deadline is float) or not is_finite(deadline) or deadline < 0:
				return false
	if data.schema_version >= GameConstants.BATTLE_SAVE_VERSION:
		if not _whole(data.get("party_exp")) or not data.get("vitals") is Dictionary or not data.get("known_weaknesses") is Dictionary:
			return false
		for stats: Variant in data.vitals.values():
			if not stats is Dictionary or not _whole(stats.get("hp")) or not _whole(stats.get("sp")):
				return false
		for tags: Variant in data.known_weaknesses.values():
			if not _string_list(tags):
				return false
	if data.schema_version >= GameConstants.SAVE_SCHEMA_VERSION:
		if not _string_list(data.get("secondary")) or not data.get("training") is Dictionary:
			return false
		for build: Variant in data.training.values():
			if not build is Dictionary or not build.get("ranks") is Dictionary or not _string_list(build.get("worn")):
				return false
			for rank: Variant in build.ranks.values():
				if not _whole(rank):
					return false
			if not build.get("ex", "") is String:
				return false
			for key: String in ["active", "alternate"]:
				if not _string_list(build.get(key, [])):
					return false
	if data.schema_version >= GameConstants.EQUIPMENT_SAVE_VERSION:
		if not data.get("equipped") is Dictionary:
			return false
		for owner: Variant in data.equipped.values():
			if not owner is String:
				return false
	if data.schema_version >= GameConstants.POSITION_SAVE_VERSION:
		if not data.get("player_position") is Array or not _whole(data.get("played_seconds")):
			return false
		if not data.get("saved_at") is String or not data.get("player_facing") is String:
			return false
	return true


func write_slot(slot: int, snapshot: Dictionary) -> Error:
	var path: String = _path(slot)
	if path.is_empty():
		return ERR_INVALID_PARAMETER
	var data: Dictionary = snapshot.duplicate(true)
	data["saved_at"] = Time.get_datetime_string_from_system(false, true)
	if data.get("schema_version") != GameConstants.SAVE_SCHEMA_VERSION or not _valid_snapshot(data):
		return ERR_INVALID_DATA
	var err: Error = DirAccess.make_dir_recursive_absolute(_directory)
	if err != OK:
		return err
	var existing: Dictionary = read_slot(slot)
	if SaveRecord.write_protected(existing):
		return ERR_UNAVAILABLE
	var pending: String = path + ".tmp"
	var json: String = JSON.stringify(data, "\t", true, true)
	if json.to_utf8_buffer().size() > GameConstants.MAX_SAVE_BYTES:
		return ERR_INVALID_DATA
	err = _stage(pending, json)
	if err == OK and existing.status == GameConstants.SlotStatus.READY and not existing.get("recovered", false):
		var source: String = _legacy_directory.path_join(path.get_file()) if existing.get("legacy_directory", false) else path
		err = _backup(source, path + ".bak")
	if err == OK:
		err = DirAccess.rename_absolute(pending, path)
	if err != OK and FileAccess.file_exists(pending):
		DirAccess.remove_absolute(pending)
	return err


func _stage(pending: String, json: String) -> Error:
	var file: FileAccess = FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var written: bool = file.store_string(json)
	file.flush()
	var err: Error = file.get_error()
	file.close()
	if not written or err != OK or FileAccess.get_file_as_string(pending) != json:
		return ERR_FILE_CANT_WRITE
	return OK


func _backup(source: String, destination: String) -> Error:
	var pending: String = destination + ".tmp"
	if DirAccess.dir_exists_absolute(pending):
		return ERR_FILE_CANT_WRITE
	var err: Error = DirAccess.copy_absolute(source, pending)
	if err == OK and _read_file(pending).status != GameConstants.SlotStatus.READY:
		err = ERR_FILE_CANT_WRITE
	if err == OK:
		err = DirAccess.rename_absolute(pending, destination)
	if err != OK and FileAccess.file_exists(pending):
		DirAccess.remove_absolute(pending)
	return err
