class_name AtlasMotion
extends Node2D

enum Cue { REST, BOOKMARK, FOCUS, EQUIP, REMOVE, POINT, LEARN, REFUND }

const GOLD: Color = Color("ffd478")
const IVORY: Color = Color("fff5cb")

var cue: Cue = Cue.REST
var reverse: bool = false
var _from_tab: int
var _to_tab: int
var _time: float
var _duration: float
var _center: Vector2
var _path: PackedVector2Array


static func on(host: Control) -> AtlasMotion:
	var effect: AtlasMotion = host.get_node_or_null("AtlasMotion") as AtlasMotion
	if not effect:
		effect = AtlasMotion.new()
		effect.name = "AtlasMotion"
		host.add_child(effect, false, Node.INTERNAL_MODE_BACK)
	return effect


static func clear(host: Control) -> void:
	var effect: AtlasMotion = host.get_node_or_null("AtlasMotion") as AtlasMotion
	if effect:
		effect.stop()


static func focus(previous: Control, next: Control) -> void:
	if previous == next:
		return
	if previous:
		clear(previous)
	if next and next.is_visible_in_tree():
		on(next).play(Cue.FOCUS)


func _ready() -> void:
	set_process(false)
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	if not is_visible_in_tree():
		stop()


func stop() -> void:
	cue = Cue.REST
	set_process(false)
	queue_redraw()


func bookmark(previous: int, next: int) -> void:
	_from_tab = previous if previous >= 0 and absi(previous - next) == 1 else next
	_to_tab = next
	play(Cue.BOOKMARK, previous > next)


func play(kind: Cue, backwards: bool = false, center: Vector2 = Vector2.ZERO, path: PackedVector2Array = PackedVector2Array()) -> void:
	if not is_visible_in_tree():
		return
	cue = kind
	reverse = backwards
	_center = center
	_path = path
	_time = 0.0
	match cue:
		Cue.BOOKMARK:
			_duration = 0.16
		Cue.LEARN:
			_duration = 0.36
		Cue.EQUIP, Cue.REMOVE, Cue.REFUND:
			_duration = 0.24
		_:
			_duration = 0.14
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _time >= _duration:
		stop()
	else:
		queue_redraw()


func _draw() -> void:
	if cue == Cue.REST:
		return
	var extent: Vector2 = (get_parent() as Control).size
	var t: float = _time / _duration
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
	match cue:
		Cue.BOOKMARK:
			_bookmark(t, ease_out)
		Cue.FOCUS:
			var region: Vector2 = extent - _center * 2
			draw_set_transform(_center)
			_glint(region, 1 - ease_out if reverse else ease_out, sin(PI * t))
		Cue.EQUIP, Cue.REMOVE:
			var added: bool = cue == Cue.EQUIP
			_glint(extent, ease_out if added else 1.0 - ease_out, sin(PI * t))
			_halo(Vector2(73, extent.y * 0.5), 27, t, not added)
		Cue.LEARN, Cue.REFUND, Cue.POINT:
			if cue == Cue.LEARN and _path.size() == 4 and t < 0.5:
				_trace(t * 2.0)
			var start: float = 0.24 if cue == Cue.LEARN and _path.size() == 4 else 0.0
			if t >= start:
				_halo(_center, 34, (t - start) / (1.0 - start), cue != Cue.LEARN)


func _bookmark(t: float, ease_out: float) -> void:
	var tabs: Node = get_parent()
	var before: Control = tabs.get_child(_from_tab)
	var after: Control = tabs.get_child(_to_tab)
	var x: float = lerpf(before.get_rect().get_center().x, after.get_rect().get_center().x, ease_out)
	var y: float = after.get_rect().end.y - 1
	var shine: float = sin(PI * t)
	var ink: Color = Color(GOLD, shine)
	var p: Vector2 = Vector2(x, y)
	var width: float = after.size.x * 0.46 * shine
	draw_line(p - Vector2(width, 0), p + Vector2(width, 0), ink, 2.0, true)
	draw_set_transform(p, 0, Vector2(1.0, shine))
	var tail: PackedVector2Array = PackedVector2Array([Vector2(-8, 0), Vector2(-8, 13), Vector2(0, 9), Vector2(8, 13), Vector2(8, 0)])
	draw_colored_polygon(tail, Color("a72e15"))
	draw_polyline(tail, GOLD, 1.0, true)
	_star(Vector2(0, 3), 4.5, IVORY)


func _glint(extent: Vector2, t: float, alpha: float) -> void:
	var margin: float = minf(34, extent.x * 0.15)
	var x: float = lerpf(margin, extent.x - margin, t)
	var y: float = extent.y - 5
	var span: float = minf(46, margin)
	var shine: Color = Color(IVORY, alpha)
	for signum: float in [-1.0, 1.0]:
		var point: Vector2 = Vector2(x, y)
		draw_polygon(PackedVector2Array([point + Vector2.UP * 2, point + Vector2(span * signum, 0), point + Vector2.DOWN * 2]), PackedColorArray([shine, Color(GOLD, 0), shine]))
	_star(Vector2(x, y), 8 * alpha, shine)


func _trace(t: float) -> void:
	var step: float = t * 3.0
	var index: int = mini(2, floori(step))
	var point: Vector2 = _path[index].lerp(_path[index + 1], step - index)
	var trail: PackedVector2Array = _path.slice(0, index + 1)
	trail.append(point)
	draw_polyline(trail, Color("ffc24066"), 7.0, true)
	draw_polyline(trail, IVORY, 2.0, true)
	_star(point, 10, IVORY)


func _halo(center: Vector2, radius: float, t: float, inward: bool) -> void:
	var amount: float = pow(1.0 - t, 2.0)
	var r: float = radius + (14 * amount if inward else 18 * (1 - amount))
	var glow: Color = Color(GOLD, 1.0 - t)
	draw_arc(center, r, 0, TAU, 64, Color(GOLD, amount * 0.28), 7.0, true)
	draw_arc(center, r, 0, TAU, 64, glow, 1.6, true)
	for i: int in 6:
		var offset: Vector2 = Vector2.from_angle(PI * i / 3.0 - 0.48 * amount) * r
		_star(center + offset, (9 if i % 2 == 0 else 5) * sin(PI * t), Color(IVORY, 1.0 - t * t))


func _star(at: Vector2, radius: float, ink: Color) -> void:
	if radius < 0.5:
		return
	var points: PackedVector2Array = []
	for i: int in 8:
		points.append(at + Vector2.from_angle(i * PI / 4) * radius * (1.0 if i % 2 == 0 else 0.29))
	draw_colored_polygon(points, ink)
