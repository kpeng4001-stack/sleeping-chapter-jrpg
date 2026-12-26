class_name CommandFeedback
extends Node2D

const GOLD: Color = Color("ffdb80")
const LIGHT: Color = Color("fff5cd")

var levels: int = 0
var _origin: Vector2
var _bounds: Rect2
var _focus_time: float = 1.0
var _charge_time: float = 1.0
var _committed: bool = false
var _decreasing: bool = false


func _ready() -> void:
	visibility_changed.connect(reset)
	reset()


func reset() -> void:
	levels = 0
	_focus_time = 1.0
	_charge_time = 1.0
	_committed = false
	set_process(false)
	queue_redraw()


func mark(row: Control, committed: bool = false) -> void:
	_bounds = Rect2(to_local(row.global_position), row.size)
	_committed = committed
	_focus_time = 0.0
	set_process(true)
	queue_redraw()


func charge(feet: Vector2, count: int, pulse: bool) -> void:
	_origin = to_local(feet)
	_decreasing = levels > count
	levels = count
	_charge_time = 0.0 if pulse else 1.0
	if pulse:
		set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_focus_time = minf(1, _focus_time + delta / (0.23 if _committed else 0.13))
	_charge_time = minf(1, _charge_time + delta / 0.25)
	if _focus_time >= 1 and _charge_time >= 1:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if _focus_time < 1:
		_draw_focus()
	if levels > 0 or _charge_time < 1:
		_draw_charge()


func _draw_focus() -> void:
	var t: float = 1 - pow(1.0 - _focus_time, 2.0)
	var alpha: float = sin(PI * _focus_time)
	var center: Vector2 = _bounds.get_center()
	var radius: float = _bounds.size.x / 2 - (52 if _committed else 26)
	var reach: float = radius * t if _committed else radius + 14 * (1.0 - t)
	for side: float in [-1.0, 1.0]:
		var tip: Vector2 = center + Vector2(side * reach, 0)
		var wing: Vector2 = Vector2(side * 8, 0)
		var up: Vector2 = Vector2(0, 8)
		draw_polyline(PackedVector2Array([tip - up + wing, tip, tip + up + wing]), Color(LIGHT, alpha), 2.8, true)
		for edge: float in [-1.0, 1.0]:
			var p: Vector2 = center + Vector2(0, edge * (_bounds.size.y / 2 - 5))
			draw_line(p, p + Vector2(side * radius * t, 0), Color(GOLD, alpha), 2, true)


func _draw_charge() -> void:
	draw_set_transform(_origin, 0, Vector2(1.0, 0.26))
	for i: int in levels:
		var radius: float = 44.0 + i * 10
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color("642808ac"), 8.0, true)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, GOLD, 4.4, true)
		for index: int in 4:
			var angle: float = index * PI / 2 + i * 0.4 + _charge_time * 0.72
			draw_arc(Vector2.ZERO, radius, angle, angle + 0.44, 10, LIGHT, 5.0, true)
	if _charge_time >= 1.0:
		return
	var t: float = 1 - pow(1 - _charge_time, 2)
	var wave: float = lerpf(76, 31, t) if _decreasing else lerpf(26, 82, t)
	var glow: Color = Color(LIGHT, 1.0 - _charge_time)
	draw_arc(Vector2.ZERO, wave, 0, TAU, 64, glow, 3.0, true)
	draw_set_transform(_origin)
	for i: int in 8 + levels * 3:
		var offset: Vector2 = Vector2.from_angle(TAU * i / (8 + levels * 3) + 0.34 * t) * wave * Vector2(1, 0.26)
		offset.y -= t * (18 + i % 4 * 13 + levels * 8)
		draw_line(offset, offset + Vector2(0, 6), glow, 2.5, true)
