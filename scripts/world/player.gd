class_name Player
extends CharacterBody2D

const HD_BASE_Y: float = -10.0

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hd_sprite: Sprite2D = $HdSprite
@onready var interact_sensor: Area2D = $InteractSensor

var facing_dir: String = GameConstants.DIRECTION_DOWN
var facing_vector: Vector2 = Vector2.DOWN
var position_trail: Array[Vector2] = []
var direction_trail: Array[String] = []
var _current_target: Interactable = null
var _use_hd: bool = false
var _walk_phase: float = 0.0


func _ready() -> void:
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hd_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	configure_character(GameState.get_leader_id())
	_update_sensor_position()
	EventBus.state_changed.connect(_on_game_state_changed)


func configure_character(char_id: String) -> void:
	var ch: Dictionary = DataManager.get_character(char_id)
	var hd_path: String = String(ch.get("hd_sprite", ""))
	if hd_path != "" and ResourceLoader.exists(hd_path):
		_use_hd = true
		hd_sprite.texture = DataManager.load_texture(hd_path)
		hd_sprite.visible = true
		anim_sprite.visible = false
	else:
		_use_hd = false
		hd_sprite.visible = false
		anim_sprite.visible = true
		var frames_path: String = String(ch.get("sprite_frames", ""))
		if frames_path != "":
			anim_sprite.sprite_frames = DataManager.load_sprite_frames(frames_path)
	_play_anim(false, 0.0)


func reset_trail(spawn_pos: Vector2) -> void:
	position = spawn_pos
	position_trail.clear()
	direction_trail.clear()
	for _i in range(GameConstants.FOLLOWER_TRAIL_SPACING + 4):
		position_trail.append(spawn_pos)
		direction_trail.append(facing_dir)
	_current_target = null
	EventBus.interaction_target_changed.emit({})


func _physics_process(delta: float) -> void:
	if not GameState.can_player_move():
		velocity = Vector2.ZERO
		_play_anim(false, delta)
		return

	var input_vec: Vector2 = Input.get_vector(
		GameConstants.ACTION_MOVE_LEFT,
		GameConstants.ACTION_MOVE_RIGHT,
		GameConstants.ACTION_MOVE_UP,
		GameConstants.ACTION_MOVE_DOWN
	)
	var is_moving: bool = input_vec.length_squared() > 0.01
	if is_moving:
		velocity = input_vec.normalized() * GameConstants.PLAYER_MOVE_SPEED
		_update_facing(input_vec)
		_play_anim(true, delta)
	else:
		velocity = Vector2.ZERO
		_play_anim(false, delta)

	var prev_pos: Vector2 = position
	move_and_slide()
	if position.distance_squared_to(prev_pos) > 0.16:
		position_trail.push_front(position)
		direction_trail.push_front(facing_dir)
		var max_len: int = GameConstants.FOLLOWER_TRAIL_SPACING * 4
		if position_trail.size() > max_len:
			position_trail.pop_back()
			direction_trail.pop_back()

	_update_sensor_position()
	_refresh_interact_target()


func _update_facing(input_vec: Vector2) -> void:
	if absf(input_vec.x) > absf(input_vec.y):
		facing_dir = GameConstants.DIRECTION_RIGHT if input_vec.x > 0.0 else GameConstants.DIRECTION_LEFT
		facing_vector = Vector2.RIGHT if input_vec.x > 0.0 else Vector2.LEFT
	else:
		facing_dir = GameConstants.DIRECTION_DOWN if input_vec.y > 0.0 else GameConstants.DIRECTION_UP
		facing_vector = Vector2.DOWN if input_vec.y > 0.0 else Vector2.UP


func _play_anim(moving: bool, delta: float) -> void:
	if _use_hd:
		if facing_dir == GameConstants.DIRECTION_LEFT:
			hd_sprite.flip_h = true
		elif facing_dir == GameConstants.DIRECTION_RIGHT:
			hd_sprite.flip_h = false
		if moving:
			_walk_phase += delta * 12.0
			hd_sprite.position.y = HD_BASE_Y - absf(sin(_walk_phase)) * 2.4
			hd_sprite.rotation = sin(_walk_phase) * 0.05
		else:
			_walk_phase += delta * 2.8
			hd_sprite.position.y = lerpf(hd_sprite.position.y, HD_BASE_Y + sin(_walk_phase) * 0.35, 0.2)
			hd_sprite.rotation = lerpf(hd_sprite.rotation, 0.0, 0.25)
		return
	if anim_sprite.sprite_frames == null:
		return
	var anim_name: String = ("%s_%s" % ["walk" if moving else "idle", facing_dir])
	if anim_sprite.sprite_frames.has_animation(anim_name) and anim_sprite.animation != anim_name:
		anim_sprite.play(anim_name)


func _update_sensor_position() -> void:
	interact_sensor.position = facing_vector * GameConstants.PLAYER_SENSOR_DISTANCE + Vector2(0.0, GameConstants.PLAYER_SENSOR_OFFSET_Y)


func _refresh_interact_target() -> void:
	var areas: Array[Area2D] = interact_sensor.get_overlapping_areas()
	var best: Interactable = null
	var best_score: float = INF

	for area in areas:
		var owner_node: Node = area.get_parent()
		if owner_node is Interactable:
			var cand: Interactable = owner_node
			var dist: float = global_position.distance_to(cand.global_position)
			var bias: float = GameConstants.SOLID_TARGET_PRIORITY_BIAS if cand.solid else 0.0
			var score: float = dist + bias
			if score < best_score:
				best_score = score
				best = cand

	if best != _current_target:
		if _current_target != null and is_instance_valid(_current_target):
			_current_target.set_targeted(false)
		_current_target = best
		if _current_target != null:
			_current_target.set_targeted(true)
			EventBus.interaction_target_changed.emit(GameState.get_interactable_summary(_current_target.interactable_id))
		else:
			EventBus.interaction_target_changed.emit({})


func _on_game_state_changed() -> void:
	if _current_target != null and is_instance_valid(_current_target):
		EventBus.interaction_target_changed.emit(GameState.get_interactable_summary(_current_target.interactable_id))


func get_current_target_summary() -> Dictionary:
	if _current_target != null and is_instance_valid(_current_target):
		return GameState.get_interactable_summary(_current_target.interactable_id)
	return {}


func try_interact() -> bool:
	if not GameState.can_player_move():
		return false
	if _current_target != null and is_instance_valid(_current_target):
		_current_target.interact()
		return true
	return false
