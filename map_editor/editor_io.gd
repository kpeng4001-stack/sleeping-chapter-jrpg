extends RefCounted

const FILE_TOOL := "res://tools/map_file.py"

var revision: String
var source: String


func open_region(region: String) -> void:
	if not DataManager.REGION_DIRS.has(region):
		source = ""
		revision = ""
		return
	source = DataManager.REGION_DIRS[region].path_join("rooms.json")
	revision = FileAccess.get_sha256(source)


func process(room: Dictionary, mode: String, destination: String = "") -> Dictionary:
	if mode not in ["check", "export", "save"] or (mode == "export" and destination.is_empty()):
		return {"ok": false, "message": "请指定检查、保存或导出路径"}
	if revision.is_empty() or source.is_empty() or source.get_base_dir().get_file() != room.get("region"):
		return {"ok": false, "message": "请先打开草稿对应的地域文件"}
	var draft: String = "user://map_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var stream: FileAccess = FileAccess.open(draft, FileAccess.WRITE)
	if stream == null:
		return {"ok": false, "message": "无法创建临时草稿"}
	var text: String = JSON.stringify(room, "", false, true)
	var written: bool = stream.store_string(text)
	stream.flush()
	var issue: Error = stream.get_error()
	stream.close()
	if not written or issue != OK or FileAccess.get_file_as_string(draft) != text:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(draft))
		return {"ok": false, "message": "无法完整写入临时草稿"}
	var args: PackedStringArray = ["-B", ProjectSettings.globalize_path(FILE_TOOL), ProjectSettings.globalize_path(draft), revision]
	if mode == "export":
		args.append_array(["--export", ProjectSettings.globalize_path(destination)])
	elif mode == "save":
		args.append("--save")
	var output: Array = []
	var result: int = OS.execute("python3", args, output, true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(draft))
	if result == 0 and mode == "save":
		var problem: String = DataManager.reload_all()
		if not problem.is_empty():
			return {"ok": false, "written": true, "message": "文件已写入。请修正数据后重开编辑器。\n" + problem}
		revision = FileAccess.get_sha256(source)
	var message: String = "".join(output).strip_edges()
	return {"ok": result == 0, "message": message if message != "" else "无法启动 python3"}
