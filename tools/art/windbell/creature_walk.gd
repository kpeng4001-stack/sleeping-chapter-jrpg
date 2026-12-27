extends SceneTree

const FRAMES := 16
const ART := "assets/sprites/gaits/"
const OUTLINE := Color("402334")
const LEGS := {
	"reed_duck": [[0, 98, 240], [67, 125], 206, "e68531"],
	"cap_courier": [[0, 110, 240], [83, 143], 205, "f5c793"],
	"moss_stag": [[38, 84, 120, 160, 215], [68, 102, 142, 185], 201, "976350"],
	"bronze_beetle": [[0, 83, 121, 155, 205, 240], [58, 106, 135, 183, 216], 196, "324353"],
	"basalt_tortoise": [[0, 75, 105, 174, 240], [45, 90, 140, 202], 205, "645063"],
}
var _parts: Dictionary = {}
var _body: Image
var _board: Image
var _size: int
var _center: Vector2
var _planted: bool


func _init() -> void:
	var base_dir: String = OS.get_cmdline_user_args()[0] + "/"
	var foes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base_dir + "data/enemies.json")).enemies
	DirAccess.make_dir_recursive_absolute(base_dir + ART)
	for id: String in foes:
		var foe: Dictionary = foes[id]
		if not foe.has("field_walk"):
			continue
		_body = Image.load_from_file(base_dir + String(foe.sprite_path).trim_prefix("res://"))
		_body.convert(Image.FORMAT_RGBA8)
		_size = _body.get_width()
		_center = Vector2.ONE * _size * 0.5
		_parts.clear()
		_split(id)
		var cell: int = 192 if _size == 320 else 128
		var rows: int = 2 if foe.field_walk.gait == "step" else 1
		var sheet := Image.create_empty(cell * FRAMES, cell * rows, false, Image.FORMAT_RGBA8)
		for i: int in FRAMES * rows:
			_planted = i >= FRAMES
			_board = Image.create_empty(_size * 2, _size * 2, false, Image.FORMAT_RGBA8)
			_draw_pose(id, (i % FRAMES) * TAU / FRAMES)
			var rect: Rect2i = _board.get_used_rect()
			var pad: int = _size >> 2
			assert(Rect2i(pad, pad, _size * 3 >> 1, _size * 3 >> 1).encloses(rect), id + str(rect))
			var frame: Image = _board.get_region(Rect2i(pad, pad, _size * 3 >> 1, _size * 3 >> 1))
			frame.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(frame, Rect2i(0, 0, cell, cell), Vector2i(i % FRAMES * cell, int(_planted) * cell))
		assert(sheet.save_png(base_dir + ART + id + ".png") == OK)
		print("Field poses ", id)
	quit()


func _cut(key: String, points: Array) -> void:
	var poly := PackedVector2Array()
	for i: int in range(0, points.size(), 2):
		poly.append(Vector2(points[i], points[i + 1]))
	var part := Image.create_empty(_size, _size, false, Image.FORMAT_RGBA8)
	for y: int in _size:
		for x: int in _size:
			if Geometry2D.is_point_in_polygon(Vector2(x, y), poly):
				part.set_pixel(x, y, _body.get_pixel(x, y))
				_body.set_pixel(x, y, Color.TRANSPARENT)
	_parts[key] = part


