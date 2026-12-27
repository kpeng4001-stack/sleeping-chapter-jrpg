extends SceneTree

const ResidentWalk = preload("resident_walk.gd")

const MOODS: Array[String] = ["neutral", "happy", "sweat", "surprise", "angry", "embarrassed", "sad", "serious"]
const HEROES: Array[String] = ["raine", "hilda", "noah", "fina", "amu", "kasim"]
const OUT: String = "assets/sprites/"
const RECRUITS: Array[String] = ["mia", "eve", "miye"]
var raw_dir: String = "docs/windbell/source/"
var root_dir: String
var lpc: String
var layout: Dictionary
var cache: Dictionary = {}
var written: int = 0


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var heroes_only: bool = args.size() == 3 and args[2] == "--heroes-only"
	var recruits_only: bool = args.size() == 3 and args[2] == "--recruits"
	var foes_only: bool = args.size() == 3 and args[2] == "--foes"
	if args.size() != 2 and not heroes_only and not recruits_only and not foes_only:
		printerr("Expected output project path and LPC Revised path [--heroes-only|--recruits|--foes]")
		quit(2)
		return
	root_dir = args[0] + "/"
	lpc = args[1] + "/"
	layout = JSON.parse_string(FileAccess.get_file_as_string(root_dir + "tools/art/windbell/layout.json"))
	for folder: String in ["portraits", "props", "enemies", "chimes", "windbell/faces", "windbell/battle", "windbell/road", "windbell/field"]:
		DirAccess.make_dir_recursive_absolute(root_dir + OUT + folder)
	if foes_only:
		monsters()
		quit()
		return
	if not heroes_only:
		recruits()
		if recruits_only:
			print("Baked %d party PNGs" % written)
			quit()
			return
	for hero: String in HEROES:
		portraits(hero + "_faces", MOODS, hero)
		battle_sheet(hero)
		field_sheet(hero)
	techniques()
	if not heroes_only:
		for key: String in layout.expressions:
			portraits(key, layout.expressions[key])
		for page: String in layout.villagers:
			for person: String in layout.villagers[page]:
				field_sheet(person, page)
		monsters()
		mascot_and_compass()
		landscape()
	print("Baked %d PNGs" % written)
	quit()


func recruits() -> void:
	for actor: String in RECRUITS:
		portraits(actor + "_faces", MOODS, actor)
		battle_sheet(actor)
		field_sheet(actor)
	for animal: String in ["xiaobai", "xuetuan"]:
		field_sheet(animal)
		var atlas: Image = blank(384, 192)
		var heights: Array = layout[animal + "_action"].heights
		for n: int in range(8):
			var part: Image = isolate(animal + "_action", n % 4, n >> 2)
			var factor: float = minf(88.0 / part.get_width(), float(heights[n]) / part.get_height())
			part.resize(roundi(part.get_width() * factor), roundi(part.get_height() * factor), Image.INTERPOLATE_LANCZOS)
			paste(atlas, part, n % 4 * 96 + ((96 - part.get_width()) >> 1), (n >> 2) * 96 + 86 - part.get_height())
		write("windbell/battle/" + animal, atlas)
	battle_sheet("hilda_cover", "hilda_cover")
	battle_sheet("raine_chart", "raine_chart")
	var signals: Image = Image.new()
	var error: Error = signals.load_svg_from_string(FileAccess.get_file_as_string(root_dir + raw_dir + "party_signals.svg"))
	assert(error == OK and signals.get_size() == Vector2i(192, 144))
	write("windbell/battle/party_signals", signals)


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


func portraits(key: String, expressions: Array, hero: String = "") -> void:
	var sheet: Image = read(root_dir + raw_dir + key + ".png")
	assert(sheet.get_size() == Vector2i(720, ceili(expressions.size() / 4.0) * 180))
	for n: int in range(expressions.size()):
		var parts: PackedStringArray = String(expressions[n]).split("/")
		var actor: String = hero if not hero.is_empty() else parts[0]
		var mood: String = parts[-1]
		assert(mood in MOODS)
		var face: Image = sheet.get_region(Rect2i(n % 4 * 180, (n >> 2) * 180, 180, 180))
		face.resize(360, 360, Image.INTERPOLATE_NEAREST)
		if mood == "neutral":
			write("portraits/" + actor, face)
		else:
			write("windbell/faces/" + actor + "_" + mood, face)


func frame_portrait(face: Image) -> void:
	face.resize(360, 360, Image.INTERPOLATE_LANCZOS)
	for i: int in range(3):
		var ink: Color = Color("121520") if i < 2 else Color("d7bc76")
		face.fill_rect(Rect2i(i, i, 360 - 2 * i, 1), ink)
		face.fill_rect(Rect2i(i, 359 - i, 360 - 2 * i, 1), ink)
		face.fill_rect(Rect2i(i, i, 1, 360 - 2 * i), ink)
		face.fill_rect(Rect2i(359 - i, i, 1, 360 - 2 * i), ink)


func mascot_and_compass() -> void:
	var compass: Image = read(root_dir + raw_dir + "compass.png")
	frame_portrait(compass)
	write("portraits/narrator", compass)
	var cat: Image = cut(read(root_dir + raw_dir + "dough.png"), 64, 48, 4)
	write("props/cat_dough_hd", cat)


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


