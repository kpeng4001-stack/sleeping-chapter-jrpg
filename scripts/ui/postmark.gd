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
