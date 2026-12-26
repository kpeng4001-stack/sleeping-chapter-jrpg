class_name BattleWarning
extends Node2D

const EMBER: Color = Color("ec4c25")
const EDGE: Color = Color("ffe6a2")
const SHADE: Color = Color("651818")

var targets: Array[Vector2] = []
var _actor: Node2D
var _duration: float
var _time: float
var _wind: bool


func prepare(actor: Node2D, duration: float, wind: bool) -> void:
	_actor = actor
	_duration = duration
	_wind = wind


func sample(time: float) -> void:
	_time = time
	visible = time < _duration
	if visible:
		queue_redraw()


func _draw() -> void:
	var t: float = clampf(_time / _duration, 0, 1)
	var lock: float = smoothstep(0, 0.74, t)
	var pulse: float = sin(t * PI)
	for point: Vector2 in targets:
		_sigil(point, lock, pulse)
	var radius: float = _actor.get_rect().size.x * _actor.scale.x if _actor is Sprite2D else 0
	var hand: Vector2 = _actor.position + Vector2(-0.24, -0.18) * radius
	var tint: Color = Color("98ffce") if _wind else Color("ffad46")
	draw_set_transform(hand)
	for i: int in 7:
		var angle: float = TAU * i / 7 + t * 1.72
		var size: float = (1 - lock) * (42 + 10 * (i % 3)) + 10
		draw_arc(Vector2.ZERO, size, angle, angle + 0.52, 12, Color(tint, pulse), 3.2, true)
	var flare: float = 9 + 33 * sin(PI * lock)
	for i: int in 4:
		var ray: Vector2 = Vector2.from_angle(PI * i / 2 + 0.3)
		var edge: Vector2 = ray.orthogonal() * (3 + pulse * 4)
		draw_colored_polygon(PackedVector2Array([edge, ray * flare, -edge]), tint)
		draw_line(Vector2.ZERO, ray * flare * 0.85, EDGE, 2.3, true)


func _sigil(point: Vector2, lock: float, pulse: float) -> void:
	var radius: float = lerpf(86, 57, lock)
	draw_set_transform(point, 0, Vector2(1, 0.29))
	draw_circle(Vector2.ZERO, radius, Color(EMBER, 0.08 + pulse * 0.14))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 64, SHADE, 10, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 64, EMBER, 6, true)
	for i: int in 4:
		var angle: float = i * PI / 2 + lock * 1.18
		draw_arc(Vector2.ZERO, radius, angle, angle + 0.86, 16, EDGE, 3.2, true)
	draw_set_transform(point)
	for side: float in [-1.0, 1.0]:
		var tip: Vector2 = Vector2(side * (radius - 7), 0)
		var wing: Vector2 = tip + Vector2(side * 18, 0)
		var mark: PackedVector2Array = PackedVector2Array([wing + Vector2.UP * 11, tip, wing + Vector2.DOWN * 11])
		draw_polyline(mark, SHADE, 9, true)
		draw_polyline(mark, EDGE, 3.5, true)
