class_name Starfall
extends RefCounted

const NIGHT := preload("res://assets/sprites/ui/windbell_night.png")
const PAPER := preload("res://assets/sprites/ui/bindery_paper.png")
const ORIGIN := Vector2(510, 214)
const ENDS := [Vector2(928, 604), Vector2(-75, 442), Vector2(-60, 98), Vector2(668, -70), Vector2(1170, 38), Vector2(1190, 403)]
const IMPACT := 1.62
const WRITING := 2.14
const READY := 3.42
const INK := Color("452523")
const GOLD := Color("ffe899")
const Beat = GameConstants.Memory

var _canvas: Control
var _night: Rect2
var _time: float


func paint(canvas: Control, beat: int, age: float, time: float) -> void:
	_canvas = canvas
	_time = time
	_night = Rect2(Vector2.ZERO, canvas.size)
	_canvas.draw_set_transform(Vector2.ZERO)
	_canvas.draw_texture_rect(NIGHT, _night, false)
	_dust(beat > Beat.STARS or age >= IMPACT)
	if beat == Beat.STARS and age < WRITING:
		_rain(age)
	if beat > Beat.STARS or age >= WRITING:
		var reveal: float = clampf((age - WRITING) / 0.88, 0, 1) if beat == Beat.STARS else 1.0
		_inscription(Vector2(207, 253), 74, GOLD, reveal, true)
	if beat == Beat.COPY:
		var pulse: float = 0.5 + sin(age * 4.1) * 0.5
		_canvas.draw_arc(Vector2(345, 252), 16 + 4 * pulse, -0.6, PI * 1.72, 42, Color("ffe6a2", 0.53 + pulse * 0.4), 2.1, true)
	elif beat >= Beat.BUNS:
		_menu(beat == Beat.TEAR, age)


func _dust(lit: bool) -> void:
	for i: int in 42:
		var at := Vector2(40 + i * 101 % 980, 20 + i * 267 % 410)
		var pulse: float = 0.5 + 0.5 * sin(i + _time * (1.4 + 0.05 * (i % 8)))
		_canvas.draw_circle(at, 0.55 + pulse, Color("ffffee", pulse * 0.87))
	if not lit:
		return
	for i: int in 6:
		_canvas.draw_circle(ENDS[0], 5 + 8 * i, Color("72ffcd", 0.034 + 0.025 * sin(_time * 3)))


func _rain(age: float) -> void:
	var flare: float = 1.0 - smoothstep(0.16, 0.75, age)
	if flare > 0:
		_flare(ORIGIN, 20 + 63 * flare, Color("dafff7"), flare)
	for i: int in ENDS.size():
		var reach: float = IMPACT if i == 0 else 1.55 + i * 0.05
		var travel: float = clampf((age - 0.23) / (reach - 0.23), 0, 1)
		var power: float = 1.0 - smoothstep(reach, reach + 0.19, age)
		if travel > 0.002 and power > 0:
			_meteor(i, travel, power)
	var shock: float = (age - IMPACT) / (WRITING - IMPACT)
	if shock >= 0.0:
		var place: Vector2 = ENDS[0]
		_canvas.draw_rect(_night, Color("bffff4", (1.0 - shock) ** 3 * 0.49))
		_canvas.draw_arc(place, 15 + 430 * shock, 0, TAU, 80, Color("f2ffdd", 0.78 * (1 - shock)), 2.8, true)
		_flare(place, 109 * (1 - shock), Color("8affdd"), 1.0 - shock)
		for i: int in 23:
			var speed := Vector2(-453 + i * 79 % 728, -192 - i * 117 % 298)
			var at: Vector2 = place + speed * shock + Vector2(0, shock * shock * 518)
			_canvas.draw_line(at, at + speed * 0.024, Color("ffc292", 1 - shock), 3 + i % 7, true)


