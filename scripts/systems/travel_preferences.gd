class_name TravelPreferences
extends RefCounted

var text_speed: int = GameConstants.NORMAL_TEXT_SPEED
var running: bool = false
var fullscreen: bool = false
var screen_shake: bool = true
var _file := PreferenceFile.new()


func read(path: String) -> void:
	var values: Dictionary = _file.read(path, "travel")
	var speed: Variant = values.get("text_speed")
	var run_mode: Variant = values.get("running")
	var full_mode: Variant = values.get("fullscreen")
	var shake_mode: Variant = values.get("screen_shake")
	text_speed = speed if speed is int and _valid_speed(speed) else GameConstants.NORMAL_TEXT_SPEED
	running = run_mode if run_mode is bool else false
	fullscreen = full_mode if full_mode is bool else false
	screen_shake = shake_mode if shake_mode is bool else true


func _valid_speed(speed: int) -> bool:
	return speed >= 0 and speed < GameConstants.TEXT_SPEED_FACTORS.size()


func update(speed: int, run_mode: bool, full_mode: bool = false, shake_mode: bool = true) -> Error:
	if not _valid_speed(speed):
		return ERR_INVALID_PARAMETER
	var changed: bool = text_speed != speed or running != run_mode or fullscreen != full_mode or screen_shake != shake_mode
	text_speed = speed
	running = run_mode
	fullscreen = full_mode
	screen_shake = shake_mode
	return _write(changed)


func set_fullscreen(enabled: bool) -> Error:
	var changed: bool = fullscreen != enabled
	fullscreen = enabled
	return _write(changed)


func _write(changed: bool) -> Error:
	return _file.write({
		"text_speed": text_speed,
		"running": running,
		"fullscreen": fullscreen,
		"screen_shake": screen_shake,
	}, changed)
