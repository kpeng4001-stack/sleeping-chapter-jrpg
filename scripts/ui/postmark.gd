class_name Postmark
extends RefCounted

const ROLL := preload("res://assets/sprites/ui/kept_roll.png")
const BLUE := Color("245580e6")
const INDIGO := Color("263e65d9")
const RUST := Color("9b4029")
const CRUST := Color("d18c3f")
const FLOUR := Color("fce7ac")


static func keepsake(page: Control, age: float) -> void:
	var fade: float = smoothstep(0.0, 0.28, age)
	var sheet := Rect2(180, 80, 720, 480)
	page.draw_rect(Rect2(Vector2.ZERO, page.size), Color(0.06, 0.08, 0.14, 0.67 * fade))
	page.draw_texture_rect(ROLL, Rect2(sheet.position + Vector2(8, 15), sheet.size), false, Color(0.06, 0.04, 0.06, 0.58 * fade))
	page.draw_texture_rect(ROLL, sheet, false, Color(1, 1, 1, fade))


static func paint(page: Control, symbol: String, age: float) -> void:
	var press: float = smoothstep(0.06, 0.32, age)
	match symbol:
		"eggs":
			_eggs(page, press)
			return
		"grass":
			_grass_route(page, press)
			return
		"seven":
			_order(page, press)
			return
		"lunchbox":
			lunchbox(page, Vector2(779, 154), 1.09, Color(RUST, press))
			return
		"tickets":
			_tickets(page, press)
			return
		"prints":
			_prints(page, press)
			return
	if symbol == "buns":
		breakfast(page, Vector2(772, 150), 1.05, press)
		return
	if symbol not in ["harbor", "ram"] or press <= 0:
		return
	var center := Vector2(778, 148)
	page.draw_set_transform(center, -0.16, Vector2.ONE * (1.0 + 0.12 * (1.0 - press)))
	var ink := Color(BLUE, press * 0.87)
	page.draw_circle(Vector2.ZERO, 58, ink, false, 3, true)
	page.draw_arc(Vector2.ZERO, 50, -1.94, 3.83, 56, ink, 1.7, true)
	for i: int in 30:
		var direction: Vector2 = Vector2.RIGHT.rotated(TAU * i / 30)
		page.draw_line(direction * 51, direction * 55, ink, 1.4, true)
	for y: int in [-15, 0, 15]:
		var wave := PackedVector2Array()
		for x: int in range(-122, -58, 2):
			wave.append(Vector2(x, y + 3 * sin(x * 0.14)))
		page.draw_polyline(wave, ink, 2.3, true)
	if symbol == "ram":
		_ram(page, ink)
	else:
		_ship(page, ink)
	page.draw_set_transform(Vector2.ZERO)


static func lunchbox(page: Control, center: Vector2, size: float, ink: Color) -> void:
	page.draw_set_transform(center, -0.08, Vector2.ONE * size)
	var width: float = 3.4 if size >= 1.0 else 5.2
	page.draw_arc(Vector2(0, -20), 18, PI, TAU, 28, ink, width, true)
	page.draw_polyline(PackedVector2Array([
		Vector2(-54, -19), Vector2(52, -21), Vector2(55, -3), Vector2(-56, -1), Vector2(-54, -19)
	]), ink, width, true)
	page.draw_polyline(PackedVector2Array([
		Vector2(-50, -1), Vector2(-48, 34), Vector2(23, 33), Vector2(31, 21),
		Vector2(42, 23), Vector2(48, 14), Vector2(49, -3)
	]), ink, width, true)
	page.draw_rect(Rect2(-12, -7, 23, 14), ink, false, width, true)
	for i: int in 3:
		var start := Vector2(39 + i * 9, 36 - i * 6)
		page.draw_line(start, start + Vector2(4 + i * 3, 13 - i * 4), ink, width, true)
	page.draw_set_transform(Vector2.ZERO)


