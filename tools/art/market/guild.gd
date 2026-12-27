extends "../windbell/bake.gd"


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	root_dir = args[0] + "/"
	var collection: String = args[1] if args.size() > 1 and args[1] in ["commons", "family", "ridge"] else "guild"
	raw_dir = _library().path_join("docs/market/source/")
	layout = JSON.parse_string(FileAccess.get_file_as_string(root_dir + "tools/art/market/" + collection + ".json"))
	DirAccess.make_dir_recursive_absolute(root_dir + OUT + "market/" + collection)
	for page: String in layout:
		var rows: Array = layout[page].frames
		for row: int in range(rows.size()):
			var cells: Array = rows[row]
			for col: int in range(cells.size()):
				var frame: Array = cells[col]
				var part: Image = isolate(page, col, row)
				if page == "guild_fronts":
					part = cut(part, 240, 240, 2)
				else:
					part.resize(int(frame[1]), int(frame[2]), Image.INTERPOLATE_LANCZOS)
					part.fix_alpha_edges()
				write("market/" + collection + "/" + String(frame[0]), part)
	print(collection, " PNGs: ", written)
	quit()
