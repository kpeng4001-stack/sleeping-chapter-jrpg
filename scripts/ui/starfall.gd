class_name Starfall
extends RefCounted

const NIGHT := preload("res://assets/sprites/ui/windbell_night.png")
const SEALS := [Color("85ffb9"), Color("ff8561"), Color("b2deff"), Color("c7ed63"), Color("46fde7"), Color("ffce62")]
const ORIGIN := Vector2(510, 214)
const ENDS := [Vector2(928, 604), Vector2(-75, 442), Vector2(-60, 98), Vector2(668, -70), Vector2(1170, 38), Vector2(1190, 403)]
const IMPACT := 1.48
const READY := 2.15
const GOLD := Color("ffe899")
const CHIP_CENTER := Vector2(345, 252)

var _canvas: Control
var _night: Rect2
var _time: float


func paint_flash(canvas: Control, age: float, time: float) -> void:
	_canvas = canvas
	_time = time
	_night = Rect2(Vector2.ZERO, canvas.size)
	_canvas.draw_set_transform(Vector2.ZERO)
	_canvas.draw_texture_rect(NIGHT, _night, false)
	var opening_tear: float = 1.0 - smoothstep(0.0, 0.42, age)
	if opening_tear > 0.0:
		_canvas.draw_rect(_night, Color("cafff4", opening_tear * 0.72))
	_dust(age >= IMPACT)
	if age < READY:
		_rain(age)


func paint_window_sky(canvas: Control, rect: Rect2, time: float, traced: bool, pulse_chip: bool) -> void:
	_canvas = canvas
	_time = time
	_night = rect
	_canvas.draw_set_transform(Vector2.ZERO)
	_canvas.draw_texture_rect(NIGHT, _night, false, Color("d4e2ef"))
	for i: int in 36:
		var rx: float = rect.position.x + fposmod(i * 101.0, rect.size.x)
		var ry: float = rect.position.y + fposmod(i * 267.0, rect.size.y * 0.56)
		var pulse: float = 0.5 + 0.5 * sin(i + _time * (1.3 + 0.05 * (i % 7)))
		_canvas.draw_circle(Vector2(rx, ry), 0.7 + pulse * 0.9, Color("fffbe0", pulse * 0.78))
	var glow_at: Vector2 = rect.position + Vector2(rect.size.x * 0.84, rect.size.y * 0.67)
	for i: int in 6:
		_canvas.draw_circle(glow_at, 6.0 + 9.0 * i, Color("72ffcd", 0.042 + 0.024 * sin(_time * 3.1)))
	var px: int = int(roundf(rect.size.x * 0.068))
	var start := rect.position + Vector2(rect.size.x * 0.16, rect.size.y * 0.34)
	var fade: float = 0.78 if traced else (0.86 + 0.08 * sin(_time * 2.2))
	draw_inscription(canvas, start, px, Color(GOLD, fade), 1.0, true, rect)
	if pulse_chip:
		var chip_at: Vector2 = start + Vector2(px * 1.88, -px * 0.02)
		var beat: float = 0.5 + 0.5 * sin(_time * 4.4)
		var tint: Color = Color("8fffd6", 0.82) if traced else Color("ffe6a2", 0.58 + beat * 0.38)
		_canvas.draw_arc(chip_at, px * 0.25 + 4.0 * beat, -0.5, PI * 1.72, 42, tint, 2.4, true)


func draw_inscription(canvas: Control, start: Vector2, pixels: int, tint: Color, reveal: float, sky: bool, night_rect: Rect2) -> void:
	var letters: String = DataManager.journey.inscription
	var font: Font = canvas.get_theme_font("font", "InkTitle")
	var at: Vector2 = start
	for i: int in letters.length():
		var alpha: float = clampf(reveal * letters.length() - i, 0.0, 1.0)
		if alpha <= 0.0:
			break
		var glyph: String = letters[i]
		if sky:
			canvas.draw_string_outline(font, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 8, Color("233152", alpha * tint.a * 0.94))
		canvas.draw_string(font, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color(tint, alpha * tint.a))
		at.x += pixels
	if reveal * letters.length() <= 1.0:
		return
	var corner := Rect2(start + Vector2(pixels * 1.77, -pixels * 0.11), Vector2.ONE * pixels * 0.27)
	if sky:
		var ratio: Vector2 = NIGHT.get_size() / night_rect.size
		var src := Rect2((corner.position - night_rect.position) * ratio, corner.size * ratio)
		canvas.draw_texture_rect_region(NIGHT, corner, src, Color("d4e2ef"))
	else:
		canvas.draw_rect(corner, Color("fae6bf"))


