class_name PreferenceFile
extends RefCounted

const MAX_BYTES := 16384

var _path: String
var _section: String
var _pending: bool = false


func read(path: String, section: String) -> Dictionary:
	_path = path
	_section = section
	_pending = false
	var values: Dictionary = {}
	if path.is_empty() or not section.is_valid_identifier() or not FileAccess.file_exists(path):
		return values
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return values
	var active: bool = false
	for raw: String in file.get_buffer(file.get_length()).get_string_from_ascii().split("\n"):
		var line: String = raw.get_slice(";", 0).strip_edges()
		if line.begins_with("["):
			active = line == "[" + section + "]"
			continue
		if not active or line.count("=") != 1:
			continue
		var key: String = line.get_slice("=", 0).strip_edges()
		if not key.is_valid_identifier():
			continue
		var token: String = line.get_slice("=", 1).strip_edges()
		if token == "true" or token == "false":
			values[key] = token == "true"
		elif token.is_valid_int() and token.length() <= 18:
			values[key] = token.to_int()
		elif token.is_valid_float() and is_finite(token.to_float()):
			values[key] = token.to_float()
	return values


func write(values: Dictionary, changed: bool = true) -> Error:
	if not changed and not _pending:
		return OK
	if _path.is_empty() or not _section.is_valid_identifier():
		return ERR_UNCONFIGURED
	var config := ConfigFile.new()
	for key: Variant in values:
		if not key is String or not key.is_valid_identifier():
			return ERR_INVALID_DATA
		var value: Variant = values[key]
		if not (value is bool or value is int or (value is float and is_finite(value))):
			return ERR_INVALID_DATA
		config.set_value(_section, key, value)
	var expected: String = config.encode_to_text()
	if expected.to_utf8_buffer().size() > MAX_BYTES:
		return ERR_INVALID_DATA
	_pending = true
	var next: String = _path + ".tmp"
	if DirAccess.dir_exists_absolute(next) or DirAccess.dir_exists_absolute(_path):
		return ERR_FILE_CANT_WRITE
	var error: Error = config.save(next)
	if error == OK and FileAccess.get_file_as_string(next) != expected:
		error = ERR_FILE_CANT_WRITE
	if error == OK:
		error = DirAccess.rename_absolute(next, _path)
	if error != OK and FileAccess.file_exists(next):
		DirAccess.remove_absolute(next)
	_pending = error != OK
	return error
