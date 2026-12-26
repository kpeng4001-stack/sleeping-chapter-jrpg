class_name Follower
extends Node2D

const HD_BASE_Y: float = -10.0

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hd_sprite: Sprite2D = $HdSprite

var leader: Player = null
var trail_index: int = GameConstants.FOLLOWER_TRAIL_SPACING
var _last_dir: String = GameConstants.DIRECTION_DOWN
var _use_hd: bool = false
var _walk_phase: float = 0.0


func _ready() -> void:
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hd_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func configure_character(char_id: String, target_leader: Player, spacing: int = GameConstants.FOLLOWER_TRAIL_SPACING) -> void:
	leader = target_leader
	trail_index = spacing
	if char_id == "":
		visible = false
		return
	visible = true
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
	if leader != null:
		position = leader.position
	_play_anim(false, _last_dir, 0.0)


func _physics_process(delta: float) -> void:
	if not visible or leader == null or not is_instance_valid(leader):
		return
	if leader.position_trail.size() <= trail_index:
		_play_anim(false, _last_dir, delta)
		return
	var target_pos: Vector2 = leader.position_trail[trail_index]
	var target_dir: String = leader.direction_trail[trail_index]
	var moved: bool = position.distance_squared_to(target_pos) > 0.25
	position = target_pos
	_last_dir = target_dir
	_play_anim(moved and leader.velocity.length_squared() > 0.1, target_dir, delta)


func _play_anim(moving: bool, dir_name: String, delta: float) -> void:
	if _use_hd:
		if dir_name == GameConstants.DIRECTION_LEFT:
			hd_sprite.flip_h = true
		elif dir_name == GameConstants.DIRECTION_RIGHT:
			hd_sprite.flip_h = false
		if moving:
			_walk_phase += delta * 12.0
			hd_sprite.position.y = HD_BASE_Y - absf(sin(_walk_phase)) * 2.4
			hd_sprite.rotation = sin(_walk_phase) * 0.05
		else:
			_walk_phase += delta * 2.6
			hd_sprite.position.y = lerpf(hd_sprite.position.y, HD_BASE_Y + sin(_walk_phase) * 0.35, 0.2)
			hd_sprite.rotation = lerpf(hd_sprite.rotation, 0.0, 0.25)
		return
	if anim_sprite.sprite_frames == null:
		return
	var anim_name: String = "%s_%s" % ["walk" if moving else "idle", dir_name]
	if anim_sprite.sprite_frames.has_animation(anim_name) and anim_sprite.animation != anim_name:
		anim_sprite.play(anim_name)
