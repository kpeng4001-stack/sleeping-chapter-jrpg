extends SceneTree

const MOODS: Array[String] = ["neutral", "happy", "sweat", "surprise", "angry", "embarrassed", "sad", "serious"]
const HEROES: Array[String] = ["raine", "hilda"]
const MONSTERS: Array[String] = ["wheat_slime", "windmill_golem"]
const OUT: String = "assets/sprites/windbell/"
const RAW: String = "docs/windbell/source/"
var root_dir: String
var lpc: String
var layout: Dictionary
var cache: Dictionary = {}
var written: int = 0


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 2:
		printerr("Expected output project path and LPC Revised path")
		quit(2)
		return
	root_dir = args[0] + "/"
	lpc = args[1] + "/"
	layout = JSON.parse_string(FileAccess.get_file_as_string(root_dir + "tools/art/windbell/layout.json"))
	for folder: String in ["faces", "battle", "road", "field"]:
		DirAccess.make_dir_recursive_absolute(root_dir + OUT + folder)
	for hero: String in HEROES:
		portraits(hero)
		battle_sheet(hero)
		field_sheet(hero)
	for person: String in layout.people:
		field_sheet(person)
	monsters()
	landscape()
	print("Baked %d PNGs" % written)
	quit()


func read(path: String) -> Image:
	if not cache.has(path):
		var im: Image = Image.load_from_file(path)
		im.convert(Image.FORMAT_RGBA8)
		cache[path] = im
	return cache[path]


func write(path: String, im: Image) -> void:
	var error: Error = im.save_png(root_dir + OUT + path + ".png")
	assert(error == OK)
	written += 1


func blank(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


func paste(dest: Image, im: Image, x: int, y: int) -> void:
	dest.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y))


func portraits(hero: String) -> void:
	var sheet: Image = read(root_dir + RAW + hero + "_faces.png")
	for n: int in range(MOODS.size()):
		var center: Vector2i = Vector2i(roundi((n % 4 + 0.5) * sheet.get_width() / 4.0), roundi((floorf(n / 4.0) + 0.5) * sheet.get_height() / 2.0))
		var face: Image = sheet.get_region(Rect2i(center - Vector2i(217, 217), Vector2i(434, 434)))
		face.resize(360, 360, Image.INTERPOLATE_LANCZOS)
		for i: int in range(3):
			var ink: Color = Color("121520") if i < 2 else Color("d7bc76")
			face.fill_rect(Rect2i(i, i, 360 - 2 * i, 1), ink)
			face.fill_rect(Rect2i(i, 359 - i, 360 - 2 * i, 1), ink)
			face.fill_rect(Rect2i(i, i, 1, 360 - 2 * i), ink)
			face.fill_rect(Rect2i(359 - i, i, 1, 360 - 2 * i), ink)
		write("faces/" + hero + "_" + MOODS[n], face)


func cut(im: Image, w: int, h: int, margin: int) -> Image:
	for y: int in range(im.get_height()):
		for x: int in range(im.get_width()):
			var c: Color = im.get_pixel(x, y)
			if c.a < 0.16:
				im.set_pixel(x, y, Color.TRANSPARENT)
	var part: Image = im.get_region(im.get_used_rect())
	var factor: float = minf(float(w - 2 * margin) / part.get_width(), float(h - 2 * margin) / part.get_height())
	part.fix_alpha_edges()
	part.resize(roundi(part.get_width() * factor), roundi(part.get_height() * factor), Image.INTERPOLATE_LANCZOS)
	var out: Image = blank(w, h)
	paste(out, part, (w - part.get_width()) >> 1, h - margin - part.get_height())
	out.fix_alpha_edges()
	return out


func monsters() -> void:
	var sheet: Image = read(root_dir + RAW + "enemies.png")
	for row: int in range(2):
		var size: int = 240 if row == 0 else 320
		var out: Image = blank(size * 3, size)
		for col: int in range(3):
			var cell: Image = sheet.get_region(Rect2i(col * 512, row * 512, 512, 512))
			paste(out, cut(cell, size, size, size >> 5), col * size, 0)
		write("battle/" + MONSTERS[row], out)


func oval(im: Image, cx: int, cy: int, rx: int, ry: int, color: String) -> void:
	for y: int in range(-ry, ry + 1):
		var span: int = roundi(rx * sqrt(maxf(0, 1.0 - float(y * y) / (ry * ry))))
		im.fill_rect(Rect2i(cx - span, cy + y, 2 * span + 1, 1), Color(color))