func _meteor(index: int, travel: float, power: float) -> void:
	var end: Vector2 = ENDS[index]
	var arc: Vector2 = (ORIGIN + end) * 0.5 + Vector2(0, -95 - 13 * index)
	var tone: Color = ChronicleArt.SEALS[index]
	var extent: float = 1.35 if index == 0 else 0.82
	var tip: Vector2 = ORIGIN.bezier_interpolate(arc, arc, end, travel)
	var path := PackedVector2Array()
	var halo := PackedColorArray()
	var spark := PackedColorArray()
	for j: int in 25:
		var k: float = maxf(0, travel - 0.023 * j)
		var fade: float = (1 - j / 24.0) * power
		path.append(ORIGIN.bezier_interpolate(arc, arc, end, k))
		halo.append(Color(tone, 0.45 * fade * fade))
		spark.append(Color(Color.WHITE, fade))
		if k <= 0:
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


func _inscription(start: Vector2, pixels: int, tint: Color, reveal: float, sky: bool) -> void:
	var letters: String = DataManager.journey.inscription
	var font: Font = _canvas.get_theme_font("font", "InkTitle")
	var at: Vector2 = start
	for i: int in letters.length():
		var alpha: float = clampf(reveal * letters.length() - i, 0, 1)
		if alpha <= 0:
			break
		var glyph: String = letters[i]
		if sky:
			_canvas.draw_string_outline(font, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 9, Color("233152", alpha * 0.94))
		_canvas.draw_string(font, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color(tint, alpha))
		at.x += pixels
	if reveal * letters.length() <= 1:
		return
	var corner := Rect2(start + Vector2(pixels * 1.77, -pixels * 0.11), Vector2.ONE * pixels * 0.27)
	if sky:
		var ratio: Vector2 = NIGHT.get_size() / _night.size
		_canvas.draw_texture_rect_region(NIGHT, corner, Rect2(corner.position * ratio, corner.size * ratio))
	else:
		_canvas.draw_rect(corner, Color("fae6bf"))


func _menu(torn: bool, age: float) -> void:
	var distance: float = smoothstep(0, 0.48, age) * 58 if torn else 0.0
	var paper_size: Vector2 = PAPER.get_size()
	var middle := Vector2(paper_size.x * 0.5, 0)
	var half := Vector2(middle.x, paper_size.y)
	_canvas.draw_texture_rect_region(PAPER, Rect2(164 - distance, 332, 356, 195), Rect2(Vector2.ZERO, half))
	_canvas.draw_texture_rect_region(PAPER, Rect2(520 + distance, 332, 372, 195), Rect2(middle, half))
	_inscription(Vector2(550 + distance, 410), 34, INK, 1.0 if torn else smoothstep(0, 0.55, age), false)
	_canvas.draw_set_transform(Vector2(-distance, 0))
	_canvas.draw_dashed_line(Vector2(520, 335), Vector2(520, 523), INK, 2, 6)
	_canvas.draw_polyline(PackedVector2Array([Vector2(226, 484), Vector2(226, 401), Vector2(310, 401), Vector2(310, 360)]), INK, 9)
	_canvas.draw_polyline(PackedVector2Array([Vector2(266, 484), Vector2(266, 440), Vector2(350, 440), Vector2(350, 360)]), INK, 4)
	_canvas.draw_dashed_line(Vector2(246, 484), Vector2(246, 420), INK, 2, 6)
	_canvas.draw_dashed_line(Vector2(246, 420), Vector2(330, 420), INK, 2, 6)
	_canvas.draw_dashed_line(Vector2(330, 420), Vector2(330, 352), INK, 2, 6)
	_canvas.draw_arc(Vector2(333, 434), 23, 0, TAU, 24, Color("aa4328"), 3)
	_canvas.draw_dashed_line(Vector2(355, 440), Vector2(455, 465), Color("aa4328"), 3, 7)
	_canvas.draw_set_transform(Vector2.ZERO)
	Postmark.breakfast(_canvas, Vector2(712 + distance, 459), 0.85, 1.0 if torn else smoothstep(0.32, 0.75, age))
