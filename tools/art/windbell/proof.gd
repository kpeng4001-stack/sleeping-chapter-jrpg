extends SceneTree

var folder: String
var board: Image = Image.create_empty(960, 1700, false, Image.FORMAT_RGBA8)


func put(im: Image, center_x: int, center_y: int, size: int, pixel: bool = false) -> void:
	im.resize(size, size, Image.INTERPOLATE_NEAREST if pixel else Image.INTERPOLATE_LANCZOS)
	board.blend_rect(im, Rect2i(0, 0, size, size), Vector2i(center_x - size / 2, center_y - size / 2))


func sprite(path: String) -> Image:
	var im: Image = Image.load_from_file(folder + "/assets/sprites/" + path + ".png")
	im.convert(Image.FORMAT_RGBA8)
	return im


func _init() -> void:
	var output: String = OS.get_environment("ART_REVIEW_OUT")
	if not output.is_absolute_path() or DirAccess.make_dir_recursive_absolute(output) != OK:
		printerr("Set ART_REVIEW_OUT to an absolute output directory outside the checkout")
		quit(2)
		return
	folder = OS.get_cmdline_user_args()[0]
	board.fill(Color("151a28"))
	for i: int in range(6):
		var name: String = ["raine", "hilda", "noah", "fina", "amu", "kasim"][i]
		var y: int = 122 + 224 * i
		board.fill_rect(Rect2i(18, y - 108, 924, 216), Color("26394a") if i % 2 == 0 else Color("42303a"))
		board.fill_rect(Rect2i(18, y - 108, 4, 216), Color("76d6cd") if i % 2 == 0 else Color("edaa73"))
		put(sprite("portraits/" + name), 128, y, 196)
		var field: Image = sprite("windbell/field/" + name)
		for d: int in range(3):
			put(field.get_region(Rect2i(0, d * 80, 80, 80)), 302 + d * 121, y - 10, 160, true)
		var action: Image = sprite("windbell/battle/" + name)
		put(action.get_region(Rect2i(0, 0, 192, 192)), 678, y, 192, true)
		put(action.get_region(Rect2i(384, 0, 192, 192)), 836, y, 192, true)
	for i: int in range(8):
		var name: String = ["uncle_ba", "roland", "mayor_barton", "postman_joe", "lina", "tov", "mira", "finn"][i]
		var x: int = 18 + 233 * (i % 4)
		var y: int = 1360 + 170 * (i >> 2)
		board.fill_rect(Rect2i(x, y, 225, 162), Color("273143"))
		put(sprite("portraits/" + name), x + 74, y + 81, 128)
		var path: String = "windbell/field/" if i < 4 else "chimes/"
		put(sprite(path + name).get_region(Rect2i(0, 0, 80, 80)), x + 179, y + 74, 160, true)
	assert(board.save_png(output + "/windbell_cast.png") == OK)
	var enemies: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "/data/enemies.json")).enemies
	board = Image.create_empty(736, 145 * enemies.size() + 15, false, Image.FORMAT_RGBA8)
	board.fill(Color("151a28"))
	var index: int = 0
	for id: String in enemies:
		var idle: Image = sprite(String(enemies[id].sprite_path).trim_prefix("res://assets/sprites/").trim_suffix(".png"))
		var atlas: Image = sprite("windbell/battle/" + id)
		var size: int = atlas.get_height()
		var x: int = 10
		var y: int = 10 + 145 * index
		board.fill_rect(Rect2i(x, y, 716, 140), Color("26394a") if index % 2 == 0 else Color("42303a"))
		put(idle, x + 90, y + 70, 136)
		for pose: int in range(3):
			put(atlas.get_region(Rect2i(size * pose, 0, size, size)), x + 269 + 179 * pose, y + 70, 136)
		index += 1
	assert(board.save_png(output + "/windbell_foes.png") == OK)
	board = Image.create_empty(1140, 712, false, Image.FORMAT_RGBA8)
	board.fill(Color("151a28"))
	for i: int in range(3):
		var name: String = ["mia", "eve", "miye"][i]
		var pet: String = ["", "xuetuan", "xiaobai"][i]
		var y: int = 128 + i * 228
		board.fill_rect(Rect2i(16, y - 110, 1108, 220), Color(["443035", "25394a", "302a42"][i]))
		board.fill_rect(Rect2i(16, y - 110, 5, 220), Color(["f2a453", "8bd3d8", "bd9cdb"][i]))
		put(sprite("portraits/" + name), 134, y, 198)
		var field: Image = sprite("windbell/field/" + name)
		for d: int in range(3):
			put(field.get_region(Rect2i(0, d * 80, 80, 80)), 302 + d * 116, y - 10, 160, true)
		var battle: Image = sprite("windbell/battle/" + name)
		put(battle.get_region(Rect2i(0, 0, 192, 192)), 681, y, 192, true)
		put(battle.get_region(Rect2i(576 if i != 2 else 384, 0, 192, 192)), 1016, y, 192, true)
		if pet.is_empty():
			put(battle.get_region(Rect2i(384, 192, 192, 192)), 838, y, 192, true)
		else:
			var partner: Image = sprite("windbell/battle/" + pet)
			put(partner.get_region(Rect2i(0, 96, 96, 96)), 835, y + 12, 144, true)
	assert(board.save_png(output + "/windbell_recruits.png") == OK)
	quit()
