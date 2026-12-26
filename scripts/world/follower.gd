class_name Follower
extends Node2D

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D

var leader: Player = null
var trail_index: int = GameConstants.FOLLOWER_TRAIL_SPACING
var _last_dir: String = GameConstants.DIRECTION_DOWN


func _ready() -> void:
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure_character(char_id: String, target_leader: Player, spacing: int = GameConstants.FOLLOWER_TRAIL_SPACING) -> void:
	leader = target_leader
	trail_index = spacing
	if char_id == "":
		visible = false
		return
	visible = true
	var ch: Dictionary = DataManager.get_character(char_id)
	var frames_path: String = String(ch.get("sprite_frames", ""))
	if frames_path != "":
		anim_sprite.sprite_frames = DataManager.load_sprite_frames(frames_path)
	if leader != null:
		position = leader.position
	_play_anim(false, _last_dir)


func _physics_process(_delta: float) -> void:
	if not visible or leader == null or not is_instance_valid(leader):
		return
	if leader.position_trail.size() <= trail_index:
		_play_anim(false, _last_dir)
		return
	var target_pos: Vector2 = leader.position_trail[trail_index]
	var target_dir: String = leader.direction_trail[trail_index]
	var moved: bool = position.distance_squared_to(target_pos) > 0.25
	position = target_pos
	_last_dir = target_dir
	_play_anim(moved and leader.velocity.length_squared() > 0.1, target_dir)


func _play_anim(moving: bool, dir_name: String) -> void:
	if anim_sprite.sprite_frames == null:
		return
	var anim_name: String = "%s_%s" % ["walk" if moving else "idle", dir_name]
	if anim_sprite.sprite_frames.has_animation(anim_name) and anim_sprite.animation != anim_name:
		anim_sprite.play(anim_name)
