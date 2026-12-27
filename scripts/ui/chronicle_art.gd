class_name ChronicleArt
extends RefCounted

const PALACE := preload("res://assets/sprites/ui/sol_palace.png")
const FLEET := preload("res://assets/sprites/ui/ice_fleet.png")
const TOWER := preload("res://assets/sprites/ui/star_chamber.png")
const REFUGE := preload("res://assets/sprites/ui/moving_south.png")
const POLE := Vector2(543, 284)
const DUSK := Color("09132a")
const HONEY := Color("ffcf68")
const ROUTES := [
	Vector2(0.193, 0.592), Vector2(0.178, 0.284), Vector2(0.568, 0.128),
	Vector2(0.804, 0.325), Vector2(0.849, 0.609), Vector2(0.445, 0.787)
]
const SEALS := [Color("85ffb9"), Color("ff8561"), Color("b2deff"), Color("c7ed63"), Color("46fde7"), Color("ffce62")]

var _canvas: Control
var _age: float


func paint(canvas: Control, shot: String, seconds: float, duration: float) -> void:
	_canvas = canvas
	_age = seconds
	var t: float = clampf(seconds / maxf(1, duration), 0, 1)
	_canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), DUSK)
	match shot:
		"wind", "flight", "course", "bridge":
			_atlas(shot, t)
		"peach":
			_plate(PALACE, 1.0 + 0.064 * t, Vector2(728, 383))
			_petals()
		"famine":
			_plate(FLEET, 1.084 - 0.084 * t, Vector2(747, 604))
			_drift(true)
		"instrument", "release":
			_astrolabe(shot == "release", t)
		"exodus":
			_plate(REFUGE, 1.0 + 0.061 * t, Vector2(425, 436))
			_drift(false)
	_gradient(0, 161, 0.58, 0)
	var foot: float = 1.0 if shot in ["wind", "flight"] else 0.91
	_gradient(502, 840, 0, foot)
	_gradient(840, 960, foot, 1)
	if shot == "bridge":
		_canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(DUSK, 0.78))
		_star(Vector2(540, 269), HONEY, 16, 1)
	if shot == "flight":
		_canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color("ebfffc", 0.8 * (1 - smoothstep(0, 0.6, seconds))))
	elif shot != "release":
		_canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(DUSK, 0.92 * (1 - smoothstep(0, 0.43, seconds))))


func _plate(texture: Texture2D, scale: float, focus: Vector2) -> void:
	var page := Rect2(focus * (1 - scale), _canvas.size * scale)
	_canvas.draw_texture_rect(texture, page, false)


func _gradient(top: float, bottom: float, a: float, b: float) -> void:
	var points := PackedVector2Array([Vector2(0, top), Vector2(1080, top), Vector2(1080, bottom), Vector2(0, bottom)])
	_canvas.draw_polygon(points, PackedColorArray([Color(DUSK, a), Color(DUSK, a), Color(DUSK, b), Color(DUSK, b)]))


func _star(at: Vector2, tint: Color, radius: float, power: float) -> void:
	for i: int in 4:
		_canvas.draw_circle(at, radius * (2.1 - i * 0.47), Color(tint, power * (0.06 + i * 0.05)))
	var points := PackedVector2Array()
	for i: int in 8:
		var ray: float = radius * (1.3 if i % 2 == 0 else 0.28)
		points.append(at + Vector2.RIGHT.rotated(i * PI * 0.25) * ray)
	_canvas.draw_colored_polygon(points, Color(tint, power))
	_canvas.draw_circle(at, radius * 0.29, Color(Color.WHITE, power))


func _atlas(shot: String, t: float) -> void:
	var extent := Vector2(1080, 865)
	var focus: Vector2 = extent * ROUTES[0]
	var scale: float = 1.0
	if shot == "course":
		scale += 0.75 * smoothstep(0.0, 1.0, t)
	elif shot == "bridge":
		scale = 1.75
	var goal := Vector2(338, 392)
	var target: Vector2 = focus.lerp(goal, (scale - 1) / 0.75)
	var paper := Rect2(Vector2(0, -4) + target - focus * scale, extent * scale)
	var shade := Color("7596b3") if shot == "flight" else Color("f2e2c9")
	_canvas.draw_texture_rect(TownGuide.WORLD, paper, false, shade)
	var hub := paper.position + paper.size * Vector2(0.495, 0.409)
	if shot in ["wind", "flight"]:
		for i: int in ROUTES.size():
			_route(hub, paper.position + paper.size * ROUTES[i], i, shot == "flight")
		_star(hub, HONEY, 17 + 4 * sin(4 * _age), 1)
	elif shot == "course":
		var mill := paper.position + paper.size * ROUTES[0]
		_star(mill, HONEY, 12 + 3 * sin(3 * _age), 1)
		var at: float = fposmod(_age, 1.6) / 1.6
		_canvas.draw_arc(mill, 14 + at * 75, 0, TAU, 52, Color(HONEY, 1 - at), 2, true)


