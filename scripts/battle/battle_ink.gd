class_name BattleInk
extends Node2D

const LIGHT: Texture2D = preload("res://assets/sprites/effects/light_radial_soft.png")
const THEME: Theme = preload("res://assets/themes/jrpg_theme.tres")
const GOLD: Color = Color("ffd45b")
const CORE: Color = Color("fffada")
const BRASS: Color = Color("9d4017")

var rush_from: Vector2 = Vector2.ZERO
var _source: Vector2
var _point: Vector2
var _hit: Dictionary
var _weapon: String
var _boost: int
var _guard: bool
var _index: int
var _at: float
var _age: float
var _color: Color
var _wind: bool
var _element: String
var _flight: float


func prepare(origin: Vector2, target: Vector2, effect: Dictionary, weapon: String, element: String, boost: int, guard: bool, index: int, at: float, flight: float = 0.068) -> void:
	_source = origin
	_point = target
	_hit = effect
	_weapon = weapon
	_boost = boost
	_guard = guard
	_index = index
	_at = at
	_element = element
	_flight = flight
	_wind = element == "wind"
	_color = Color("8fffba") if _wind else (Color("ff7328") if element == "fire" else GOLD)
	match element:
		"ice":
			_color = Color("b0f7ff")
		"leaf":
			_color = Color("b4f45c")
		"light":
			_color = Color("fff7bd")
		"lightning":
			_color = Color("c5baff")
		"dark":
			_color = Color("df95fc")
	sample(0)


func sample(time: float) -> void:
	_age = time - _at
	visible = _age >= -0.13 and _age < 0.48
	if visible:
		queue_redraw()


func _draw() -> void:
	if _guard:
		_ward()
	if _hit.has("revealed"):
		_survey()
	elif _hit.has("damage"):
		if _weapon == "bow":
			_arrow()
		elif _weapon == "staff":
			_spell()
		elif _weapon in ["sword", "dagger"]:
			_cut()
		elif _weapon == "axe" or _wind:
			_sweep()
		elif _weapon == "shield":
			_bash()
		if _age >= 0:
			_impact()
			if _hit["break"]:
				_break()
	elif not _guard:
		_support()


