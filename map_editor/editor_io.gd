extends RefCounted

const FILE_TOOL := "res://tools/map_file.py"

var revision: String
var source: String


func open_region(region: String) -> void:
	source = DataManager.REGION_DIRS[region].path_join("rooms.json")
	revision = FileAccess.get_sha256(source)


func process(room: Dictionary, mode: String, destination: String = "") -> Dictionary:
	var draft: String = "user://map_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var stream: FileAccess = FileAccess.open(draft, FileAccess.WRITE)
	if stream == null:
		return {"ok": false, "message": "无法创建临时草稿"}
	stream.store_string(JSON.stringify(room, "", false))
	stream.close()
	var args: PackedStringArray = ["-B", ProjectSettings.globalize_path(FILE_TOOL), ProjectSettings.globalize_path(draft), revision]
	if mode == "export":
		args.append_array(["--export", ProjectSettings.globalize_path(destination)])
	elif mode == "save":
		args.append("--save")
	var output: Array = []
	var result: int = OS.execute("python3", args, output, true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(draft))
	if result == 0 and mode == "save":
		revision = FileAccess.get_sha256(source)
		DataManager.reload_all()
	var message: String = "".join(output).strip_edges()
	return {"ok": result == 0, "message": message if message != "" else "无法启动 python3"}
