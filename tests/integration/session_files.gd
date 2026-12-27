extends RefCounted

var _directory: String = "user://tests_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var root: String:
	get:
		return _directory


func _init() -> void:
	while DirAccess.dir_exists_absolute(_directory) or FileAccess.file_exists(_directory):
		_directory += "_new"


func clean() -> bool:
	if not DirAccess.dir_exists_absolute(root):
		return true
	return _remove_contents(root) and DirAccess.remove_absolute(root) == OK


func _remove_contents(path: String) -> bool:
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		return false
	for name: String in directory.get_directories():
		if directory.is_link(name) or not _remove_contents(path.path_join(name)) or directory.remove(name) != OK:
			return false
	for name: String in directory.get_files():
		if directory.remove(name) != OK:
			return false
	return true


static func log_issue(report: String) -> String:
	for line: String in report.split("\n", false):
		var message: String = line.to_lower()
		for marker: String in ["script error", "parse error", "unicode parsing error", "test fail", "error:", "warning:"]:
			if marker in message:
				return line
	return ""


static func check_replay(check: Callable, scene: String, flags: PackedStringArray, fps: int = 60) -> String:
	var before: PackedStringArray = DirAccess.get_directories_at("user://")
	var output: Array = []
	var args: PackedStringArray = [
		"--headless", "--fixed-fps", str(fps), "--path", ProjectSettings.globalize_path("res://"), scene, "--",
	]
	args.append_array(flags)
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var report: String = "".join(output)
	var issue: String = log_issue(report)
	check.call(code == 0 and issue.is_empty(), "Run " + scene + " cleanly: " + issue + "\n" + report.right(1200))
	check.call("Replay released" in report, "Release the room and players after " + scene)
	check.call(DirAccess.get_directories_at("user://") == before, "Remove temporary autosaves from " + scene)
	return report