func _route(hub: Vector2, land: Vector2, index: int, leaving: bool) -> void:
	var bend := (hub + land) * 0.5 + (land - hub).orthogonal() * 0.29
	var source: Vector2 = hub if leaving else land
	var destination: Vector2 = land if leaving else hub
	var t: float = smoothstep(0.08 + index * 0.09, 2.8 + index * 0.22, _age)
	var tip := source.bezier_interpolate(bend, bend, destination, t)
	var color: Color = SEALS[index] if leaving else HONEY
	if t > 0.02:
		var points := PackedVector2Array()
		for j: int in 33:
			points.append(source.bezier_interpolate(bend, bend, destination, t * j / 32.0))
		_canvas.draw_polyline(points, Color(DUSK, 0.5), 5, true)
		_canvas.draw_polyline(points, Color(color, 0.93), 2.2, true)
		for j: int in 4:
			var p: float = fposmod(_age * 0.47 + j * 0.25, 1.0) * t
			var drop := source.bezier_interpolate(bend, bend, destination, p)
			_canvas.draw_circle(drop, 2.2, Color.WHITE)
	_star(tip, color, 12, 0.98 if leaving else 1 - t * 0.86)


func _petals() -> void:
	for i: int in 47:
		var f: float = fposmod(_age * (0.067 + 0.012 * (i % 6)) + i * 0.304, 1.0)
		var at := Vector2(fposmod(i * 343.0 + 560 * f + 70 * sin(i + f * 9), 1150) - 20, f * 870 - 30)
		var stem := Vector2(3.2 + i % 6, 0).rotated(f * 17 + i)
		var side := stem.orthogonal() * (0.40 + 0.29 * sin(i + f * 23))
		var leaf := PackedVector2Array([at - stem, at + side, at + stem, at + stem * 0.6 - side, at - side])
		_canvas.draw_colored_polygon(leaf, Color("ffbdd1", 0.8 * sin(f * PI)))


func _drift(storm: bool) -> void:
	var count: int = 148 if storm else 53
	for i: int in count:
		var speed: float = (41 + i % 7 * 14) * (2.7 if storm else 0.66)
		var phase: float = _age * speed
		var x: float = fposmod(i * 457.0 - phase, 1112) - 16
		var y: float = fposmod(i * 149.0 + phase * 0.54 + 11 * sin(_age + i), 810)
		var at := Vector2(x, y)
		var alpha: float = 0.25 + i % 8 * 0.07
		if storm:
			_canvas.draw_line(at, at + Vector2(-speed, speed * 0.54) * 0.035, Color("daeaff", alpha), 1.2, true)
		else:
			_canvas.draw_circle(at, 0.87 + 0.45 * (i % 4), Color("ffefce", alpha))


func _astrolabe(ready: bool, t: float) -> void:
	_plate(TOWER, 1.0 if ready else 1.12 - 0.12 * t, POLE)
	var angle: float = 0.0 if ready else (1.0 - t) * 1.19
	angle += _age * 0.09 if ready else 0.0
	var pulse: float = 0.5 + 0.5 * sin(_age * 3.7)
	if ready:
		_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(DUSK, 0.36))
	for i: int in 6:
		var start: float = angle + i * TAU / 6
		var tint: Color = SEALS[i]
		var at := POLE + Vector2.RIGHT.rotated(start) * 202
		_canvas.draw_arc(POLE, 202, start - 0.63, start, 24, Color(tint, 0.9), 2.4, true)
		if ready:
			_canvas.draw_circle(at, 16, Color(DUSK, 0.85))
			_canvas.draw_arc(at, 16, 0, TAU, 24, tint, 1.5, true)
		_star(at, tint, 9 + 3 * pulse, 1)
	_star(POLE, Color("bffffc"), 22 + 17 * pulse, 0.96)
