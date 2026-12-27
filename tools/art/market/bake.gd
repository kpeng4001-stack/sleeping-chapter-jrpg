extends "../windbell/bake.gd"


func _init() -> void:
	root_dir = OS.get_cmdline_user_args()[0] + "/"
	raw_dir = _library().path_join("docs/market/source/")
	layout = JSON.parse_string(FileAccess.get_file_as_string(root_dir + "tools/art/market/layout.json"))
	DirAccess.make_dir_recursive_absolute(root_dir + OUT + "market")
	for key: String in layout.expressions:
		portraits(key, layout.expressions[key])
	for page: String in layout.villagers:
		for person: String in layout.villagers[page]:
			field_sheet(person, page)
	write("market/pickle_shed", cut(isolate("old_square", 2, 0), 240, 240, 2))
	var stalls: Array[String] = ["fruit_stall", "flower_stall", "grill_stall", "sea_stall"]
	for i: int in range(stalls.size()):
		write("market/" + stalls[i], stall(cut(isolate("workshops", i, 0), 142, 142, 1)))
	print("Market PNGs: ", written)
	quit()


func stall(im: Image) -> Image:
	var canvas: Image = blank(142, 142)
	var roof: Image = im.get_region(Rect2i(0, 0, 142, 56))
	var posts: Image = im.get_region(Rect2i(0, 56, 142, 19))
	var goods: Image = im.get_region(Rect2i(0, 75, 142, 67))
	roof.resize(142, 48, Image.INTERPOLATE_LANCZOS)
	posts.resize(142, 56, Image.INTERPOLATE_LANCZOS)
	goods.resize(142, 38, Image.INTERPOLATE_LANCZOS)
	paste(canvas, roof, 0, 0)
	paste(canvas, posts, 0, 48)
	paste(canvas, goods, 0, 104)
	return canvas