static func _eggs(page: Control, press: float) -> void:
	for side: int in [-1, 1]:
		page.draw_set_transform(Vector2(775 + 34 * side, 161 - 6 * side), 0.21 * side, Vector2(0.77, 1.0))
		page.draw_circle(Vector2.ZERO, 39, Color(FLOUR, press))
		page.draw_circle(Vector2.ZERO, 40, Color(RUST, press), false, 3.5, true)
		page.draw_arc(Vector2.ZERO, 32, 0.44, 1.62, 16, Color(CRUST, press), 4.0, true)
		for x: int in [-9, 8]:
			page.draw_polyline(PackedVector2Array([
				Vector2(x, -47), Vector2(x + 4, -55), Vector2(x - 2, -62), Vector2(x, -70)
			]), Color(BLUE, press), 2.5, true)
	page.draw_set_transform(Vector2.ZERO)


static func _grass_route(page: Control, press: float) -> void:
	page.draw_set_transform(Vector2(771, 144), -0.08)
	var lake := PackedVector2Array([Vector2(-61, -41), Vector2(-27, -62), Vector2(34, -60),
		Vector2(74, -37), Vector2(72, -1), Vector2(38, 16), Vector2(-7, 4), Vector2(-35, 8), Vector2(-61, -41)])
	page.draw_colored_polygon(lake, Color(BLUE, 0.16))
	page.draw_polyline(lake, INDIGO, 2.8, true)
	for x: int in [-20, 0, 20]:
		page.draw_line(Vector2(x, -40), Vector2(x, -9), RUST, 3.0, true)
	page.draw_line(Vector2(-28, -23), Vector2(28, -28), RUST, 3.0, true)
	for x: int in [54, 70, 86]:
		for lean: int in [-8, 0, 6]:
			page.draw_line(Vector2(x, 55), Vector2(x + lean, 40 + absi(lean)), Color("627141"), 3.2, true)
	var path := PackedVector2Array([Vector2(-92, -23), Vector2(-75, 9), Vector2(-57, 30),
		Vector2(-20, 26), Vector2(16, 46), Vector2(42, 49)])
	var tip: float = press * (path.size() - 1)
	for i: int in ceili(tip):
		page.draw_line(path[i], path[i].lerp(path[i + 1], minf(1.0, tip - i)), Color("af3329"), 4.0, true)
	page.draw_circle(path[0], 5.0, RUST)
	page.draw_set_transform(Vector2.ZERO)


static func _order(page: Control, press: float) -> void:
	page.draw_set_transform(Vector2(779, 149), -0.13)
	page.draw_circle(Vector2.ZERO, 58, Color(RUST, 0.22), false, 1.8, true)
	page.draw_arc(Vector2(1, 2), 61, -1.5, 3.3, 48, Color(RUST, 0.36), 2.4, true)
	page.draw_line(Vector2(-44, -7), Vector2(44, -15), INDIGO, 6.0, true)
	page.draw_polyline(PackedVector2Array([Vector2(-9, -44), Vector2(-12, 17), Vector2(-9, 28), Vector2(0, 31)]), INDIGO, 6.0, true)
	var hook := Color("1a3452", press)
	page.draw_polyline(PackedVector2Array([Vector2(-4, 30), Vector2(23, 33), Vector2(35, 29), Vector2(41, 10)]), hook, 8.0, true)
	page.draw_line(Vector2(29, 28), Vector2(42, 4), hook, 2.6, true)
	page.draw_circle(Vector2(32, 30), 5, hook)
	page.draw_circle(Vector2(45, 29), 1.8, hook)
	page.draw_set_transform(Vector2.ZERO)


static func _tickets(page: Control, press: float) -> void:
	var edge := PackedVector2Array([Vector2(-60, -2), Vector2(-43, -19), Vector2(60, -19),
		Vector2(60, 19), Vector2(-60, 19), Vector2(-60, -2)])
	for i: int in 3:
		var center := Vector2(770 + 7 * i, 102 + 46 * i)
		page.draw_set_transform(center, -0.12 + 0.08 * i)
		var ink := Color(RUST, press)
		page.draw_colored_polygon(edge, Color("edbd78", press))
		page.draw_polyline(edge, ink, 2.0, true)
		page.draw_dashed_line(Vector2(37, -18), Vector2(37, 18), ink, 1.5, 4)
		page.draw_line(Vector2(-43, 2), Vector2(24, -3), ink, 2.0, true)
		for j: int in 3:
			page.draw_rect(Rect2(-27 + j * 15, -6 - j, 11, 13), ink)
		page.draw_circle(Vector2(48, 0), 5.5, ink, false, 1.8, true)
	page.draw_set_transform(Vector2.ZERO)


