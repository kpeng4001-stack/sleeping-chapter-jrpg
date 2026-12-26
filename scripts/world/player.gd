class_name Player
extends CharacterBody2D

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var interact_sensor: Area2D = $InteractSensor
@onready var camera: Camera2D = $Camera2D
@onready var foot_dust: CPUParticles2D = $FootDust

var facing_dir: String = GameConstants.DIRECTION_DOWN
var facing_vector: Vector2 = Vector2.DOWN
var path_points: Array[Vector2] = []
var run_by_default: bool = false
var is_sprinting: bool = false
var _current_target: Interactable = null
var _step_distance: float = 0.0
var _last_sample_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	configure_character(GameState.get_leader_id())
	_update_sensor_position()
	EventBus.state_changed.connect(_on_game_state_changed)


func configure_character(char_id: String) -> void:
	var ch: Dictionary = DataManager.get_character(char_id)
	var frames_path: String = String(ch.get("sprite_frames", ""))
	if frames_path != "":
		anim_sprite.sprite_frames = DataManager.load_sprite_frames(frames_path)
	_play_anim(false, false)


func configure_camera_limits(room_w_px: int, room_h_px: int) -> void:
	var vw: int = GameConstants.WORLD_VIEWPORT_WIDTH
	var vh: int = GameConstants.WORLD_VIEWPORT_HEIGHT
	if room_w_px <= vw:
		var pad_x: int = (vw - room_w_px) / 2
		camera.limit_left = -pad_x
		camera.limit_right = room_w_px + pad_x
	else:
		camera.limit_left = 0
		camera.limit_right = room_w_px
	if room_h_px <= vh:
		var pad_y: int = (vh - room_h_px) / 2
		camera.limit_top = -pad_y
		camera.limit_bottom = room_h_px + pad_y
	else:
		camera.limit_top = 0
		camera.limit_bottom = room_h_px
	camera.reset_smoothing()


func reset_trail(spawn_pos: Vector2) -> void:
	_step_distance = 0.0
	position = spawn_pos
	velocity = Vector2.ZERO
	_last_sample_pos = spawn_pos
	path_points.clear()
	path_points.append(spawn_pos)
	if is_instance_valid(_current_target):
		_current_target.set_targeted(false)
	_current_target = null
	foot_dust.emitting = false
	camera.reset_smoothing()
	EventBus.interaction_target_changed.emit({})


func _physics_process(delta: float) -> void:
	if not GameState.can_player_move():
		velocity = Vector2.ZERO
		is_sprinting = false
		foot_dust.emitting = false
		_play_anim(false, false)
		return

	var input_vec: Vector2 = Input.get_vector(
		GameConstants.ACTION_MOVE_LEFT,
		GameConstants.ACTION_MOVE_RIGHT,
		GameConstants.ACTION_MOVE_UP,
		GameConstants.ACTION_MOVE_DOWN
	)
	var has_input: bool = input_vec.length_squared() > 0.01
	is_sprinting = has_input and (Input.is_action_pressed(GameConstants.ACTION_SPRINT) != run_by_default)
	var max_speed: float = GameConstants.PLAYER_RUN_SPEED if is_sprinting else GameConstants.PLAYER_MOVE_SPEED

	if has_input:
		var desired: Vector2 = input_vec.normalized() * max_speed
		velocity = velocity.move_toward(desired, GameConstants.PLAYER_ACCEL * delta)
		_update_facing(input_vec)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, GameConstants.PLAYER_FRICTION * delta)

	move_and_slide()
	_step_distance += get_position_delta().length()
	if _step_distance >= float(DataManager.audio.step_distance):
		_step_distance = fmod(_step_distance, float(DataManager.audio.step_distance))
		EventBus.footstep.emit()

	var moving: bool = velocity.length_squared() > 36.0
	foot_dust.emitting = moving and is_sprinting
	_play_anim(moving, is_sprinting)

	var moved_dist: float = position.distance_to(_last_sample_pos)
	if moved_dist >= GameConstants.FOLLOWER_STEP_DIST:
		path_points.push_front(position)
		_last_sample_pos = position
		if path_points.size() > 80:
			path_points.pop_back()

	_update_sensor_position()
	_refresh_interact_target()


func _update_facing(input_vec: Vector2) -> void:
	if absf(input_vec.x) > absf(input_vec.y) + 0.08:
		facing_dir = GameConstants.DIRECTION_RIGHT if input_vec.x > 0.0 else GameConstants.DIRECTION_LEFT
		facing_vector = Vector2.RIGHT if input_vec.x > 0.0 else Vector2.LEFT
	elif absf(input_vec.y) > absf(input_vec.x) + 0.08:
		facing_dir = GameConstants.DIRECTION_DOWN if input_vec.y > 0.0 else GameConstants.DIRECTION_UP
		facing_vector = Vector2.DOWN if input_vec.y > 0.0 else Vector2.UP
	elif absf(input_vec.x) >= absf(input_vec.y):
		facing_dir = GameConstants.DIRECTION_RIGHT if input_vec.x > 0.0 else GameConstants.DIRECTION_LEFT
		facing_vector = Vector2.RIGHT if input_vec.x > 0.0 else Vector2.LEFT
	else:
		facing_dir = GameConstants.DIRECTION_DOWN if input_vec.y > 0.0 else GameConstants.DIRECTION_UP
		facing_vector = Vector2.DOWN if input_vec.y > 0.0 else Vector2.UP


func _play_anim(moving: bool, running: bool) -> void:
	if anim_sprite.sprite_frames == null:
		return
	var prefix: String = "idle"
	if moving:
		prefix = "run" if running else "walk"
	var anim_name: String = "%s_%s" % [prefix, facing_dir]
	if not anim_sprite.sprite_frames.has_animation(anim_name):
		anim_name = "%s_%s" % ["walk" if moving else "idle", facing_dir]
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
		if owner_node is Interactable and owner_node.visible and not owner_node.is_queued_for_deletion():
			var cand: Interactable = owner_node
			var dist: float = global_position.distance_to(cand.global_position)
			var bias: float = GameConstants.SOLID_TARGET_PRIORITY_BIAS if cand.solid else 0.0
			var score: float = dist + bias
			if score < best_score:
				best_score = score
				best = cand

	if _current_target != null and not is_instance_valid(_current_target):
		_current_target = null
		EventBus.interaction_target_changed.emit({})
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
		if not _current_target.visible or _current_target.is_queued_for_deletion():
			return false
		_current_target.face_towards(global_position)
		_current_target.interact()
		return true
	return false


func restore_facing(direction: String) -> void:
	facing_dir = direction if GameConstants.FACING_VECTORS.has(direction) else GameConstants.DIRECTION_DOWN
	facing_vector = GameConstants.FACING_VECTORS[facing_dir]
	_update_sensor_position()
	_play_anim(false, false)
