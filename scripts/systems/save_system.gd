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
	if primary.status in [GameConstants.SlotStatus.EMPTY, GameConstants.SlotStatus.DAMAGED]:
		var backup: Dictionary = _read_file(path + ".bak")
		if backup.status == GameConstants.SlotStatus.READY:
			backup["recovered"] = true
			return backup
		if backup.status != GameConstants.SlotStatus.EMPTY:
			return backup
	return primary


func _read_file(path: String) -> Dictionary:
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
	if not _whole(version) or version < 1:
		return {"status": GameConstants.SlotStatus.DAMAGED}
	if version > GameConstants.SAVE_SCHEMA_VERSION:
		return {"status": GameConstants.SlotStatus.FUTURE}
	if not _valid_snapshot(data):
		return {"status": GameConstants.SlotStatus.DAMAGED}
	return {"status": GameConstants.SlotStatus.READY, "data": data}


func _whole(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0 and value == floor(value)


func _valid_snapshot(data: Dictionary) -> bool:
	if not data.get("current_room_id") is String or not _whole(data.get("gold")):
		return false
	for key: String in ["party_ids", "unlocked_books", "unlocked_codex", "unlocked_skits", "watched_skits"]:
		if not data.get(key) is Array:
			return false
		for id: Variant in data[key]:
			if not id is String:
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
	if data.has("crafts"):
		if not data.crafts is Array:
			return false
		for region: Variant in data.crafts:
			if not region is String:
				return false
	if data.has("reforged"):
		if not data.reforged is Dictionary:
			return false
		for region: Variant in data.reforged.values():
			if not region is String:
				return false
	if data.has("tempered"):
		if not data.tempered is Array:
			return false
		for item: Variant in data.tempered:
			if not item is String:
				return false
	for key: String in ["grades", "enhancements", "weapon_trials"]:
		if data.has(key):
			if not data[key] is Dictionary:
				return false
			for level: Variant in data[key].values():
				if not _whole(level) or (key == "weapon_trials" and (level < 1 or level > 2)):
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
			if not tags is Array:
				return false
			for tag: Variant in tags:
				if not tag is String:
					return false
	if data.schema_version >= GameConstants.SAVE_SCHEMA_VERSION:
		if not data.get("secondary") is Array or not data.get("training") is Dictionary:
			return false
		for item: Variant in data.secondary:
			if not item is String:
				return false
		for build: Variant in data.training.values():
			if not build is Dictionary or not build.get("ranks") is Dictionary or not build.get("worn") is Array:
				return false
			for rank: Variant in build.ranks.values():
				if not _whole(rank):
					return false
			if not build.get("ex", "") is String:
				return false
			for key: String in ["worn", "active", "alternate"]:
				if not build.get(key, []) is Array:
					return false
				for id: Variant in build.get(key, []):
					if not id is String:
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
	if existing.status in [GameConstants.SlotStatus.FUTURE, GameConstants.SlotStatus.UNREADABLE]:
		return ERR_UNAVAILABLE
	var pending: String = path + ".tmp"
	var json: String = JSON.stringify(data, "\t", true, true)
	if json.to_utf8_buffer().size() > GameConstants.MAX_SAVE_BYTES:
		return ERR_INVALID_DATA
	var file: FileAccess = FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var written: bool = file.store_string(json)
	file.flush()
	err = file.get_error()
	file.close()
	if not written or err != OK or FileAccess.get_file_as_string(pending) != json:
		return ERR_FILE_CANT_WRITE
	if existing.status == GameConstants.SlotStatus.READY and not existing.get("recovered", false):
		var source: String = _legacy_directory.path_join(path.get_file()) if existing.get("legacy_directory", false) else path
		err = DirAccess.copy_absolute(source, path + ".bak.tmp")
		if err != OK:
			return err
		err = DirAccess.rename_absolute(path + ".bak.tmp", path + ".bak")
		if err != OK:
			return err
	return DirAccess.rename_absolute(pending, path)
