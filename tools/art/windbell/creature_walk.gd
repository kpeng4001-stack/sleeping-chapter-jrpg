extends SceneTree

const COLUMNS := 16
const FRAMES := 32
const ART := "assets/sprites/gaits/"
const OUTLINE := Color("402334")
const LEGS := {
	"reed_duck": [[0, 88, 240], [67, 125], 201, "e68531", 8],
	"cap_courier": [[49, 110, 163], [83, 143], 211, "f5c793", 15],
	"moss_stag": [[34, 85, 120, 160, 215], [71, 102, 142, 180], 188, "976350", 10],
	"bronze_beetle": [[0, 80, 118, 154, 201, 240], [58, 106, 135, 183, 216], 195, "324353", 10],
	"basalt_tortoise": [[0, 75, 105, 172, 240], [45, 90, 140, 202], 203, "645063", 15],
}
var _parts: Dictionary = {}
var _body: Image
var _board: Image
var _size: int
var _center: Vector2
var _planted: bool
var _reach: float


func _init() -> void:
	var base_dir: String = OS.get_cmdline_user_args()[0] + "/"
	var foes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base_dir + "data/enemies.json")).enemies
	DirAccess.make_dir_recursive_absolute(base_dir + ART)
	for id: String in foes:
		var foe: Dictionary = foes[id]
		_reach = foe.field_walk.stride * (-0.25 if foe.get("faces_left", false) else 0.25)
		_body = Image.load_from_file(base_dir + String(foe.sprite_path).trim_prefix("res://"))
		_body.convert(Image.FORMAT_RGBA8)
		_size = _body.get_width()
		_center = Vector2.ONE * _size * 0.5
		_parts.clear()
		_split(id)
		var cell: int = 192 if _size == 320 else 128
		var rows: int = 2 if foe.field_walk.gait == "fly" else 4
		var sheet := Image.create_empty(cell * COLUMNS, cell * rows, false, Image.FORMAT_RGBA8)
		for i: int in COLUMNS * rows:
			_planted = i >= FRAMES
			_board = Image.create_empty(_size * 2, _size * 2, false, Image.FORMAT_RGBA8)
			_draw_pose(id, (i % FRAMES) * TAU / FRAMES)
			var rect: Rect2i = _board.get_used_rect()
			var pad: int = _size >> 2
			assert(Rect2i(pad, pad, _size * 3 >> 1, _size * 3 >> 1).encloses(rect), id + str(rect))
			var frame: Image = _board.get_region(Rect2i(pad, pad, _size * 3 >> 1, _size * 3 >> 1))
			frame.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(frame, Rect2i(0, 0, cell, cell), Vector2i(i % COLUMNS * cell, (i >> 4) * cell))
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
		"steam_colossus":
			_cut("steam", [0, 0, 154, 0, 154, 73, 128, 64, 107, 69, 93, 78, 0, 80])
			_cut("vent", [154, 0, 320, 0, 320, 75, 200, 76, 179, 76, 154, 87])
			_cut("near", [62, 278, 102, 272, 153, 265, 164, 320, 60, 320])
			_cut("far", [177, 269, 220, 259, 261, 278, 270, 320, 167, 320])
			_cut("fist", [0, 185, 78, 181, 116, 193, 124, 224, 127, 263, 91, 287, 0, 286])
			_cut("claw", [228, 193, 270, 185, 320, 188, 320, 289, 254, 283, 230, 254])
		"boiler_crab":
			_cut("pincer", [0, 139, 37, 144, 71, 151, 69, 179, 51, 210, 33, 240, 0, 240])
			_cut("claw", [42, 240, 66, 186, 90, 163, 123, 150, 148, 181, 139, 219, 137, 240])
			_cut("near", [151, 183, 186, 170, 203, 196, 199, 240, 151, 240])
			_cut("far", [193, 167, 240, 149, 240, 240, 196, 240, 203, 195])
			_cut("valve", [72, 0, 153, 0, 157, 85, 97, 88, 72, 84])
		"geode":
			_cut("near", [0, 159, 48, 157, 78, 177, 72, 240, 0, 240])
			_cut("far", [123, 240, 128, 180, 162, 158, 193, 148, 240, 152, 240, 240])
			_cut("crystals", [77, 0, 240, 0, 240, 159, 203, 145, 182, 109, 145, 97, 117, 86, 71, 75])
		"slag_slime":
			_cut("shell", [0, 0, 240, 0, 240, 154, 202, 151, 154, 179, 130, 174, 108, 114, 65, 143, 40, 133, 0, 180])
		"ore_cart":
			_cut("ore", [0, 0, 240, 0, 240, 78, 196, 93, 125, 107, 79, 111, 0, 105])
			_cut("near", [103, 240, 110, 194, 127, 181, 148, 182, 158, 208, 147, 240])
			_cut("far", [157, 240, 165, 190, 175, 174, 201, 162, 223, 174, 240, 240])
		"lily_frog":
			_cut("flower", [128, 0, 240, 0, 240, 87, 204, 99, 150, 81, 128, 50])
		"soot_drake":
			_cut("tail", [173, 164, 179, 71, 240, 70, 240, 240, 182, 240])
		"mimic":
			_cut("lid", [0, 0, 240, 0, 240, 118, 189, 121, 133, 111, 88, 111, 0, 121])
		"peach_fairy":
			_cut("wing", [110, 128, 147, 102, 161, 70, 148, 46, 138, 0, 240, 0, 240, 178, 178, 165, 147, 141])
		"moon_moth":
			_cut("wing", [94, 115, 76, 97, 85, 77, 74, 25, 240, 18, 240, 240, 165, 234, 156, 202, 111, 151, 104, 143])
		"kiln_wyvern":
			_cut("wing", [116, 42, 139, 26, 240, 33, 240, 130, 206, 133, 205, 148, 178, 168, 159, 149, 137, 137, 111, 119, 129, 100, 123, 73, 114, 65])
		"gauge_jelly":
			_cut("left", [0, 128, 86, 128, 91, 240, 0, 240])
			_cut("right", [143, 126, 240, 126, 240, 240, 147, 240])
			_cut("core", [0, 140, 240, 140, 240, 240, 0, 240])
		"wheat_boar", "clock_lion":
			var edges: Array = [22, 76, 116, 162, 212] if id == "wheat_boar" else [16, 76, 129, 189, 238]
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
			_cut("tail", [0, 0, 102, 0, 137, 70, 110, 72, 96, 66, 108, 121, 104, 135, 71, 147, 45, 169, 0, 161])
		"windmill_golem":
			_cut("near", [58, 272, 139, 268, 164, 260, 169, 320, 51, 320])
			_cut("far", [184, 262, 228, 268, 282, 256, 302, 320, 170, 320])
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


