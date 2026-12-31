class_name RailDescent
extends Node2D

const TRACKS := preload("res://assets/sprites/red_canyon/tracks.png")
const INK := Color("271923")
const BRASS := Color("d3823c")
const GOLD := Color("ffe397")
const IRON := Color("564553")
const EDGE := Color("ad8390")

@onready var _car := Node2D.new()
@onready var _points := Node2D.new()
@onready var _front := Node2D.new()
var _last_y: int
var _last_x: int


func board(config: Dictionary) -> void:
	_car.name = "railcar"
	_car.position = MapGeometry.vector(config.pos)
	add_child(_car)
	_car.draw.connect(_deck)
	for id: String in config.riders:
		var rider := get_node_or_null(id) as AnimatedSprite2D
		if rider != null:
			rider.reparent(_car)
	_car.add_child(_front)
	_front.draw.connect(_guard)
	_points.name = "points"
	_points.position = Vector2(214, 247)
	add_child(_points)
	_points.draw.connect(_switch)


func _process(_delta: float) -> void:
	if _last_y != roundi(_car.position.y):
		_last_y = roundi(_car.position.y)
		_front.queue_redraw()
	if _last_x != roundi(_points.position.x):
		_last_x = roundi(_points.position.x)
		_points.queue_redraw()


func _draw() -> void:
	draw_texture(TRACKS, Vector2.ZERO)
	for x: int in [214, 362]:
		for side: int in [-6, 6]:
			draw_line(Vector2(x + side, 110), Vector2(x + side, 445), INK, 2)
		draw_line(Vector2(x - 4, 110), Vector2(x - 4, 445), EDGE, 2)
		draw_line(Vector2(x + 3, 110), Vector2(x + 3, 445), IRON, 4)
	for x: int in [86, 488]:
		draw_rect(Rect2(x - 9, 119, 18, 324), INK)
		draw_rect(Rect2(x - 7, 119, 14, 324), Color("8f402b"))
		draw_rect(Rect2(x - 5, 119, 3, 324), BRASS)
		draw_rect(Rect2(x + 5, 119, 2, 324), Color("602832"))
		for y: int in [117, 180, 323, 419]:
			draw_rect(Rect2(x - 13, y, 26, 12), INK)
			draw_rect(Rect2(x - 11, y + 2, 22, 6), BRASS)
			draw_rect(Rect2(x - 7, y + 2, 5, 4), GOLD)
			draw_rect(Rect2(x + 5, y + 3, 4, 4), Color("8f402b"))
	_valve(Vector2(86, 197))
	_valve(Vector2(488, 285))
	draw_rect(Rect2(141, 241, 77, 13), INK)
	draw_rect(Rect2(142, 243, 73, 6), EDGE)


func _valve(hub: Vector2) -> void:
	draw_circle(hub, 24, INK)
	draw_circle(hub, 21, Color("c64923"), false, 5)
	draw_arc(hub, 22, PI, TAU, 22, Color("fc9f42"), 2)
	for i: int in 6:
		draw_line(hub, hub + Vector2.UP.rotated(i * PI / 3) * 21, Color("d76c30"), 4)
	draw_circle(hub, 7, BRASS)
	draw_rect(Rect2(hub - Vector2(3, 3), Vector2(6, 6)), INK)


func _switch() -> void:
	var unlocked: bool = _last_x < 192
	var light: Color = Color("77edd1") if unlocked else Color("ff5630")
	_points.draw_rect(Rect2(-17, -8, 25, 16), INK)
	_points.draw_rect(Rect2(-15, -6, 21, 8), IRON)
	_points.draw_rect(Rect2(-14, -5, 18, 3), EDGE)
	if unlocked:
		_points.draw_line(Vector2.ZERO, Vector2(-22, -21), INK, 7)
		_points.draw_line(Vector2.ZERO, Vector2(-22, -21), EDGE, 4)
		_points.draw_arc(Vector2(-21, -21), 6, -1.9, 2.9, 8, EDGE, 4)
	_points.draw_circle(Vector2.ZERO, 9, INK)
	_points.draw_circle(Vector2.ZERO, 6, light)
	_points.draw_circle(Vector2(-1, -1), 2, GOLD)


func _deck() -> void:
	_car.draw_rect(Rect2(-87, -56, 174, 65), INK)
	_car.draw_rect(Rect2(-84, -54, 168, 9), IRON)
	_car.draw_rect(Rect2(-80, -54, 160, 2), BRASS)
	_car.draw_rect(Rect2(-78, -34, 156, 24), Color("85402e"))
	for side: int in [-1, 1]:
		_car.draw_rect(Rect2(side * 81 - 5, -54, 10, 48), BRASS)
		_car.draw_rect(Rect2(side * 81 - 3, -51, 6, 44), IRON)
		_car.draw_rect(Rect2(side * 81 - 3, -50, 2, 42), EDGE)
	for i: int in 7:
		var x: int = 5 * i - 15
		_car.draw_rect(Rect2(x - 2, -69, 5, 38), INK)
		_car.draw_rect(Rect2(x - 1, -68, 3, 34), BRASS)
		_car.draw_rect(Rect2(x - 1, -62, 3, 8), GOLD)
	_car.draw_rect(Rect2(-18, -50, 37, 20), Color("e1bd83"))
	_car.draw_rect(Rect2(-18, -46, 37, 5), Color("ae4322"))


func _guard() -> void:
	for side: int in [-1, 1]:
		var x: int = 73 * side
		_front.draw_rect(Rect2(x - 10, -11, 20, 24), INK)
		_front.draw_rect(Rect2(x - 6, -7, 12, 18), IRON)
		_front.draw_rect(Rect2(x - 6, 4 + posmod(_last_y, 6), 12, 2), EDGE)
	_front.draw_rect(Rect2(-90, -33, 180, 38), INK)
	_front.draw_rect(Rect2(-87, -31, 174, 31), IRON)
	_front.draw_rect(Rect2(-87, -30, 174, 3), EDGE)
	_front.draw_rect(Rect2(-85, -24, 170, 21), Color("8c3827"))
	_front.draw_rect(Rect2(-85, -23, 170, 2), Color("d46630"))
	for x: int in [-80, -48, 48, 80]:
		_front.draw_rect(Rect2(x - 4, -26, 8, 27), INK)
		_front.draw_rect(Rect2(x - 2, -26, 4, 26), BRASS)
		for y: int in [-23, -6]:
			_front.draw_circle(Vector2(x, y), 1.8, GOLD)
	for x: int in [-64, 64]:
		_front.draw_circle(Vector2(x, -14), 10, INK)
		_front.draw_circle(Vector2(x, -14), 7, BRASS)
		_front.draw_circle(Vector2(x, -14), 5, GOLD)
	_front.draw_rect(Rect2(-30, -25, 60, 20), INK)
	for i: int in 5:
		var p := Vector2(-25 + i * 11, -9)
		_front.draw_line(p, p + Vector2(6, -12), BRASS, 5)