func monsters(meadow_only: bool = false) -> void:
	for page: String in layout.foes:
		if meadow_only and page not in ["flock", "couriers"]:
			continue
		var names: Array = layout.foes[page]
		for row: int in range(names.size()):
			var id: String = names[row]
			var spec: Dictionary = layout.monsters[id]
			var size: int = spec.size_px
			var out: Image = blank(size * 3, size)
			for col: int in range(4):
				var shape: Image = isolate(page, col, row)
				var cell: Image = cut(shape, size, size, size >> 5)
				if col == 0:
					write(spec.path, cell)
				else:
					paste(out, cell, (col - 1) * size, 0)
			write("windbell/battle/" + id, out)


func oval(im: Image, cx: int, cy: int, rx: int, ry: int, color: String) -> void:
	for y: int in range(-ry, ry + 1):
		var span: int = roundi(rx * sqrt(maxf(0, 1.0 - float(y * y) / (ry * ry))))
		im.fill_rect(Rect2i(cx - span, cy + y, 2 * span + 1, 1), Color(color))


func landscape() -> void:
	var sheet: Image = read(root_dir + raw_dir + "road.png")
	var names: Array[String] = ["wind_bells", "arch", "cart", "sheaves"]
	var sizes: Array[Vector2i] = [Vector2i(96, 88), Vector2i(106, 108), Vector2i(82, 72), Vector2i(56, 52)]
	for i: int in range(4):
		var part: Image = sheet.get_region(Rect2i((i % 2) * 627, (i >> 1) * 627, 627, 627))
		write("windbell/road/" + names[i], cut(part, sizes[i].x, sizes[i].y, 1))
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
		write("windbell/road/grain_%d" % n, patch)


func isolate(key: String, col: int, row: int) -> Image:
	var page: Image = read(root_dir + raw_dir + key + ".png")
	var xs: Array = layout[key].cols[row]
	var ys: Array = layout[key].rows
	var box: Rect2i = Rect2i(int(xs[col]), int(ys[row]), int(xs[col + 1] - xs[col]), int(ys[row + 1] - ys[row]))
	var img: Image = page.get_region(box)
	for seam: Dictionary in layout[key].get("seams", []):
		var edge: int = seam.boundary
		if row != int(seam.row) or col not in [edge - 1, edge]:
			continue
		var strips: Array[Rect2i] = []
		for segment: Array in seam.segments:
			var left: int = xs[col] if col < edge else segment[2]
			var right: int = segment[2] if col < edge else xs[col + 1]
			var strip: Rect2i = Rect2i(left, int(segment[0]), right - left, int(segment[1] - segment[0]))
			strips.append(strip)
			box = box.merge(strip)
		img = blank(box.size.x, box.size.y)
		for strip: Rect2i in strips:
			img.blit_rect(page, strip, strip.position - box.position)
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


func battle_sheet(hero: String, source: String = "") -> void:
	var key: String = hero + "_action" if source.is_empty() else source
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
	write("windbell/battle/" + hero, atlas)


func techniques() -> void:
	var tracks: Array = JSON.parse_string(FileAccess.get_file_as_string(root_dir + "tools/art/windbell/techniques.json"))
	var overlays: Image = Image.new()
	var error: Error = overlays.load_svg_from_string(FileAccess.get_file_as_string(root_dir + raw_dir + "techniques.svg"))
	assert(error == OK and overlays.get_size() == Vector2i(768, 576) and tracks.size() == 12)
	var result: Image = blank(768, 576)
	for index: int in range(tracks.size()):
		var hero: String = tracks[index][0]
		var base: int = tracks[index][2]
		var sheet: Image = read(root_dir + OUT + "windbell/battle/" + hero + ".png")
		var origin: Vector2i = Vector2i(base % 4, base >> 2) * 192
		var position: Vector2i = Vector2i(index % 4, index >> 2) * 192
		result.blit_rect(sheet, Rect2i(origin, Vector2i(192, 192)), position)
	result.blend_rect(overlays, Rect2i(Vector2i.ZERO, result.get_size()), Vector2i.ZERO)
	write("windbell/battle/techniques", result)


func field_sheet(hero: String, source: String = "") -> void:
	var npc: bool = not source.is_empty()
	var page: String = source if npc else hero + "_map"
	var cols: int = 1 if npc else 6
	var atlas: Image = blank(64 * cols, 64 * 4)
	for d: int in range(4):
		for n: int in range(cols):
			var row: int = [0, 1, 2, 1][d]
			var part: Image = isolate(page, row, layout.villagers[page].find(hero)) if npc else isolate(page, n, row)
			var height: int = int(layout.height[hero]) - int(n in [1, 4] and layout.height[hero] > 32)
			var factor: float = minf(32.0 / part.get_width(), float(height) / part.get_height())
			part.resize(roundi(part.get_width() * factor), roundi(part.get_height() * factor), Image.INTERPOLATE_LANCZOS)
			part.adjust_bcs(1.07, 1.12, 1.04)
			var cell: Image = blank(64, 64)
			oval(cell, 32, 57, mini(13, height / 3), mini(4, height / 7), "22192360")
			var x: int = (64 - part.get_width()) >> 1
			if d == 3:
				part.flip_x()
				x = 64 - part.get_width() - x
			paste(cell, part, x, 59 - part.get_height())
			paste(atlas, cell, n * 64, d * 64)
	if npc:
		atlas = ResidentWalk.sheet(atlas, hero)
	write(("chimes/" if source == "pasture_map" else "windbell/field/") + hero, atlas)
