extends SceneTree


func _init() -> void:
	var output: String = OS.get_environment("ART_REVIEW_OUT")
	if not output.is_absolute_path() or DirAccess.make_dir_recursive_absolute(output) != OK:
		printerr("Set ART_REVIEW_OUT to an absolute output directory outside the checkout")
		quit(2)
		return
	var dir: String = OS.get_cmdline_user_args()[0]
	var sprite_dir: String = dir + "/assets/sprites/"
	var board: Image = Image.create_empty(920, 558, false, Image.FORMAT_RGBA8)
	board.fill(Color("151a28"))
	var cast: Array[String] = ["raine", "lina", "hilda", "mira", "roland", "finn", "uncle_ba", "tov"]
	for i: int in range(cast.size()):
		var x: int = 10 + (i % 4) * 226
		var y: int = 10 + (i >> 2) * 178
		board.fill_rect(Rect2i(x, y, 220, 172), Color("273644"))
		var face: Image = Image.load_from_file(sprite_dir + "portraits/" + cast[i] + ".png")
		face.convert(Image.FORMAT_RGBA8)
		face.resize(136, 136, Image.INTERPOLATE_LANCZOS)
		board.blend_rect(face, Rect2i(0, 0, 136, 136), Vector2i(x + 8, y + 18))
		var path: String = "windbell/field/" if i % 2 == 0 else "chimes/"
		var field: Image = Image.load_from_file(sprite_dir + path + cast[i] + ".png").get_region(Rect2i(0, 0, 80, 80))
		field.resize(128, 128, Image.INTERPOLATE_NEAREST)
		board.blend_rect(field, Rect2i(0, 0, 128, 128), Vector2i(x + 118, y + 16))
	board.fill_rect(Rect2i(10, 366, 898, 180), Color("3b3445"))
	var foes: Array[String] = ["enemies/enemy_wheat_slime", "chimes/lost_ram", "chimes/honey_guard", "chimes/dandelion_sprite", "chimes/bell_magpie", "chimes/mail_mole", "chimes/grumpy_scarecrow"]
	for i: int in range(foes.size()):
		var foe: Image = Image.load_from_file(sprite_dir + foes[i] + ".png")
		foe.convert(Image.FORMAT_RGBA8)
		foe.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		board.blend_rect(foe, Rect2i(0, 0, 128, 128), Vector2i(11 + 128 * i, 391))
	assert(board.save_png(output + "/chimes_style.png") == OK)
	var meadow: Image = Image.create_empty(960, 658, false, Image.FORMAT_RGBA8)
	meadow.fill(Color("191f30"))
	for i: int in range(4):
		var actor: String = cast[2 * i + 1]
		var x: int = i % 2 * 470 + 14
		var y: int = (i >> 1) * 222 + 12
		meadow.fill_rect(Rect2i(x, y, 462, 214), Color("283e4c"))
		var portrait: Image = Image.load_from_file(sprite_dir + "portraits/" + actor + ".png")
		portrait.resize(198, 198, Image.INTERPOLATE_LANCZOS)
		meadow.blend_rect(portrait, Rect2i(0, 0, 198, 198), Vector2i(x + 8, y + 8))
		var atlas: Image = Image.load_from_file(sprite_dir + "chimes/" + actor + ".png")
		for d: int in range(3):
			var cell: Image = atlas.get_region(Rect2i(0, 80 * d, 80, 80))
			cell.resize(128, 128, Image.INTERPOLATE_NEAREST)
			meadow.blend_rect(cell, Rect2i(0, 0, 128, 128), Vector2i(x + 195 + 78 * d, y + 38))
	meadow.fill_rect(Rect2i(14, 456, 932, 190), Color("373549"))
	for i: int in range(6):
		var image: Image = Image.load_from_file(sprite_dir + foes[i + 1] + ".png")
		image.resize(150, 150, Image.INTERPOLATE_LANCZOS)
		meadow.blend_rect(image, Rect2i(0, 0, 150, 150), Vector2i(18 + 155 * i, 465))
	assert(meadow.save_png(output + "/chimes_cast.png") == OK)
	quit()
