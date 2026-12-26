class_name FieldEnemy
extends Area2D

@onready var sprite: Sprite2D = $Sprite
@onready var hitbox: CollisionShape2D = $CollisionShape2D

var encounter_id: String
var _route: PackedVector2Array = []
var _next: int = 1
var _speed: float
var _retreating: bool = false
var _stride: float = 0.0
var _anchor: float


func setup(cfg: Dictionary, encounter: Dictionary) -> void:
	encounter_id = cfg.id
	position = Vector2(cfg.pos[0], cfg.pos[1])
	var foe: Dictionary = DataManager.get_enemy(encounter.enemies[0])
	sprite.texture = DataManager.load_texture(foe.sprite_path)
	sprite.scale = Vector2.ONE * float(cfg.scale)
	sprite.position.y = -sprite.texture.get_height() * sprite.scale.y * 0.42
	var rect: RectangleShape2D = hitbox.shape as RectangleShape2D
	rect.size = Vector2(cfg.size[0], cfg.size[1])
	hitbox.position.y = -rect.size.y * 0.28
	body_entered.connect(_on_enter)
	EventBus.state_changed.connect(_on_state_changed)
	if cfg.has("patrol"):
		_speed = cfg.patrol.speed
		_anchor = sprite.position.y
		_route.append(position)
		for point: Array in cfg.patrol.points:
			_route.append(MapGeometry.vector(point))
		hide()
	else:
		var bob: Tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(sprite, "position:y", sprite.position.y - 4.0, 0.75)
		bob.tween_property(sprite, "position:y", sprite.position.y, 0.75)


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
	if absf(target.x - position.x) > 0.1:
		sprite.flip_h = target.x > position.x
	var previous: Vector2 = position
	position = position.move_toward(target, delta * _speed)
	_stride += previous.distance_to(position)
	sprite.position.y = _anchor - roundf(absf(sin(_stride * PI / 22.0)) * 4.0)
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
