class_name TownPatrol
extends RefCounted

var actor: Interactable
var start: int = -1
var _stops: Array = []
var _speed: float
var _duration: float
var _elapsed: float
var _window: float
var _stride: float = 0.0
var _anchor: Vector2


func _init(npc: Interactable) -> void:
	actor = npc
	_speed = DataManager.town.speed(actor.interactable_id)
	_anchor = actor.anim_sprite.position


func begin(shift: Dictionary, minute: float, player: Vector2) -> void:
	start = int(shift.start)
	_stops = shift.stops
	_window = (float(shift.end) - start) / DataManager.town.rate
	_elapsed = (minute - start) / DataManager.town.rate
	_duration = 0.0
	for i: int in range(_stops.size()):
		_duration += float(_stops[i][2]) + _point(i).distance_to(_point(i + 1)) / _speed
	_pose(_elapsed, Vector2.INF)
	if actor.position.distance_to(player) < GameConstants.TOWN_PERSONAL_SPACE:
		_set_present(false)
	elif not actor.visible:
		_set_present(true)


func _set_present(active: bool) -> void:
	actor.visible = active
	actor.solid_shape.disabled = not active or not actor.solid
	actor.interact_shape.disabled = not active


func _point(i: int) -> Vector2:
	var stop: Array = _stops[i % _stops.size()]
	return Vector2(stop[0], stop[1])


func advance(delta: float, player: Vector2) -> void:
	if not actor.visible:
		if actor.position.distance_to(player) < GameConstants.TOWN_PERSONAL_SPACE:
			return
		_set_present(true)
	if actor.is_targeted():
		actor.anim_sprite.position = _anchor
		actor.face_towards(actor.to_global(player - actor.position))
		return
	_pose(_elapsed + delta, player)


func _pose(elapsed: float, player: Vector2) -> void:
	var phase: float = fposmod(elapsed, _duration)
	if elapsed - phase + _duration > _window:
		phase = 0.0
	var target: Vector2 = _point(0)
	var facing: String = _stops[0][3]
	for i: int in range(_stops.size()):
		var current: Vector2 = _point(i)
		var next: Vector2 = _point(i + 1)
		phase -= float(_stops[i][2])
		if phase <= 0.0:
			target = current
			facing = _stops[i][3]
			break
		var travel: float = current.distance_to(next) / _speed
		if phase < travel:
			target = current.lerp(next, phase / travel)
			facing = ""
			break
		phase -= travel
	var distance: float = actor.position.distance_to(target)
	if target.distance_to(player) < GameConstants.TOWN_PERSONAL_SPACE and target.distance_squared_to(player) < actor.position.distance_squared_to(player):
		actor.anim_sprite.position = _anchor
		return
	_elapsed = elapsed
	var walking: bool = facing.is_empty() and distance > 0.0
	if walking:
		actor.face_towards(actor.to_global(target - actor.position))
		_stride += distance
	elif not facing.is_empty():
		actor.anim_sprite.play("idle_" + facing)
	actor.position = target
	actor.anim_sprite.position = _anchor + Vector2.UP * (roundf(absf(sin(_stride * PI / 12.0)) * 2.0) if walking else 0.0)