func _split(id: String) -> void:
	if LEGS.has(id):
		var rig: Array = LEGS[id]
		var edges: Array = rig[0]
		for i: int in rig[1].size():
			_cut(str(i), [edges[i], rig[2], edges[i + 1], rig[2], edges[i + 1], 240, edges[i], 240])
		_parts["body"] = _body
		return
	match id:
		"lily_frog":
			_cut("flower", [128, 0, 240, 0, 240, 87, 204, 99, 150, 81, 128, 50])
		"soot_drake":
			_cut("tail", [173, 164, 179, 71, 240, 70, 240, 240, 182, 240])
		"mimic":
			_cut("lid", [0, 0, 240, 0, 240, 118, 189, 121, 133, 111, 88, 111, 0, 121])
		"peach_fairy":
			_cut("wing", [116, 126, 155, 89, 150, 40, 181, 0, 240, 0, 240, 216, 174, 197, 156, 140])
		"moon_moth":
			_cut("wing", [91, 108, 127, 42, 240, 21, 240, 240, 174, 235, 146, 178, 95, 143])
		"kiln_wyvern":
			_cut("wing", [132, 0, 240, 0, 240, 130, 194, 154, 163, 138, 133, 133, 112, 117, 133, 83])
		"gauge_jelly":
			_cut("left", [0, 128, 86, 128, 91, 240, 0, 240])
			_cut("right", [143, 126, 240, 126, 240, 240, 147, 240])
			_cut("core", [0, 140, 240, 140, 240, 240, 0, 240])
		"wheat_boar", "clock_lion":
			var edges: Array = [22, 75, 119, 164, 209] if id == "wheat_boar" else [16, 78, 129, 184, 238]
			for i: int in 4:
				_cut(str(i), [edges[i], 199, edges[i + 1], 199, edges[i + 1], 240, edges[i], 240])
		"star_hare":
			_cut("ears", [0, 0, 206, 0, 190, 66, 158, 82, 128, 105, 0, 100])
			_cut("paw", [131, 194, 166, 189, 189, 240, 146, 240])
		"wheat_slime":
			_cut("sprout", [0, 0, 220, 0, 220, 85, 159, 88, 120, 81, 85, 91, 64, 120, 0, 121])
		"grumpy_scarecrow":
			_cut("fork", [0, 40, 61, 77, 61, 128, 80, 147, 82, 164, 97, 215, 86, 223, 61, 173, 0, 149])
			_cut("near", [59, 192, 111, 190, 120, 240, 54, 240])
			_cut("far", [125, 191, 184, 189, 195, 240, 118, 240])
		"lost_ram":
			for i: int in 4:
				var start: int = 44 + i * 34
				_cut(str(i), [start, 202, start + 34, 206, start + 37, 240, start - 3, 240])
		"mail_mole":
			_cut("mail", [0, 74, 70, 82, 83, 118, 70, 165, 77, 184, 52, 207, 0, 200])
			_cut("near", [34, 202, 88, 195, 117, 212, 120, 240, 28, 240])
			_cut("far", [151, 205, 186, 197, 232, 220, 228, 240, 136, 240])
		"honey_guard":
			_cut("wings", [0, 0, 101, 0, 114, 65, 95, 84, 86, 114, 59, 131, 0, 147])
		"dandelion_sprite":
			_cut("seed", [0, 0, 230, 0, 224, 135, 144, 123, 125, 109, 90, 108, 43, 120, 0, 109])
		"bell_magpie":
			_cut("wing", [25, 202, 94, 141, 124, 121, 152, 122, 158, 142, 114, 182, 85, 196])
			_cut("near", [66, 192, 120, 194, 146, 240, 66, 240])
			_cut("far", [122, 193, 167, 183, 189, 240, 145, 240])
		"key_owl":
			_cut("key", [0, 0, 210, 0, 207, 50, 133, 49, 86, 62, 0, 65])
			_cut("wing", [0, 150, 70, 121, 95, 115, 119, 149, 105, 177, 34, 225, 0, 225])
		"wheat_squirrel":
			_cut("tail", [0, 0, 124, 0, 130, 67, 93, 58, 108, 121, 54, 154, 88, 203, 91, 220, 0, 220])
		"windmill_golem":
			_cut("near", [58, 268, 161, 260, 163, 320, 51, 320])
			_cut("far", [181, 260, 278, 253, 302, 320, 170, 320])
			_cut("fist", [45, 178, 118, 172, 144, 231, 131, 269, 66, 277, 46, 211])
			_cut("blade", [0, 0, 320, 0, 320, 220, 270, 194, 244, 124, 222, 118, 217, 70, 163, 62, 130, 90, 112, 122, 80, 145, 63, 211, 0, 233])
		_:
			assert(false, "Missing field rig for " + id)
	_parts["body"] = _body


