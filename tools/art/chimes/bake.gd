extends "../windbell/bake.gd"

const PEOPLE: Array[String] = ["lina", "tov", "mira", "finn"]
const FOES: Array[String] = ["grumpy_scarecrow", "lost_ram", "dandelion_sprite", "honey_guard", "bell_magpie", "mail_mole"]
const DIR: String = "assets/sprites/chimes/"


func _init() -> void:
	root_dir = OS.get_cmdline_user_args()[0] + "/"
	DirAccess.make_dir_recursive_absolute(root_dir + DIR)
	var src: String = root_dir + "docs/chimes/source/"
	var faces: Image = read(src + "faces.png")
	var people: Image = read(src + "people.png")
	var enemies: Image = read(src + "monsters.png")
	var proof: Image = blank(960, 658)
	proof.fill(Color("191f30"))
	for i: int in range(4):
		var face: Image = faces.get_region(Rect2i(3 + (i % 2) * 627, 3 + (i >> 1) * 627, 621, 621))
		face.resize(360, 360, Image.INTERPOLATE_LANCZOS)
		for edge: int in range(3):
			var tone: Color = Color("d7bc76") if edge == 2 else Color("121520")
			for j: int in [edge, 359 - edge]:
				face.fill_rect(Rect2i(edge, j, 360 - edge * 2, 1), tone)
				face.fill_rect(Rect2i(j, edge, 1, 360 - edge * 2), tone)
		assert(face.save_png(root_dir + "assets/sprites/portraits/" + PEOPLE[i] + ".png") == OK)
		var x: int = i % 2 * 470 + 14
		var y: int = (i >> 1) * 222 + 12
		proof.fill_rect(Rect2i(x, y, 462, 214), Color("283e4c"))
		face.resize(198, 198, Image.INTERPOLATE_LANCZOS)
		paste(proof, face, x + 8, y + 8)
		var atlas: Image = blank(64, 256)
		var cuts: Array[int] = [0, 368, 721, 1083, 1448]
		for d: int in range(4):
			var col: int = [0, 1, 2, 1][d]
			var rect: Rect2i = Rect2i(col * 362, cuts[i], 362, cuts[i + 1] - cuts[i])
			var shape: Image = cut(people.get_region(rect), 36, [49, 48, 47, 50][i], 1)
			shape.adjust_bcs(1.07, 1.12, 1.04)
			if d == 3:
				shape.flip_x()
			var cell: Image = blank(64, 64)
			oval(cell, 32, 57, 13, 4, "22192360")
			paste(cell, shape, 14, 60 - shape.get_height())
			paste(atlas, cell, 0, d * 64)
			if d < 3:
				cell.resize(128, 128, Image.INTERPOLATE_NEAREST)
				paste(proof, cell, x + 195 + 78 * d, y + 38)
		assert(atlas.save_png(root_dir + DIR + PEOPLE[i] + ".png") == OK)
	proof.fill_rect(Rect2i(14, 456, 932, 190), Color("373549"))
	for i: int in range(6):
		var tile: Image = enemies.get_region(Rect2i(512 * (i % 3), 512 * (i / 3), 512, 512))
		var foe: Image = cut(tile, 240, 240, 8)
		assert(foe.save_png(root_dir + DIR + FOES[i] + ".png") == OK)
		foe.resize(150, 150, Image.INTERPOLATE_LANCZOS)
		paste(proof, foe, 18 + 155 * i, 465)
	assert(proof.save_png(root_dir + "docs/chimes/cast.png") == OK)
	quit()
