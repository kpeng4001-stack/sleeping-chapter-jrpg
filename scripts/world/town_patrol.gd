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


func _init(npc: Interactable) -> void:
	actor = npc
	_speed = DataManager.town.speed(actor.interactable_id)


func pace(distance: int) -> void:
	var here: Vector2 = actor.position
	_speed = 24.0
	_window = INF
	_stops = [[here.x, here.y, 2.0 + fposmod(here.x, 3.0), "down"], [here.x + distance, here.y, 1.8, "down"]]
	_duration = float(_stops[0][2]) + float(_stops[1][2]) + 2.0 * absf(distance) / _speed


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
		actor.anim_sprite.play(actor.anim_sprite.animation.replace("walk_", "idle_"))
		return
	_elapsed = elapsed
	if not facing.is_empty():
		actor.anim_sprite.play("idle_" + facing)
		_stride = 0.0
	elif distance > 0.0:
		_stride += distance
		step(actor.anim_sprite, target - actor.position, _stride)
	actor.position = target


static func step(sprite: AnimatedSprite2D, travel: Vector2, distance: float) -> void:
	var direction: String = "down" if travel.y > 0.0 else "up"
	if absf(travel.x) > absf(travel.y):
		direction = "right" if travel.x > 0.0 else "left"
	var track: String = "walk_" + direction
	if not sprite.sprite_frames.has_animation(track):
		sprite.play("idle_" + direction)
		return
	sprite.animation = track
	sprite.pause()
	var count: int = sprite.sprite_frames.get_frame_count(track)
	var stride: float = GameConstants.WALK_STRIDE if sprite.sprite_frames.has_animation("run_" + direction) else 24.0 * MapGeometry.PERSON_SCALE
	sprite.frame = FieldStride.frame(distance / stride, count)
