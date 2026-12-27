class_name FieldEnemy
extends Area2D

@onready var hitbox: CollisionShape2D = $CollisionShape2D

var encounter_id: String
var _route: PackedVector2Array = []
var _next: int = 1
var _speed: float
var _retreating: bool = false
var _members: Array[FieldGait] = []


func setup(cfg: Dictionary, encounter: Dictionary) -> void:
	encounter_id = cfg.id
	position = Vector2(cfg.pos[0], cfg.pos[1])
	var rect: RectangleShape2D = hitbox.shape as RectangleShape2D
	rect.size = Vector2(cfg.size[0], cfg.size[1])
	hitbox.position.y = -rect.size.y * 0.28
	for id: String in encounter.enemies:
		_add_member(id, cfg.scale, encounter.enemies.size() == 2)
	body_entered.connect(_on_enter)
	EventBus.state_changed.connect(_on_state_changed)
	if cfg.has("patrol"):
		set_physics_process(false)
		_speed = cfg.patrol.speed
		_route.append(position)
		for point: Array in cfg.patrol.points:
			_route.append(MapGeometry.vector(point))
		hide()


func _add_member(id: String, field_scale: float, paired: bool) -> void:
	var sprite := FieldGait.new()
	var feet := Vector2.ZERO
	if paired:
		var spread: float = hitbox.shape.size.x * 0.31
		feet = Vector2(-spread, -10) if _members.is_empty() else Vector2(spread, 1)
		field_scale *= 0.72
	sprite.setup(DataManager.get_enemy(id), field_scale, feet, 0.375 * _members.size())
	add_child(sprite)
	_members.append(sprite)


func _draw() -> void:
	for member: FieldGait in _members:
		draw_set_transform(member.ground, 0.0, Vector2(1.0, 0.26))
		draw_circle(Vector2.ZERO, hitbox.shape.size.x * (0.3 if _members.size() == 2 else 0.43), Color("1d1b2e59"))


func _physics_process(delta: float) -> void:
	if visible and GameState.can_player_move():
		_animate(delta, Vector2.ZERO)


func _animate(delta: float, movement: Vector2) -> void:
	for sprite: FieldGait in _members:
		sprite.advance(delta, movement)


func advance(delta: float, player: Vector2) -> void:
	if not visible:
		if not GameState.encounter_ready(encounter_id):
			return
		position = _route[0]
		if position.distance_to(player) < GameConstants.ROAM_CLEARANCE:
			return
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
	if GameState.encounter_ready(encounter_id):
		EventBus.battle_requested.emit(encounter_id)
		_retreating = not _route.is_empty() and GameState.ui_mode == GameConstants.UIMode.BATTLE


func _on_state_changed() -> void:
	if not GameState.encounter_ready(encounter_id):
		hide()
		if _route.is_empty():
			queue_free()
