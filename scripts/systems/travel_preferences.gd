class_name TravelPreferences
extends RefCounted

var text_speed: int = GameConstants.NORMAL_TEXT_SPEED
var running: bool = false
var _path: String


func read(path: String) -> void:
	_path = path
	var file: ConfigFile = ConfigFile.new()
	if file.load(path) != OK:
		return
	var speed: Variant = file.get_value("travel", "text_speed", GameConstants.NORMAL_TEXT_SPEED)
	var run_mode: Variant = file.get_value("travel", "running", false)
	if speed is int and speed >= 0 and speed < GameConstants.TEXT_SPEED_FACTORS.size():
		text_speed = speed
	if run_mode is bool:
		running = run_mode


func update(speed: int, run_mode: bool) -> Error:
	if text_speed == speed and running == run_mode:
		return OK
	text_speed = speed
	running = run_mode
	var file: ConfigFile = ConfigFile.new()
	file.set_value("travel", "text_speed", text_speed)
	file.set_value("travel", "running", running)
	return file.save(_path)