func _place(key: String, pivot: Vector2, offset: Vector2, angle: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
	var piece: Image = _parts[key]
	var transform := Transform2D(angle, scale, 0.0, _center + pivot + offset).translated_local(-pivot)
	var inverse: Transform2D = transform.affine_inverse()
	var area: Rect2 = transform * Rect2(piece.get_used_rect())
	var bounds: Rect2i = Rect2i(area).grow(2).intersection(Rect2i(Vector2i.ZERO, _board.get_size()))
	for y: int in range(bounds.position.y, bounds.end.y):
		for x: int in range(bounds.position.x, bounds.end.x):
			var point := Vector2i((inverse * Vector2(x, y)).round())
			if point.x < 0 or point.y < 0 or point.x >= _size or point.y >= _size:
				continue
			var pixel: Color = piece.get_pixelv(point)
			if pixel.a > 0.05:
				_board.set_pixel(x, y, _board.get_pixel(x, y).blend(pixel))


func _joint(a: Vector2, b: Vector2, radius: int, color: Color) -> void:
	var length: int = ceili(a.distance_to(b)) + 1
	for r: int in [radius, radius - 3]:
		for i: int in range(length + 1):
			var pos := Vector2i((_center + a.lerp(b, float(i) / length)).round())
			for y: int in range(-r, r + 1):
				var width: int = roundi(sqrt(float(r * r - y * y)))
				_board.fill_rect(Rect2i(pos.x - width, pos.y + y, width * 2 + 1, 1), OUTLINE if r == radius else color)


func _foot(key: String, pivot: Vector2, phase: float, reach: float, lift: float, radius: int, color: Color) -> void:
	var t: float = fposmod(phase / TAU, 1.0)
	var x: float = 1.0 - 4.0 * t if t <= 0.5 else cos(TAU * t)
	var h: float = maxf(0.0, -sin(phase))
	var move := Vector2(reach * x * (h if _planted else 1.0), -lift * h)
	_joint(pivot - Vector2(0, 11), pivot + move + Vector2(0, 6), radius, color)
	_place(key, pivot, move, 0.23 * h * x)


func _draw_pose(id: String, phase: float) -> void:
	var wave: float = sin(phase)
	var bounce: float = absf(wave)
	var arc: float = maxf(0.0, sin(phase * 0.5) - 0.25) / 0.75
	var up := Vector2.UP
	if LEGS.has(id):
		var rig: Array = LEGS[id]
		var small: bool = rig[1].size() == 2
		for i: int in rig[1].size():
			var opposite: bool = i % 2 == 1 if small or id == "bronze_beetle" else i in [0, 3]
			var lift: int = 9 if id == "basalt_tortoise" else 13
			var reach: int = 17 if id == "moss_stag" else 11
			_foot(str(i), Vector2(rig[1][i], rig[2]), phase + (PI if opposite else 0.0), reach, lift, 8, Color(rig[3]))
		_place("body", Vector2(120, 179), up * bounce * (6 if small else 3), wave * (0.055 if small else 0.02))
		return
	match id:
		"lily_frog", "soot_drake", "mimic":
			var jump: Vector2 = up * arc * (43 if id == "lily_frog" else 22)
			var tilt: float = -0.068 * wave
			if id == "soot_drake":
				_place("tail", Vector2(179, 192), jump + Vector2(-7, 0), 0.21 * cos(phase))
			_place("body", Vector2(120, 202), jump, tilt)
			if id == "lily_frog":
				_place("flower", Vector2(178, 76), jump + Vector2(143 * tilt, 4), 0.16 * sin(phase - 0.8))
			if id == "mimic":
				_place("lid", Vector2(189, 115), jump + Vector2(85 * tilt, 3), tilt + 0.14 * arc)
		"peach_fairy", "moon_moth", "kiln_wyvern":
			var pivot := Vector2(124, 129) if id == "peach_fairy" else Vector2(103, 132)
			var strength: float = 0.29 if id == "kiln_wyvern" else 0.42
			_place("wing", pivot, Vector2(-6, 0), strength * wave, Vector2(0.86 + 0.14 * cos(phase), 1))
			_place("body", pivot, Vector2.ZERO, -0.055 * cos(phase))
		"gauge_jelly":
			_place("left", Vector2(80, 129), up * 6, 0.18 * wave)
			_place("right", Vector2(159, 129), up * 7, -0.18 * wave)
			_place("core", Vector2(121, 144), up * 6, 0.14 * cos(phase))
			_place("body", Vector2(120, 105), Vector2.ZERO, 0.052 * wave)
		"wheat_boar", "clock_lion":
			var boar: bool = id == "wheat_boar"
			var paws: Array = [54, 94, 138, 182] if boar else [50, 98, 161, 202]
			for i: int in [1, 3, 0, 2]:
				var swing: float = phase + (PI if i in [0, 3] else 0.0)
				var fur := Color("a7673d" if boar else "cd9958")
				_foot(str(i), Vector2(paws[i], 201), swing, 15 if boar else 13, 13, 14, fur if i % 2 == 0 else fur.darkened(0.35))
			_place("body", Vector2(120, 161), up * bounce * (7 if boar else 4), wave * (0.04 if boar else 0.025))
		"star_hare":
			var hop: Vector2 = up * 36 * arc
			_joint(Vector2(149, 174) + hop, Vector2(168, 209) + hop, 13, Color("ffedd1"))
			_place("paw", Vector2(151, 195), hop + up * 8 * arc, -0.58 * arc)
			_place("ears", Vector2(162, 79), hop + Vector2(6, 8), 0.14 * cos(phase))
			_place("body", Vector2(145, 152), hop, -0.08 * wave)
		"wheat_slime":
			var stretch: float = 0.13 * sin(phase - 0.8) - 0.14 * (1.0 - arc)
			var size := Vector2(1.0 - 0.6 * stretch, 1.0 + stretch)
			var hop: Vector2 = up * 30.0 * arc
			_place("body", Vector2(120, 231), hop, 0, size)
			_place("sprout", Vector2(118, 93), hop + up * (138 * stretch - 9), 0.21 * cos(phase))
		"grumpy_scarecrow":
			_foot("far", Vector2(153, 195), phase + PI, 26, 19, 8, Color("b47941"))
			_foot("near", Vector2(101, 195), phase, 26, 19, 8, Color("b47941"))
			_place("body", Vector2(122, 173), up * 8 * bounce, 0.07 * wave)
			_place("fork", Vector2(68, 150), Vector2(6 * wave, -7 * bounce), -0.15 * cos(phase))
		"lost_ram":
			for i: int in 4:
				_foot(str(i), Vector2(60 + i * 34, 205), phase + (PI if i in [0, 3] else 0.0), 14, 15, 10, Color("bea184"))
			_place("body", Vector2(133, 151), up * 7 * bounce, 0.045 * wave)
		"mail_mole":
			_foot("far", Vector2(175, 203), phase + PI, 15, 12, 14, Color("624354"))
			_foot("near", Vector2(85, 203), phase, 15, 12, 14, Color("624354"))
			_place("mail", Vector2(72, 132), Vector2(9, -5 * bounce), 0.2 * cos(phase))
			_place("body", Vector2(116, 199), up * 7 * bounce, 0.05 * wave)
		"honey_guard":
			_place("wings", Vector2(99, 100), Vector2(8, 0), 0.26 + 0.6 * wave, Vector2(1, 1 - 0.32 * bounce))
			_place("body", Vector2(123, 106), Vector2.ZERO, 0.045 * cos(phase))
		"dandelion_sprite":
			var drift: float = 0.24 * wave
			_place("seed", Vector2(132, 110), Vector2(0, 4), drift)
			_joint(Vector2(129, 97), Vector2(146, 149), 5, Color("96a53b"))
			_place("body", Vector2(145, 154), Vector2.ZERO, -0.18 * sin(phase + 0.6))
		"bell_magpie":
			_foot("far", Vector2(142, 193), phase + PI, 18, 14, 6, Color("92603c"))
			_foot("near", Vector2(110, 195), phase, 18, 14, 6, Color("92603c"))
			_joint(Vector2(88, 163), Vector2(137, 145), 23, Color("263463"))
			_place("body", Vector2(118, 190), up * 6 * bounce, -0.05 * wave)
			_joint(Vector2(85, 169), Vector2(128, 148), 9, Color("345688"))
			_place("wing", Vector2(140, 137), up * 5 * bounce, 0.4 + 0.5 * wave)
		"key_owl":
			var hop: Vector2 = up * 16 * arc
			_place("key", Vector2(114, 53), hop + Vector2(0, 4), 0.28 * wave, Vector2(0.78 + 0.22 * cos(phase), 1))
			_joint(Vector2(70, 167) + hop, Vector2(109, 143) + hop, 28, Color("805230"))
			_place("body", Vector2(121, 223), hop, 0.035 * wave)
			_place("wing", Vector2(95, 144), hop, 0.83 * arc)
		"wheat_squirrel":
			var hop: Vector2 = up * 26 * arc
			_place("tail", Vector2(83, 198), hop + Vector2(9, 0), -0.22 * cos(phase))
			_place("body", Vector2(123, 219), hop, -0.12 * wave)
		"windmill_golem":
			_place("blade", Vector2(164, 122), Vector2.ZERO, 0.11 * wave)
			_foot("near", Vector2(119, 266), phase, 10, 13, 22, Color("766054"))
			_foot("far", Vector2(237, 266), phase + PI, 10, 13, 22, Color("766054"))
			_place("body", Vector2(167, 231), up * 5 * bounce, 0.042 * wave)
			_place("fist", Vector2(89, 180), up * 4 * bounce, -0.17 * cos(phase))
