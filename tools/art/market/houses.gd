extends "../windbell/bake.gd"


func _init() -> void:
	root_dir = OS.get_cmdline_user_args()[0] + "/"
	raw_dir = _library().path_join("docs/market/source/")
	DirAccess.make_dir_recursive_absolute(root_dir + OUT + "market/houses")
	for name: String in ["raine_home", "windbell_inn"]:
		write("market/houses/" + name, cut(read(raw_dir + name + ".png"), 240, 240, 2))
	layout = JSON.parse_string(FileAccess.get_file_as_string(root_dir + "tools/art/market/houses.json"))
	for page: String in layout:
		var frames: Array = layout[page].frames
		var index: int = 0
		for frame: Dictionary in frames:
			var part: Image = isolate(page, index % 3, index / 3)
			var size: Array = frame["size"]
			part.resize(int(size[0]), int(size[1]), Image.INTERPOLATE_LANCZOS)
			part.fix_alpha_edges()
			write("market/houses/" + String(frame.name), part)
			index += 1
	print("House PNGs: ", written)
	quit()
