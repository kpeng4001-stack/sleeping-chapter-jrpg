class_name FieldEnemy
extends Area2D

@onready var hitbox: CollisionShape2D = $CollisionShape2D

var encounter_id: String
var _route: PackedVector2Array = []
var _next: int = 1
var _speed: float
var _retreating: bool = false
var _members: Array[FieldGait] = []
var _lineup: Array = []
var _field_scale: float
var _period: String


func _enter_tree() -> void:
	EventBus.state_changed.connect(_on_state_changed)


func _exit_tree() -> void:
	EventBus.state_changed.disconnect(_on_state_changed)


func setup(cfg: Dictionary, encounter: Dictionary) -> void:
	encounter_id = cfg.id
	position = Vector2(cfg.pos[0], cfg.pos[1])
	var rect: RectangleShape2D = hitbox.shape as RectangleShape2D
	rect.size = Vector2(cfg.size[0], cfg.size[1])
	hitbox.position.y = -rect.size.y * 0.28
	_field_scale = cfg.scale
	_set_lineup(encounter.enemies)
	body_entered.connect(_on_enter)
	if cfg.has("patrol"):
		set_physics_process(false)
		_speed = cfg.patrol.speed
		_route.append(position)
		for point: Array in cfg.patrol.points:
			_route.append(MapGeometry.vector(point))
		hide()


func _set_lineup(foes: Array) -> void:
	_period = DataManager.town.time_of_day(GameState.day_minute())
	if _lineup == foes:
		return
	for member: FieldGait in _members:
		remove_child(member)
		member.queue_free()
	_members.clear()
	_lineup = foes
	for id: String in foes:
		_add_member(id, _field_scale, foes.size())
	queue_redraw()


func _add_member(id: String, field_scale: float, count: int) -> void:
	var sprite := FieldGait.new()
	var feet := Vector2.ZERO
	if count == 3:
		var left: float = hitbox.shape.size.x * 0.42
		feet = [Vector2(-left, -14), Vector2(left, -14), Vector2(0, 8)][_members.size()]
		field_scale *= 0.56
	elif count == 2:
		var spread: float = hitbox.shape.size.x * 0.46
		feet = Vector2(-spread, -13) if _members.is_empty() else Vector2(spread, 1)
		field_scale *= 0.80
	sprite.setup(DataManager.get_enemy(id), field_scale, feet, 0.375 * _members.size())
	add_child(sprite)
	_members.append(sprite)


func _draw() -> void:
	for member: FieldGait in _members:
		draw_set_transform(member.ground, 0.0, Vector2(1.0, 0.26))
		draw_circle(Vector2.ZERO, hitbox.shape.size.x * (0.24 if _members.size() == 3 else (0.3 if _members.size() == 2 else 0.43)), Color("1d1b2e59"))


func _physics_process(delta: float) -> void:
	if visible and GameState.can_player_move():
		_animate(delta, Vector2.ZERO)


func _animate(delta: float, movement: Vector2) -> void:
	for sprite: FieldGait in _members:
		sprite.advance(delta, movement)


func advance(delta: float, player: Vector2) -> void:
	if visible and _period != DataManager.town.time_of_day(GameState.day_minute()):
		hide()
	if not visible:
		if not GameState.encounter_ready(encounter_id):
			return
		position = _route[0]
		if position.distance_to(player) < GameConstants.ROAM_CLEARANCE:
			return
		var encounter: Dictionary = GameState.current_encounter(encounter_id)
		if encounter.is_empty():
			return
		_set_lineup(encounter.enemies)
		_next = 1
		_retreating = false
		show()
	if _retreating:
		if position.distance_to(player) < GameConstants.ROAM_CLEARANCE:
			_animate(delta, Vector2.ZERO)
			return
		_retreating = false
	var target: Vector2 = _route[_next]
	var previous: Vector2 = position
	position = position.move_toward(target, delta * _speed)
	_animate(delta, position - previous)
	if position == target:
		_next = (_next + 1) % _route.size()


func _on_enter(body: Node2D) -> void:
	if not body is Player or not visible or _retreating or not GameState.can_player_move():
		return
	if not hitbox.shape.collide(hitbox.global_transform, body.body_shape.shape, body.body_shape.global_transform):
		return
	if not _route.is_empty() and _period != DataManager.town.time_of_day(GameState.day_minute()):
		return
	if GameState.encounter_ready(encounter_id):
		EventBus.battle_requested.emit(encounter_id)
		_retreating = not _route.is_empty() and GameState.ui_mode == GameConstants.UIMode.BATTLE


func _on_state_changed() -> void:
	if not GameState.encounter_ready(encounter_id):
		hide()
		if _route.is_empty():
			queue_free()
