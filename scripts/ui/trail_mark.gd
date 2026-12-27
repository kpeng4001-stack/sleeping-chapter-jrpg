class_name TrailMark
extends RefCounted

const INK := Color("39202a")
const GOLD := Color("fdce64")
const WARM := Color("fff4c8")


static func paint(canvas: Control, tip: Vector2, key: String, seconds: float, direction: Vector2 = Vector2.DOWN) -> void:
	var pulse: float = 0.5 + 0.5 * sin(seconds * 4.2)
	var arrow: Vector2 = tip - direction * (3 + pulse * 6)
	var cross: Vector2 = direction.orthogonal()
	var center: Vector2 = arrow - direction * 37
	canvas.draw_circle(center, 28 + 4 * pulse, Color(GOLD, 0.14))
	canvas.draw_colored_polygon(PackedVector2Array([arrow, arrow - direction * 26 + cross * 17, arrow - direction * 26 - cross * 17]), INK)
	canvas.draw_colored_polygon(PackedVector2Array([arrow - direction * 5, arrow - direction * 24 + cross * 13, arrow - direction * 24 - cross * 13]), GOLD)
	canvas.draw_circle(center, 25, INK, true, -1, true)
	canvas.draw_circle(center, 22, GOLD, true, -1, true)
	canvas.draw_circle(center, 19, Color("7e331e"), true, -1, true)
	var font: Font = canvas.get_theme_font("font", &"OpeningEntry")
	canvas.draw_string(font, center + Vector2(-21, 9), key, HORIZONTAL_ALIGNMENT_CENTER, 42, 24, WARM)