func _glow(at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(LIGHT, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, color)


func _ray(start: Vector2, end: Vector2, width: float, color: Color) -> void:
	if width < 0.5 or start.distance_squared_to(end) < 1.0:
		return
	var normal: Vector2 = start.direction_to(end).orthogonal() * width
	var mid: Vector2 = start.lerp(end, 0.26)
	draw_colored_polygon(PackedVector2Array([start, mid + normal, end, mid - normal]), color)


func _arrow() -> void:
	var t: float = clampf((_age + _flight) / _flight, 0, 1)
	var alpha: float = 1 - smoothstep(0, 0.092, _age)
	if _boost and t < 1:
		_glow(_source + Vector2(46, -19), 42 + 14 * _boost, Color(GOLD, sin(PI * t) * 0.7))
	if alpha <= 0 or is_zero_approx(t):
		return
	var side: float = -1.0 if _index % 2 == 0 else 1.0
	var start: Vector2 = _source + Vector2(57, -14 + side * 7)
	var direction: Vector2 = start.direction_to(_point)
	var normal: Vector2 = direction.orthogonal()
	var head: Vector2 = start.lerp(_point, t) + normal * sin(t * PI) * side * (22 if _wind else 8)
	var tail: Vector2 = start.lerp(head, 0.15 + 0.75 * smoothstep(0, 0.105, _age))
	_ray(head, tail, (7 + _boost) * alpha, Color(_color, 0.56 * alpha))
	_ray(head + direction * 13, tail, 2.1, Color(CORE, alpha))
	_ray(head - direction * 13, head + direction * 21, 5, Color(CORE, alpha))
	if _wind:
		for signum: float in [-1.0, 1.0]:
			var curve: PackedVector2Array = []
			for i: int in 14:
				var u: float = i / 13.0
				curve.append(head.lerp(tail, u) + normal * sin(u * TAU + t * PI) * signum * 13)
			draw_polyline(curve, Color(_color, alpha * 0.82), 2.6, true)


func _cut() -> void:
	var short: bool = _weapon == "dagger"
	var u: float = clampf((_age + 0.05) / (0.145 if short else 0.23), 0, 1)
	if u <= 0 or u >= 1:
		return
	var angle: float = -0.8 if short else 0.31
	if _index % 2 == 1:
		angle = -angle
	var axis: Vector2 = _source.direction_to(_point).rotated(angle)
	var length: float = 87 if short else 133
	var alpha: float = sin(PI * u)
	var curve: PackedVector2Array = []
	var colors: PackedColorArray = []
	for i: int in 25:
		var offset: float = float(i) / 24
		var f: float = clampf(u * 3.6 - offset, 0, 1)
		var a: Vector2 = _point + axis * length * (offset * 2 - 1)
		curve.append(a + axis.orthogonal() * sin(PI * offset) * (6 if short else 40))
		colors.append(Color(_color, alpha * f * sin(PI * offset)))
	draw_polyline_colors(curve, colors, 7 if short else 15, true)
	for i: int in colors.size():
		colors[i] = Color(CORE, colors[i].a)
	draw_polyline_colors(curve, colors, 3, true)


func _spell() -> void:
	var t: float = clampf((_age + 0.105) / 0.105, 0, 1)
	var alpha: float = 1 - smoothstep(0, 0.095, _age)
	if t <= 0 or alpha <= 0:
		return
	var wand: Vector2 = _source + Vector2(67, -19)
	var head: Vector2 = wand.lerp(_point, t)
	if _element == "leaf":
		head.y -= sin(t * PI) * 67
		for i: int in 5:
			var turn: Vector2 = Vector2.from_angle(t * 4 + i * TAU / 5)
			_ray(head + turn * 25, head + turn.orthogonal() * 14, 5, Color(_color, alpha))
	else:
		for i: int in 4:
			var tip: Vector2 = Vector2.from_angle(i * PI / 2 + t)
			_ray(head, head + tip * 38, 6, Color(_color, alpha))
		_ray(head, head.lerp(wand, 0.55), 4, Color(CORE, alpha))
	_glow(head, 50, Color(_color, alpha))


func _sweep() -> void:
	var t: float = clampf((_age + 0.108) / 0.27, 0, 1)
	if t <= 0 or t >= 1:
		return
	var from: Vector2 = _source.lerp(_point, 0.13)
	var path: PackedVector2Array = []
	var colors: PackedColorArray = []
	for i: int in 22:
		var u: float = i / 21.0
		var p: Vector2 = from.lerp(_point, u * minf(1.24, t * 2.5))
		p.y += sin(PI * u) * 38 * (-1 if _index % 2 else 1)
		path.append(p)
		colors.append(Color(_color, sin(PI * u) * sin(PI * t)))
	draw_polyline_colors(path, colors, 11 * sin(PI * t), true)
	draw_polyline(path, Color(CORE, sin(PI * t)), 2.4, true)


func _rush() -> void:
	var start: Vector2 = rush_from + Vector2(-18, 72)
	var end: Vector2 = _source + Vector2(0, 72)
	for i: int in 9:
		var t: float = clampf((_age + 0.11 - i * 0.011) / 0.17, 0, 1)
		if t <= 0 or t >= 1:
			continue
		var p: Vector2 = start.lerp(end, smoothstep(0, 1, i / 9.0))
		p.y -= sin(t * PI) * (5 + i % 3 * 8)
		var alpha: float = sin(t * PI)
		_ray(p, p - Vector2(42 + 31 * t, -8), 5 * alpha, Color(_color, alpha * 0.8))
		_ray(p, p - Vector2(28, -3), 2 * alpha, Color(CORE, alpha))


func _bash() -> void:
	if not rush_from.is_zero_approx():
		_rush()
	var t: float = clampf((_age + 0.038) / 0.194, 0, 1)
	if t <= 0 or t >= 1:
		return
	var v: Vector2 = _source.direction_to(_point)
	var center: Vector2 = _source.lerp(_point, minf(t * 5, 1)) - v * 66
	var power: float = sin(t * PI)
	if _age >= 0:
		for i: int in 7:
			var grit: Vector2 = _source + Vector2(38, 71)
			grit -= v * t * (61 + i * 21)
			grit.y -= sin(t * PI) * (10 + i % 3 * 9)
			_ray(grit, grit + v * (12 + i * 4), power * 4, Color(GOLD, power))
	for i: int in 3:
		var r: float = 62 + 11 * i + t * 20
		var angle: float = v.angle()
		draw_arc(center, r, angle - 1.04, angle + 1.04, 28, Color(_color, power * 0.84), 10 - i * 3, true)
	draw_arc(center, 71 + t * 20, v.angle() - 0.88, v.angle() + 0.88, 24, Color(CORE, power), 4.0, true)


static func glint(canvas: CanvasItem, center: Vector2, radius: float, angle: float, alpha: float) -> void:
	if radius < 1.0 or alpha <= 0:
		return
	var points := PackedVector2Array()
	for i: int in 8:
		var length: float = 0.15 if i % 2 else (1.0 if i % 4 == 0 else 0.62)
		points.append(center + Vector2.from_angle(angle + i * PI / 4) * radius * length)
	for color: Color in [GOLD, CORE]:
		canvas.draw_colored_polygon(points, Color(color, alpha))
		for i: int in points.size():
			points[i] = center.lerp(points[i], 0.64)


func _critical_flash() -> float:
	return 1.0 - smoothstep(0.025, 0.17, _age) if _age >= 0 and _hit.get("critical", false) else 0.0


func _impact_center() -> Vector2:
	if _guard:
		return _ward_center() + Vector2(23, 0)
	return _point + Vector2(-20 if _point.x > _source.x else 24, 0)


func _impact() -> void:
	var t: float = clampf(_age / 0.26, 0, 1)
	if t >= 1:
		return
	var force: float = (1.16 if _hit.weak else 0.88) + _boost * 0.1 + (0.3 if _hit.critical else 0.0)
	var alpha: float = 1 - t
	var center: Vector2 = _impact_center()
	_glow(center, 108 * force, Color(_color, 0.84 * alpha * alpha))
	var spark: float = 1 - smoothstep(0.015, 0.128, _age)
	for i: int in 12:
		var direction: Vector2 = Vector2.from_angle(i * TAU / 12 + 0.35 + _index)
		var reach: float = force * (102 if i % 3 == 0 else 52 + i % 4 * 8)
		if spark > 0:
			var length: float = reach * spark * (1.18 if i % 3 == 0 else 0.47)
			_ray(center, center + direction * length, 7 * spark, Color(_color, spark))
			_ray(center, center + direction * length * 0.85, 3.5 * spark, Color(CORE, spark))
		var p: Vector2 = center + direction * reach * (0.32 + t) + Vector2.DOWN * t * t * 32
		_ray(p, p + direction * (15 + i % 4 * 7) * alpha, 3 * alpha, Color(_color if i % 2 else CORE, alpha))
	var flash: float = _critical_flash()
	if flash > 0:
		var tilt: float = -0.62 if _point.x > _source.x else 0.62
		glint(self, center, 94 * force * flash, tilt, flash)
		for side: float in [-1.0, 1.0]:
			var tip: Vector2 = center + Vector2.from_angle(tilt) * side * (65 + t * 90)
			glint(self, tip, 19 * flash, -PI * 0.5, flash)
	if _hit.weak:
		draw_arc(center, (28 + 46 * (1 - alpha * alpha)) * force, 0, TAU, 44, Color(GOLD, alpha), 3 * alpha, true)
	_elemental_burst(center, t, alpha, force)


func _elemental_burst(center: Vector2, t: float, alpha: float, force: float) -> void:
	match _element:
		"ice":
			var radius: float = (26.0 + 52.0 * (1.0 - alpha * alpha)) * force
			for i: int in 6:
				var axis: Vector2 = Vector2.from_angle(i * TAU / 6.0 + 0.25)
				var tip: Vector2 = center + axis * radius
				var side: Vector2 = axis.orthogonal() * (7.0 * alpha)
				draw_colored_polygon(PackedVector2Array([center + axis * (radius * 0.35), center + axis * (radius * 0.68) + side, tip, center + axis * (radius * 0.68) - side]), Color("c8fbff", alpha * 0.85))
				draw_line(center + axis * (radius * 0.35), tip, Color(CORE, alpha * 0.9), 1.8, true)
		"lightning":
			if t < 0.72:
				var bolt_alpha: float = (1.0 - t / 0.72)
				var zigzag := PackedVector2Array([
					center + Vector2(-24.0, -96.0 * force),
					center + Vector2(12.0, -52.0 * force),
					center + Vector2(-14.0, -18.0 * force),
					center + Vector2(8.0, 14.0 * force),
				])
				draw_polyline(zigzag, Color("b9a8ff", bolt_alpha * 0.85), 6.5 * bolt_alpha, true)
				draw_polyline(zigzag, Color(CORE, bolt_alpha), 2.4 * bolt_alpha, true)
		"fire":
			var ring: float = (20.0 + 44.0 * t) * force
			draw_arc(center, ring, 0.0, TAU, 36, Color("ff6424", alpha * 0.72), 4.5 * alpha, true)
			for i: int in 6:
				var angle: float = i * TAU / 6.0 + t * 2.2
				var ember: Vector2 = center + Vector2(cos(angle) * ring * 0.9, sin(angle) * ring * 0.5 - t * 48.0)
				_ray(ember, ember + Vector2(0.0, -14.0 * alpha), 3.6 * alpha, Color("ffd26a", alpha))
		"dark":
			var arc_r: float = (34.0 + 38.0 * t) * force
			draw_arc(center + Vector2(-8.0, 0.0), arc_r, -1.1, 1.1, 24, Color("c45cff", alpha * 0.85), 5.5 * alpha, true)
			draw_arc(center + Vector2(8.0, 0.0), arc_r, PI - 1.1, PI + 1.1, 24, Color("5a1e7a", alpha * 0.9), 4.5 * alpha, true)
		"wind":
			var swirl: float = (24.0 + 50.0 * t) * force
			var spin: float = t * 5.2
			draw_arc(center, swirl, spin, spin + 2.3, 24, Color("8fffba", alpha * 0.82), 3.6 * alpha, true)
			draw_arc(center, swirl * 0.72, spin + PI, spin + PI + 2.1, 20, Color(CORE, alpha * 0.75), 2.2 * alpha, true)
		"leaf":
			for i: int in 5:
				var theta: float = i * TAU / 5.0 + t * 2.8
				var p: Vector2 = center + Vector2.from_angle(theta) * (24.0 + 42.0 * t) * force
				var blade: Vector2 = Vector2.from_angle(theta + 0.6) * (12.0 * alpha)
				var vein: Vector2 = blade.orthogonal() * 0.42
				draw_colored_polygon(PackedVector2Array([p - blade, p - vein, p + blade, p + vein]), Color("a8f058", alpha * 0.85))


func _break() -> void:
	var t: float = clampf(_age / 0.44, 0, 1)
	var fade: float = 1 - smoothstep(0.55, 1, t)
	if fade <= 0:
		return
	for i: int in 13:
		var angle: float = TAU * i / 13 + 0.18
		var direction: Vector2 = Vector2.from_angle(angle)
		var p: Vector2 = _point + direction * (36 + (46 + i % 3 * 18) * (1 - pow(1 - t, 3)))
		p.y += 125 * t * t - 52 * t
		var tip: Vector2 = direction.rotated(t * (6 if i % 2 else -5)) * (15 + i % 4) * fade
		if tip.length_squared() < 0.25:
			continue
		var wing: Vector2 = tip.orthogonal() * 0.42
		draw_colored_polygon(PackedVector2Array([p + tip, p - wing, p - tip * 0.7, p + wing]), Color(BRASS, fade))
		draw_colored_polygon(PackedVector2Array([p + tip, p - wing, p - tip * 0.7]), Color(GOLD, fade))
		draw_line(p + tip, p - wing, Color(CORE, fade), 1.7, true)
	var ring: float = 34.0 + 78.0 * (1.0 - pow(1.0 - t, 2.0))
	draw_arc(_point, ring, 0.0, TAU, 48, Color(GOLD, fade * 0.78), 4.0 * fade, true)
	draw_arc(_point, ring * 0.76, 0.0, TAU, 40, Color(CORE, fade * 0.56), 2.0 * fade, true)
	var scale_by: float = 1 + 0.48 * (1 - smoothstep(0, 0.24, t))
	draw_set_transform(_point + Vector2(0, 12 - t * 15), -0.105, Vector2.ONE * scale_by)
	_ray(Vector2(-87, 0), Vector2(96, 0), 23, Color("862413", fade))
	var font: Font = THEME.get_font("font", &"InkTitle")
	draw_string_outline(font, Vector2(-90, 10), "BREAK!", HORIZONTAL_ALIGNMENT_CENTER, 180, 31, 7, Color("471808", fade))
	draw_string(font, Vector2(-90, 10), "BREAK!", HORIZONTAL_ALIGNMENT_CENTER, 180, 31, Color(GOLD, fade))
	draw_set_transform(Vector2.ZERO)


func _ward_center() -> Vector2:
	var rise: float = 1.0 - smoothstep(-0.06, 0.07, _age)
	return _point + Vector2(66 - rise * 13, rise * 14)


func _ward() -> void:
	var t: float = clampf((_age + 0.06) / 0.4, 0, 1)
	if t <= 0 or t >= 1:
		return
	var alpha: float = smoothstep(0, 0.18, t) * (1 - smoothstep(0.55, 1, t))
	var center: Vector2 = _ward_center()
	_glow(center, 92, Color("81fff4", alpha * 0.48))
	var rim := PackedVector2Array([Vector2(0, -56), Vector2(35, -40), Vector2(31, 10), Vector2(21, 31), Vector2(0, 51), Vector2(-21, 31), Vector2(-31, 10), Vector2(-35, -40), Vector2(0, -56)])
	draw_set_transform(center, 0, Vector2(0.78 + 0.22 * alpha, 1))
	draw_colored_polygon(rim.slice(0, 8), Color("103047", alpha * 0.83))
	draw_polyline(rim, Color("532b1f", alpha), 8, true)
	draw_polyline(rim, Color(GOLD, alpha), 4, true)
	draw_line(rim[7], rim[0], Color(CORE, alpha), 2, true)
	var inner: PackedVector2Array = Transform2D.IDENTITY.scaled(Vector2.ONE * 0.82) * rim
	var hub := Vector2(0, -9)
	for i: int in 8:
		var shade: Color = Color("4edbd2") if i in [0, 3, 6, 7] else Color("126482")
		draw_colored_polygon(PackedVector2Array([hub, inner[i], inner[i + 1]]), Color(shade, alpha * (0.75 if i % 2 else 0.47)))
	draw_polyline(inner, Color("c2fff1", alpha), 1.5, true)
	draw_arc(hub, 15, 0, TAU, 32, Color(GOLD, alpha), 2.4, true)
	glint(self, hub, 28, -PI * 0.5, alpha)
	glint(self, rim[0].lerp(rim[1], smoothstep(0.1, 0.68, t)), 17 * sin(t * PI), 0, alpha)
	draw_set_transform(Vector2.ZERO)


func _support_color() -> Color:
	if _hit.has(GameConstants.HEAL_HP):
		return Color("83ffc0")
	if _hit.has(GameConstants.HEAL_SP):
		return Color("88deff")
	return GOLD


func _support() -> void:
	var t: float = clampf((_age + 0.08) / 0.52, 0, 1)
	if t <= 0 or t >= 1:
		return
	var alpha: float = sin(PI * t)
	var tint: Color = _support_color()
	var base := _point + Vector2(0, 72)
	_glow(_point, 108, Color(tint, alpha * 0.38))
	draw_set_transform(base, 0, Vector2(1, 0.24))
	var radius: float = 40 + 31 * smoothstep(0, 0.7, t)
	draw_circle(Vector2.ZERO, radius, Color(tint.darkened(0.48), alpha * 0.32))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 56, Color(tint, alpha), 4, true)
	for i: int in 3:
		var angle: float = TAU * (t + i / 3.0)
		draw_arc(Vector2.ZERO, radius - 8, angle, angle + 1.3, 18, Color(CORE, alpha), 5, true)
	draw_set_transform(Vector2.ZERO)
	for i: int in 8:
		var u: float = fposmod(t + i * 0.31, 1.0)
		var fade: float = alpha * sin(PI * u)
		var side: float = -1.0 if i % 2 else 1.0
		var p: Vector2 = base + Vector2(side * (53 + 14 * sin(u * TAU + i)), -u * 153)
		if not _hit.has(GameConstants.HEAL_HP):
			_ray(p - Vector2(0, 12), p + Vector2(0, 13), 5, Color(tint, fade))
			_ray(p - Vector2(0, 9), p + Vector2(0, 8), 2, Color(CORE, fade))
		elif i % 4 in [0, 3]:
			_glow(p, 22, Color(tint, fade * 0.8))
			for direction: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
				draw_line(p - direction * 9, p + direction * 9, Color("145549", fade), 7, true)
			for direction: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
				draw_line(p - direction * 8, p + direction * 8, Color("dbffb0", fade), 4, true)
		else:
			var leaf: Vector2 = Vector2.from_angle(u * PI + i) * 11
			var vein: Vector2 = leaf.orthogonal() * 0.43
			draw_colored_polygon(PackedVector2Array([p - leaf, p - vein, p + leaf, p + vein]), Color(tint, fade))
			draw_colored_polygon(PackedVector2Array([p - leaf, p + vein, p + leaf]), Color(CORE, fade))