func _wheel(key: String, center: Vector2, roll: float) -> void:
	_place(key, center, Vector2.ZERO)
	for i: int in 3:
		var spoke: Vector2 = Vector2.from_angle(TAU * i / 3.0 - roll) * Vector2(9, 13)
		spoke.y -= 0.32 * spoke.x
		_joint(center + spoke * 0.52, center + spoke, 4, Color("e69455" if i == 0 else "936058"))


func _foot(key: String, pivot: Vector2, phase: float, lift: float, radius: int, color: Color) -> void:
	var t: float = fposmod(phase / TAU, 1.0)
	var x: float = 1.0 - 4.0 * t if t <= 0.5 else cos(TAU * t)
	var h: float = maxf(0.0, -sin(phase))
	x *= signf(_reach)
	var move := Vector2.ZERO if _planted else Vector2(absf(_reach) * x, -lift * h)
	_joint(pivot - Vector2(0, 11), pivot + move + Vector2(0, 6), radius, color)
	_place(key, pivot, move, 0.0 if _planted else 0.23 * h * x)


func _draw_pose(id: String, phase: float) -> void:
	var wave: float = sin(phase) * (0.42 if _planted else 1.0)
	var bounce: float = (0.5 - 0.5 * cos(phase)) if _planted else wave * wave
	var flight: float = clampf((phase / TAU - 0.12) / 0.76, 0.0, 1.0)
	var arc: float = 0.0 if _planted else 4.0 * flight * (1.0 - flight)
	var spring: float = 0.032 * sin(phase - 0.6) if _planted else 0.09 * wave - 0.085 * (1.0 - arc)
	var shape := Vector2(1.0 - spring * 0.5, 1.0 + spring)
	var up := Vector2.UP
	if LEGS.has(id):
		var rig: Array = LEGS[id]
		var small: bool = rig[1].size() == 2
		for i: int in rig[1].size():
			var opposite: bool = i % 2 == 1 if small or id == "bronze_beetle" else i in [0, 3]
			var lift: int = 9 if id == "basalt_tortoise" else 13
			_foot(str(i), Vector2(rig[1][i], rig[2]), phase + (PI if opposite else 0.0), lift, rig[4], Color(rig[3]))
		if id == "cap_courier":
			_joint(Vector2(91, 191), Vector2(123, 191), 23, Color("e0a279"))
		_place("body", Vector2(120, 179), up * bounce * (6 if small else 3), wave * (0.045 if small else 0.026))
		return
	match id:
		"steam_colossus":
			var body := Vector2(5 * wave, -6 * bounce)
			_place("steam", Vector2(121, 67), body + Vector2(0, 7), 0.18 * sin(phase - 0.6), Vector2(1.0 + 0.09 * wave, 1.0 + 0.24 * cos(phase)))
			_place("vent", Vector2(188, 76), body + Vector2(0, 6), 0.21 * cos(phase), Vector2(1.0 - 0.12 * wave, 1.0 - 0.25 * cos(phase)))
			_foot("near", Vector2(118, 272), phase, 18, 24, Color("764842"))
			_foot("far", Vector2(203, 272), phase + PI, 18, 24, Color("764842"))
			_place("body", Vector2(160, 190), body, 0.032 * wave)
			var swing: float = (0.065 if _planted else 0.23) * cos(phase - 0.45)
			_place("claw", Vector2(258, 198), body + Vector2(-5, -7 + 3 * wave), -swing)
			_place("fist", Vector2(81, 192), body + Vector2(4, -6 - 4 * wave), swing)
		"boiler_crab":
			_foot("far", Vector2(206, 174), phase + PI, 15, 11, Color("386064"))
			_foot("near", Vector2(179, 179), phase, 17, 11, Color("386064"))
			var body := Vector2(3 * wave, -6 * bounce)
			_place("pincer", Vector2(71, 167), body + Vector2(6, -3), 0.21 * sin(phase - 0.4))
			_place("valve", Vector2(129, 82), body + Vector2(0, 4 - 5 * wave), 0.10 * wave, Vector2(0.93 + 0.07 * cos(phase), 1))
			_place("body", Vector2(135, 165), body, 0.047 * wave)
			_place("claw", Vector2(137, 163), body + Vector2(6, 3 * wave), -0.26 * sin(phase - 0.4))
		"geode":
			var body := Vector2(5 * wave, -7 * bounce)
			_place("crystals", Vector2(139, 102), body + Vector2(-4, 7), 0.062 * sin(phase - 0.6))
			_joint(Vector2(163, 164), Vector2(189, 173), 26, Color("784561"))
			_place("body", Vector2(120, 191), body, 0.056 * wave)
			_foot("near", Vector2(48, 171), phase, 19, 21, Color("623949"))
			_foot("far", Vector2(160, 173), phase + PI, 19, 26, Color("623949"))
		"slag_slime":
			var hop: Vector2 = up * 34 * arc
			_place("body", Vector2(120, 226), hop, 0, Vector2(1.0 - spring, 1.0 + 1.4 * spring))
			_place("shell", Vector2(119, 134), hop + Vector2(4 * wave, 7 - 112 * spring + 4 * sin(phase - 0.85)), -0.08 * wave)
		"ore_cart":
			var body := Vector2.ZERO if _planted else up * (2.5 * bounce)
			_joint(Vector2(128, 180), Vector2(189, 166), 17, Color("653843"))
			_place("ore", Vector2(128, 107), body + Vector2(2 * wave, 7 - 4 * wave), -0.043 * wave)
			_place("body", Vector2(137, 194), body, 0.025 * wave, Vector2(1.0, 1.0 + 0.012 * sin(phase - 0.5)))
			var roll: float = 0.0 if _planted else phase
			_wheel("near", Vector2(134, 207), roll)
			_wheel("far", Vector2(194, 194), roll)
		"lily_frog", "soot_drake", "mimic":
			var jump: Vector2 = up * arc * (43 if id == "lily_frog" else 22)
			var tilt: float = -0.068 * wave
			if id == "soot_drake":
				_place("tail", Vector2(179, 192), jump + Vector2(-7, 0), 0.21 * cos(phase))
			_place("body", Vector2(120, 202), jump, tilt, shape)
			if id == "lily_frog":
				_place("flower", Vector2(178, 76), jump + Vector2(143 * tilt, 4 - spring * 126), 0.16 * sin(phase - 0.8))
			if id == "mimic":
				_place("lid", Vector2(189, 115), jump + Vector2(85 * tilt, 3 - spring * 87), tilt + 0.14 * arc, shape)
		"peach_fairy", "moon_moth", "kiln_wyvern":
			var pivot := Vector2(124, 129) if id == "peach_fairy" else Vector2(103, 132)
			if id == "kiln_wyvern":
				pivot = Vector2(125, 126)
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
				_foot(str(i), Vector2(paws[i], 201), swing, 13, 16, fur if i % 2 == 0 else fur.darkened(0.35))
			_place("body", Vector2(120, 161), up * bounce * (7 if boar else 4), wave * (0.04 if boar else 0.025))
		"star_hare":
			var hop: Vector2 = up * 36 * arc
			_joint(Vector2(149, 174) + hop, Vector2(168, 209) + hop, 13, Color("ffedd1"))
			_place("paw", Vector2(151, 195), hop + up * 8 * arc, -0.58 * arc)
			_place("ears", Vector2(162, 79), hop + Vector2(6, 8 - spring * 124), 0.14 * cos(phase))
			_place("body", Vector2(145, 203), hop, -0.08 * wave, shape)
		"wheat_slime":
			var stretch: float = spring * 1.55
			var size := Vector2(1.0 - 0.6 * stretch, 1.0 + stretch)
			var hop: Vector2 = up * 30.0 * arc
			_place("body", Vector2(120, 231), hop, 0, size)
			_place("sprout", Vector2(118, 93), hop + up * (138 * stretch - 9), 0.21 * cos(phase))
		"grumpy_scarecrow":
			_foot("far", Vector2(153, 195), phase + PI, 19, 8, Color("b47941"))
			_foot("near", Vector2(101, 195), phase, 19, 8, Color("b47941"))
			_place("body", Vector2(122, 173), up * 8 * bounce, 0.07 * wave)
			_place("fork", Vector2(68, 150), Vector2(6 * wave, -7 * bounce), -0.15 * cos(phase))
		"lost_ram":
			for i: int in 4:
				_foot(str(i), Vector2(60 + i * 34, 205), phase + (PI if i in [0, 3] else 0.0), 15, 10, Color("bea184"))
			_place("body", Vector2(133, 151), up * 7 * bounce, 0.045 * wave)
		"mail_mole":
			_foot("far", Vector2(175, 203), phase + PI, 12, 14, Color("624354"))
			_foot("near", Vector2(85, 203), phase, 12, 14, Color("624354"))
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
			_foot("far", Vector2(142, 193), phase + PI, 14, 6, Color("92603c"))
			_foot("near", Vector2(110, 195), phase, 14, 6, Color("92603c"))
			_joint(Vector2(88, 163), Vector2(137, 145), 23, Color("263463"))
			_place("body", Vector2(118, 190), up * 6 * bounce, -0.05 * wave)
			_joint(Vector2(85, 169), Vector2(128, 148), 9, Color("345688"))
			_place("wing", Vector2(140, 137), up * 5 * bounce, 0.4 + 0.5 * wave)
		"key_owl":
			var hop: Vector2 = up * 16 * arc
			_place("key", Vector2(114, 53), hop + Vector2(0, 4), 0.28 * wave, Vector2(0.78 + 0.22 * cos(phase), 1))
			_joint(Vector2(70, 167) + hop, Vector2(109, 143) + hop, 28, Color("805230"))
			_place("body", Vector2(121, 223), hop, 0.035 * wave)
			_place("wing", Vector2(95, 144), hop, 0.13 * sin(phase - 0.4) if _planted else 0.83 * arc)
		"wheat_squirrel":
			var hop: Vector2 = up * 26 * arc
			_joint(Vector2(68, 124) + hop, Vector2(88, 148) + hop, 35, Color("994125"))
			_place("tail", Vector2(81, 142), hop + Vector2(17, 9), -0.125 * cos(phase))
			_place("body", Vector2(123, 219), hop, -0.12 * wave, shape)
		"windmill_golem":
			_place("blade", Vector2(164, 122), Vector2(0, 4), 0.062 * wave)
			_foot("near", Vector2(119, 266), phase, 13, 22, Color("766054"))
			_foot("far", Vector2(237, 266), phase + PI, 13, 22, Color("766054"))
			_place("body", Vector2(167, 231), up * 5 * bounce, 0.042 * wave)
			_place("fist", Vector2(89, 180), Vector2(4, -3 - 2 * bounce), -0.11 * cos(phase))