static func _prints(page: Control, press: float) -> void:
	for i: int in 7:
		var alpha: float = clampf(press * 8 - i, 0.0, 1.0)
		var top: bool = i < 4
		var center := Vector2(714 + (i % 4) * 40 + (0 if top else 19), 123 if top else 173)
		page.draw_set_transform(center, sin(i * 2.2 + 1) * 0.46, Vector2(0.76, 1.0))
		page.draw_circle(Vector2.ZERO, 21, Color("332b2a", alpha * 0.36))
		for ring: int in 6:
			page.draw_arc(Vector2(-1, 2), 3.0 + ring * 3.3, 0.6, TAU + 0.32, 30, Color("30282a", alpha * 0.83), 2.2, true)
	page.draw_set_transform(Vector2.ZERO)


static func _ram(page: Control, ink: Color) -> void:
	for side: int in [-1, 1]:
		var arch := PackedVector2Array()
		for i: int in 44:
			var radius: float = 18 - 0.28 * i
			var angle: float = PI + i * 0.18
			arch.append(Vector2(side * (20 + cos(angle) * radius), -5 + sin(angle) * radius))
		page.draw_polyline(arch, ink, 4.2, true)
		page.draw_line(Vector2(17 * side, 10), Vector2(11 * side, 24), ink, 2.4, true)
		page.draw_line(Vector2(8 * side, 11), Vector2(6 * side, 13), ink, 3.5, true)
		page.draw_arc(Vector2(3 * side, 25), 4, 0.0, PI, 11, ink, 1.8, true)
	page.draw_arc(Vector2(0, 11), 10, -PI, -0.1, 14, ink, 2.5, true)
	page.draw_line(Vector2(-4, 21), Vector2(4, 21), ink, 3.0, true)


static func _ship(page: Control, ink: Color) -> void:
	page.draw_line(Vector2(-5, -33), Vector2(-5, 14), ink, 3.0, true)
	page.draw_colored_polygon(PackedVector2Array([Vector2(0, -26), Vector2(23, 6), Vector2(0, 6)]), ink)
	page.draw_colored_polygon(PackedVector2Array([Vector2(-10, -17), Vector2(-10, 6), Vector2(-27, 6)]), ink)
	page.draw_polyline(PackedVector2Array([Vector2(-32, 12), Vector2(-22, 23), Vector2(19, 23), Vector2(32, 12), Vector2(-32, 12)]), ink, 3, true)
	for x: int in [-17, 0, 17]:
		page.draw_arc(Vector2(x, 25), 9, 0, PI, 12, ink, 2, true)
	page.draw_line(Vector2(20, -31), Vector2(20, -15), ink, 3, true)
	page.draw_line(Vector2(13, -23), Vector2(27, -23), ink, 3, true)


static func breakfast(page: Control, center: Vector2, size: float, progress: float) -> void:
	page.draw_set_transform(center, -0.07, Vector2.ONE * size)
	var well := Color(INDIGO, progress)
	page.draw_polyline(PackedVector2Array([Vector2(-88, -16), Vector2(-59, -38), Vector2(-30, -16), Vector2(-88, -16)]), well, 3, true)
	for x: int in [-78, -40]:
		page.draw_line(Vector2(x, -15), Vector2(x, 17), well, 3.2, true)
	page.draw_rect(Rect2(-82, 12, 46, 20), well, false, 2.5, true)
	page.draw_line(Vector2(-60, -16), Vector2(-60, 1), well, 1.8, true)
	page.draw_rect(Rect2(-65, 0, 11, 8), well)
	page.draw_dashed_line(Vector2(-35, 31), Vector2(7, 20), Color(RUST, progress), 2.2, 5)
	for x: int in [24, 67]:
		var center_bun := Vector2(x, 4 if x == 24 else -6)
		page.draw_circle(center_bun, 21, Color(RUST, progress), true, -1, true)
		page.draw_circle(center_bun, 18, Color(CRUST, progress), true, -1, true)
		for dx: int in [-5, 4]:
			page.draw_line(center_bun + Vector2(dx - 4, 4), center_bun + Vector2(dx + 3, -7), Color(FLOUR, progress), 3, true)
	page.draw_set_transform(Vector2.ZERO)
