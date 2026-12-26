class_name Follower
extends Node2D

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D

var leader: Player = null
var follow_distance: float = GameConstants.FOLLOWER_FOLLOW_DIST
var _last_dir: String = GameConstants.DIRECTION_DOWN


func _ready() -> void:
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure_character(char_id: String, target_leader: Player, _spacing: int = GameConstants.FOLLOWER_TRAIL_SPACING) -> void:
	leader = target_leader
	if char_id == "":
		visible = false
		return
	visible = true
	var ch: Dictionary = DataManager.get_character(char_id)
	var frames_path: String = String(ch.get("sprite_frames", ""))
	if frames_path != "":
		anim_sprite.sprite_frames = DataManager.load_sprite_frames(frames_path)
	if leader != null:
		position = leader.position + Vector2(-24.0, 2.0)
		_last_dir = leader.facing_dir
	_play_anim(false, false, _last_dir)


func _physics_process(delta: float) -> void:
	if not visible or leader == null or not is_instance_valid(leader):
		return
	var target_pos: Vector2 = _sample_target_pos()
	var diff: Vector2 = target_pos - position
	var dist: float = diff.length()
	if dist > 2.2:
		var step: float = minf(dist, maxf(GameConstants.PLAYER_RUN_SPEED, dist * 9.0) * delta)
		position += diff.normalized() * step
		_last_dir = _dir_from_vec(diff)
		_play_anim(true, leader.is_sprinting, _last_dir)
	else:
		_play_anim(false, false, _last_dir)


func _sample_target_pos() -> Vector2:
	var pts: Array[Vector2] = leader.path_points
	if pts.size() < 2:
		return position
	var acc: float = 0.0
	for i in range(pts.size() - 1):
		var seg_len: float = pts[i].distance_to(pts[i + 1])
		if acc + seg_len >= follow_distance:
			var remain: float = follow_distance - acc
			var t: float = clampf(remain / maxf(seg_len, 0.001), 0.0, 1.0)
			return pts[i].lerp(pts[i + 1], t)
		acc += seg_len
	return pts[pts.size() - 1]


func _dir_from_vec(vec: Vector2) -> String:
	if absf(vec.x) > absf(vec.y):
		return GameConstants.DIRECTION_RIGHT if vec.x > 0.0 else GameConstants.DIRECTION_LEFT
	return GameConstants.DIRECTION_DOWN if vec.y > 0.0 else GameConstants.DIRECTION_UP


func _play_anim(moving: bool, running: bool, dir_name: String) -> void:
	if anim_sprite.sprite_frames == null:
		return
	var prefix: String = "idle"
	if moving:
		prefix = "run" if running else "walk"
	var anim_name: String = "%s_%s" % [prefix, dir_name]
	if not anim_sprite.sprite_frames.has_animation(anim_name):
		anim_name = "%s_%s" % ["walk" if moving else "idle", dir_name]
	if anim_sprite.sprite_frames.has_animation(anim_name) and anim_sprite.animation != anim_name:
		anim_sprite.play(anim_name)