func landscape() -> void:
	var sheet: Image = read(root_dir + RAW + "road.png")
	var names: Array[String] = ["wind_bells", "arch", "cart", "sheaves"]
	var sizes: Array[Vector2i] = [Vector2i(96, 88), Vector2i(106, 108), Vector2i(82, 72), Vector2i(56, 52)]
	for i: int in range(4):
		var part: Image = sheet.get_region(Rect2i((i % 2) * 627, (i >> 1) * 627, 627, 627))
		write("road/" + names[i], cut(part, sizes[i].x, sizes[i].y, 1))
	var corn: Image = read(lpc + "Objects/Small Items/Food/Grains, Grasses.png")
	var flowers: Image = read(lpc + "Terrain/wildflowers_summer.png")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 332
	for n: int in range(3):
		var patch: Image = blank(96, 64)
		for row: int in range(2):
			for i: int in range(7):
				var pos: Vector2i = Vector2i(10 + 12 * i + rng.randi_range(-4, 4), 12 + 10 * row + rng.randi_range(-6, 6))
				var stem: Image = corn.get_region(Rect2i(160, 0, 32, 32))
				if rng.randf() < 0.5:
					stem.flip_x()
				stem.resize(22, 22, Image.INTERPOLATE_NEAREST)
				paste(patch, stem, pos.x - 10, pos.y)
		for i: int in range(3):
			patch.blend_rect(flowers, Rect2i(16 * rng.randi_range(0, 8), 16 * rng.randi_range(0, 3), 16, 16), Vector2i(rng.randi_range(0, 78), rng.randi_range(31, 47)))
		write("road/grain_%d" % n, patch)


func isolate(key: String, col: int, row: int) -> Image:
	var page: Image = read(root_dir + RAW + key + ".png")
	var xs: Array = layout[key].cols[row]
	var ys: Array = layout[key].rows
	var box: Rect2i = Rect2i(int(xs[col]), int(ys[row]), int(xs[col + 1] - xs[col]), int(ys[row + 1] - ys[row]))
	var img: Image = page.get_region(box)
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var color: Color = img.get_pixel(x, y)
			if color.a < 0.28:
				img.set_pixel(x, y, Color.TRANSPARENT)
			else:
				color.a = smoothstep(0.23, 0.90, color.a)
				img.set_pixel(x, y, color)
	var rect: Rect2i = img.get_used_rect()
	assert(rect.size.x > 80 and rect.size.y > 100, key + " empty or undersized frame")
	var result: Image = img.get_region(rect)
	result.fix_alpha_edges()
	return result


func battle_sheet(hero: String) -> void:
	var key: String = hero + "_action"
	var atlas: Image = blank(192 * 4, 192 * 2)
	for n: int in range(8):
		var cell: Image = blank(192, 192)
		var part: Image = isolate(key, n % 4, n >> 2)
		var height: int = layout[key].heights[n]
		var factor: float = minf(186.0 / part.get_width(), float(height) / part.get_height())
		part.resize(roundi(part.get_width() * factor), roundi(part.get_height() * factor), Image.INTERPOLATE_LANCZOS)
		oval(cell, 96, 173, 46, 9, "22192350")
		oval(cell, 96, 173, 34, 6, "22192353")
		paste(cell, part, ((192 - part.get_width()) >> 1) + int(layout[key].offsets[n]), 175 - part.get_height())
		paste(atlas, cell, (n % 4) * 192, (n >> 2) * 192)
	write("battle/" + hero, atlas)


func field_sheet(hero: String) -> void:
	var npc: bool = layout.people.has(hero)
	var page: String = "npcs" if npc else hero + "_map"
	var cols: int = 1 if npc else 6
	var atlas: Image = blank(64 * cols, 64 * 4)
	for d: int in range(4):
		for n: int in range(cols):
			var row: int = [0, 1, 2, 1][d]
			var source_col: int = [0, 1, 2, 3, 2, 0][n]
			var part: Image = isolate(page, row, layout.people.find(hero)) if npc else isolate(page, source_col, row)
			if d == 3:
				part.flip_x()
			var height: int = int(layout.height[hero]) - (1 if n in [1, 3, 5] else 0)
			var factor: float = minf(32.0 / part.get_width(), float(height) / part.get_height())
			part.resize(roundi(part.get_width() * factor), roundi(part.get_height() * factor), Image.INTERPOLATE_LANCZOS)
			if n in [3, 4] and d in [0, 2]:
				var legs: Rect2i = Rect2i(0, part.get_height() - 12, part.get_width(), 12)
				var step: Image = part.get_region(legs)
				step.flip_x()
				part.blit_rect(step, Rect2i(Vector2i.ZERO, legs.size), legs.position)
			part.adjust_bcs(1.07, 1.12, 1.04)
			var cell: Image = blank(64, 64)
			oval(cell, 32, 57, 13, 4, "22192360")
			var dx: int = 0
			if d in [1, 3] and n in [1, 3]:
				dx = -1 if d == 1 else 1
			paste(cell, part, ((64 - part.get_width()) >> 1) + dx, 59 - part.get_height() - int(n == 4))
			if not npc and d != 2:
				var eyes: Array = layout.eyes[hero][row][source_col]
				var y: int = int(eyes.back()) - int(n == 4) + int(n == 5)
				for i: int in range(eyes.size() - 1):
					var x: int = int(eyes[i])
					x = (63 - x if d == 3 else x) + dx
					cell.set_pixel(x, y - 1, Color("301925"))
					cell.set_pixel(x, y, Color("1e1422"))
					cell.set_pixel(x, y + 1, Color("623025"))
					var edge: int = 1 if d == 1 or i == 1 else -1
					cell.set_pixel(x + edge, y - 1, Color("381b22"))
					cell.set_pixel(x + edge, y, Color("ffebbc"))
				if d == 0:
					var mid: int = int(eyes[0]) + 2
					cell.fill_rect(Rect2i(mid, y + 3, 2, 1), Color("a64336"))
			paste(atlas, cell, n * 64, d * 64)
	write("field/" + hero, atlas)