func _dust(lit: bool) -> void:
	for i: int in 42:
		var at := Vector2(40 + i * 101 % 980, 20 + i * 267 % 410)
		var pulse: float = 0.5 + 0.5 * sin(i + _time * (1.4 + 0.05 * (i % 8)))
		_canvas.draw_circle(at, 0.55 + pulse, Color("ffffee", pulse * 0.87))
	if not lit:
		return
	for i: int in 6:
		_canvas.draw_circle(ENDS[0], 5 + 8 * i, Color("72ffcd", 0.038 + 0.025 * sin(_time * 3)))


func _rain(age: float) -> void:
	var flare: float = 1.0 - smoothstep(0.14, 0.68, age)
	if flare > 0.0:
		_flare(ORIGIN, 20 + 63 * flare, Color("dafff7"), flare)
	for i: int in ENDS.size():
		var reach: float = IMPACT if i == 0 else 1.42 + i * 0.05
		var travel: float = clampf((age - 0.18) / (reach - 0.18), 0.0, 1.0)
		var power: float = 1.0 - smoothstep(reach, reach + 0.2, age)
		if travel > 0.002 and power > 0.0:
			_meteor(i, travel, power)
	var shock: float = clampf((age - IMPACT) / (READY - IMPACT), 0.0, 1.0)
	if age >= IMPACT:
		var place: Vector2 = ENDS[0]
		_canvas.draw_rect(_night, Color("bffff4", (1.0 - shock) ** 3 * 0.52))
		_canvas.draw_arc(place, 15 + 430 * shock, 0.0, TAU, 80, Color("f2ffdd", 0.78 * (1.0 - shock)), 2.8, true)
		_flare(place, 109 * (1.0 - shock), Color("8affdd"), 1.0 - shock)
		for i: int in 23:
			var speed := Vector2(-453 + i * 79 % 728, -192 - i * 117 % 298)
			var at: Vector2 = place + speed * shock + Vector2(0, shock * shock * 518)
			_canvas.draw_line(at, at + speed * 0.024, Color("ffc292", 1.0 - shock), 3 + i % 7, true)


func _meteor(index: int, travel: float, power: float) -> void:
	var end: Vector2 = ENDS[index]
	var arc: Vector2 = (ORIGIN + end) * 0.5 + Vector2(0, -95 - 13 * index)
	var tone: Color = SEALS[index]
	var extent: float = 1.35 if index == 0 else 0.82
	var tip: Vector2 = ORIGIN.bezier_interpolate(arc, arc, end, travel)
	var path := PackedVector2Array()
	var halo := PackedColorArray()
	var spark := PackedColorArray()
	for j: int in 25:
		var k: float = maxf(0.0, travel - 0.023 * j)
		var fade: float = (1.0 - j / 24.0) * power
		path.append(ORIGIN.bezier_interpolate(arc, arc, end, k))
		halo.append(Color(tone, 0.45 * fade * fade))
		spark.append(Color(Color.WHITE, fade))
		if k <= 0.0:
			break
	_canvas.draw_polyline_colors(path, halo, 12 * extent, true)
	_canvas.draw_polyline_colors(path, spark, 2.8 * extent, true)
	_flare(tip, 13 * extent, tone, power)


func _flare(at: Vector2, radius: float, color: Color, power: float) -> void:
	for i: int in 6:
		_canvas.draw_circle(at, radius * (2.4 - i * 0.36), Color(color, 0.13 * power))
	_canvas.draw_circle(at, radius * 0.42, Color(Color.WHITE, power))
	for i: int in 4:
		var ray := Vector2.RIGHT.rotated(i * PI * 0.5 + 0.14)
		_canvas.draw_line(at, at + ray * 2 * radius, Color(color, power), 2, true)
