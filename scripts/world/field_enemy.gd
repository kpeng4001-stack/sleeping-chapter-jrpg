class_name FieldEnemy
extends Area2D

@onready var sprite: Sprite2D = $Sprite
@onready var hitbox: CollisionShape2D = $CollisionShape2D

var encounter_id: String
var _clear_flag: String


func setup(cfg: Dictionary, encounter: Dictionary) -> void:
	encounter_id = cfg.id
	_clear_flag = encounter.clear_flag
	position = Vector2(cfg.pos[0], cfg.pos[1])
	var foe: Dictionary = DataManager.get_enemy(encounter.enemies[0])
	sprite.texture = DataManager.load_texture(foe.sprite_path)
	sprite.scale = Vector2.ONE * float(cfg.scale)
	sprite.position.y = -sprite.texture.get_height() * sprite.scale.y * 0.42
	var rect: RectangleShape2D = hitbox.shape as RectangleShape2D
	rect.size = Vector2(cfg.size[0], cfg.size[1])
	hitbox.position.y = -rect.size.y * 0.28
	var bob: Tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(sprite, "position:y", sprite.position.y - 4.0, 0.75)
	bob.tween_property(sprite, "position:y", sprite.position.y, 0.75)
	body_entered.connect(_on_enter)
	EventBus.state_changed.connect(_on_state_changed)


func _on_enter(body: Node2D) -> void:
	if body is Player and GameState.can_player_move() and not GameState.has_flag(_clear_flag):
		EventBus.battle_requested.emit(encounter_id)


func _on_state_changed() -> void:
	if GameState.has_flag(_clear_flag):
		hide()
		queue_free()
