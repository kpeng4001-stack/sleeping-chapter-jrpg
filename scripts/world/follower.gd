class_name Follower
extends Node2D

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D

var leader: Player = null
var follow_distance: float = GameConstants.FOLLOWER_FOLLOW_DIST
var _phase: float = 0.0
var _last_dir: String = GameConstants.DIRECTION_DOWN


func _ready() -> void:
	MapGeometry.fit_person(anim_sprite)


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
		position = leader.position + Vector2(-34.0, 3.0)
		_last_dir = leader.facing_dir
	_phase = MapGeometry.pose(anim_sprite, _last_dir)


func _physics_process(delta: float) -> void:
	if not visible or leader == null or not is_instance_valid(leader):
		return
	var target_pos: Vector2 = _sample_target_pos()
	var diff: Vector2 = target_pos - position
	var dist: float = diff.length()
	if dist > 0.1:
		var step: float = minf(dist, maxf(GameConstants.PLAYER_RUN_SPEED, dist * 9.0) * delta)
		position += diff.normalized() * step
		_last_dir = _dir_from_vec(diff)
		_phase = MapGeometry.pose(anim_sprite, _last_dir, step, leader.is_sprinting, _phase)
	else:
		_phase = MapGeometry.pose(anim_sprite, _last_dir)


func _sample_target_pos() -> Vector2:
	var pts: Array[Vector2] = leader.path_points
	if pts.size() < 2:
		return position
	var acc: float = leader.position.distance_to(pts[0])
	for i in range(pts.size() - 1):
		var seg_len: float = pts[i].distance_to(pts[i + 1])
		if acc + seg_len >= follow_distance:
			var remain: float = follow_distance - acc
			var t: float = clampf(remain / maxf(seg_len, 0.001), 0.0, 1.0)
			return pts[i].lerp(pts[i + 1], t)
		acc += seg_len
	var start: Vector2 = pts[pts.size() - 1]
	return start + (position - start).limit_length(maxf(0.0, follow_distance - acc))


func _dir_from_vec(vec: Vector2) -> String:
	if absf(vec.x) > absf(vec.y):
		return GameConstants.DIRECTION_RIGHT if vec.x > 0.0 else GameConstants.DIRECTION_LEFT
	return GameConstants.DIRECTION_DOWN if vec.y > 0.0 else GameConstants.DIRECTION_UP
