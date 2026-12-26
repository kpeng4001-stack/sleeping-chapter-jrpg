extends SceneTree


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var root: String = dir + "/assets/sprites/"
	var board: Image = Image.create_empty(920, 558, false, Image.FORMAT_RGBA8)
	board.fill(Color("151a28"))
	var cast: Array[String] = ["raine", "lina", "hilda", "mira", "roland", "finn", "uncle_ba", "tov"]
	for i: int in range(cast.size()):
		var x: int = 10 + (i % 4) * 226
		var y: int = 10 + (i >> 2) * 178
		board.fill_rect(Rect2i(x, y, 220, 172), Color("273644"))
		var face: Image = Image.load_from_file(root + "portraits/" + cast[i] + ".png")
		face.convert(Image.FORMAT_RGBA8)
		face.resize(136, 136, Image.INTERPOLATE_LANCZOS)
		board.blend_rect(face, Rect2i(0, 0, 136, 136), Vector2i(x + 8, y + 18))
		var path: String = "windbell/field/" if i % 2 == 0 else "chimes/"
		var field: Image = Image.load_from_file(root + path + cast[i] + ".png").get_region(Rect2i(0, 0, 64, 64))
		field.resize(128, 128, Image.INTERPOLATE_NEAREST)
		board.blend_rect(field, Rect2i(0, 0, 128, 128), Vector2i(x + 118, y + 16))
	board.fill_rect(Rect2i(10, 366, 898, 180), Color("3b3445"))
	var foes: Array[String] = ["enemies/enemy_wheat_slime", "chimes/lost_ram", "chimes/honey_guard", "chimes/dandelion_sprite", "chimes/bell_magpie", "chimes/mail_mole", "chimes/grumpy_scarecrow"]
	for i: int in range(foes.size()):
		var foe: Image = Image.load_from_file(root + foes[i] + ".png")
		foe.convert(Image.FORMAT_RGBA8)
		foe.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		board.blend_rect(foe, Rect2i(0, 0, 128, 128), Vector2i(11 + 128 * i, 391))
	assert(board.save_png(dir + "/docs/chimes/style.png") == OK)
	quit()
