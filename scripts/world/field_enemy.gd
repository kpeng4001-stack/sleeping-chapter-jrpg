class_name FieldEnemy
extends Area2D

@onready var hitbox: CollisionShape2D = $CollisionShape2D

var encounter_id: String
var _route: PackedVector2Array = []
var _next: int = 1
var _speed: float
var _retreating: bool = false
var _stride: float = 0.0
var _members: Array[Sprite2D] = []
var _faces_left: Array[bool] = []
var _anchors: Array[float] = []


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
		_speed = cfg.patrol.speed
		_route.append(position)
		for point: Array in cfg.patrol.points:
			_route.append(MapGeometry.vector(point))
		hide()
	else:
		_idle()


func _add_member(id: String, field_scale: float, paired: bool) -> void:
	var foe: Dictionary = DataManager.get_enemy(id)
	var sprite := Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = DataManager.load_texture(foe.sprite_path)
	sprite.scale = Vector2.ONE * field_scale * (0.72 if paired else 1.0)
	sprite.position.y = -sprite.texture.get_height() * sprite.scale.y * 0.42
	if paired:
		var offset: float = hitbox.shape.size.x * 0.31
		sprite.position += Vector2(-offset, -10) if _members.is_empty() else Vector2(offset, 1)
	add_child(sprite)
	_members.append(sprite)
	_faces_left.append(foe.get("faces_left", false))
	_anchors.append(sprite.position.y)


func _idle() -> void:
	for i: int in _members.size():
		var bob: Tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		var duration: float = 0.75 + 0.12 * i
		bob.tween_property(_members[i], "position:y", _anchors[i] - 4.0, duration)
		bob.tween_property(_members[i], "position:y", _anchors[i], duration)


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
			return
		_retreating = false
	var target: Vector2 = _route[_next]
	var previous: Vector2 = position
	position = position.move_toward(target, delta * _speed)
	_stride += previous.distance_to(position)
	for i: int in _members.size():
		if absf(target.x - previous.x) > 0.1:
			_members[i].flip_h = (target.x < previous.x) != _faces_left[i]
		_members[i].position.y = _anchors[i] - roundf(absf(sin(_stride * PI / 22.0 + i * PI / 2.0)) * 4.0)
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
