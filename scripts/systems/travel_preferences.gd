class_name TravelPreferences
extends RefCounted

var text_speed: int = GameConstants.NORMAL_TEXT_SPEED
var running: bool = false
var _file := PreferenceFile.new()


func read(path: String) -> void:
	var values: Dictionary = _file.read(path, "travel")
	var speed: Variant = values.get("text_speed")
	var run_mode: Variant = values.get("running")
	text_speed = speed if speed is int and _valid_speed(speed) else GameConstants.NORMAL_TEXT_SPEED
	running = run_mode if run_mode is bool else false


func _valid_speed(speed: int) -> bool:
	return speed >= 0 and speed < GameConstants.TEXT_SPEED_FACTORS.size()


func update(speed: int, run_mode: bool) -> Error:
	if not _valid_speed(speed):
		return ERR_INVALID_PARAMETER
	var changed: bool = text_speed != speed or running != run_mode
	text_speed = speed
	running = run_mode
	return _file.write({"text_speed": speed, "running": run_mode}, changed)