func _survey() -> void:
	var t: float = clampf((_age + 0.11) / 0.52, 0, 1)
	if t <= 0 or t >= 1:
		return
	var alpha: float = sin(PI * t)
	var radius: float = 57 + 21 * pow(1 - t, 3)
	var turn: float = (1 - smoothstep(0, 0.56, t)) * 0.76
	draw_arc(_point, radius, 0, TAU, 72, Color("462c20", alpha), 6, true)
	draw_arc(_point, radius, 0, TAU, 72, Color(GOLD, alpha), 2.5, true)
	for i: int in 24:
		var angle: float = i * TAU / 24 + turn
		var direction: Vector2 = Vector2.from_angle(angle)
		var tip: Vector2 = _point + direction * radius
		if i % 6 == 0:
			_ray(tip - direction * 17, tip + direction * 19, 10, Color("4e2c15", alpha))
			_ray(tip - direction * 14, tip + direction * 16, 7, Color(GOLD, alpha))
			_ray(tip - direction * 10, tip + direction * 10, 3, Color(CORE, alpha))
		else:
			draw_line(tip, tip + direction * (8 if i % 3 == 0 else 4), Color(CORE, alpha), 2, true)
	var sweep: float = t * TAU - PI
	for angle: float in [sweep, sweep + PI]:
		draw_arc(_point, radius - 7, angle - 1.45, angle, 22, Color("83ffed", alpha), 3, true)
		var p: Vector2 = _point + Vector2.from_angle(angle) * (radius - 7)
		glint(self, p, 13, 0, alpha)
