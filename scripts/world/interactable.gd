class_name Interactable
extends Node2D

@export var interactable_id: String = ""
@export var solid: bool = true
@export var collider_size: Vector2 = Vector2(24, 18)
@export var collider_offset: Vector2 = Vector2(0, -2)
@export var trigger_size: Vector2 = Vector2(36, 32)
@export var trigger_offset: Vector2 = Vector2(0, -2)
@export var indicator_offset: Vector2 = Vector2(0, -44)
@export var gentle_breathe: bool = false

@onready var prop_sprite: Sprite2D = $Sprite2D
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var sparkle_hint: Sprite2D = $SparkleHint
@onready var solid_shape: CollisionShape2D = $SolidBody/CollisionShape2D
@onready var interact_shape: CollisionShape2D = $InteractArea/CollisionShape2D
@onready var indicator: Sprite2D = $Indicator

const WIND_POINTER: PackedScene = preload("res://scenes/entities/wind_pointer.tscn")

var _needle: Sprite2D
var _turn: Tween
var _direction: int = -1
var _original_path: String
var _variant_path: String
var _variant_flag: String
var preview_variant: bool = false:
	set(value):
		preview_variant = value
		_refresh_indicator_texture()
var _targeted: bool = false
var _time: float = 0.0
var _sprite_frames_path: String = ""
var _override_sprite_path: String = ""
var _hotspot_only: bool = false
var _anchor_bottom: bool = true
var _default_facing: String = GameConstants.DIRECTION_DOWN


func _enter_tree() -> void:
	EventBus.state_changed.connect(_refresh_indicator_texture)


func _exit_tree() -> void:
	EventBus.state_changed.disconnect(_refresh_indicator_texture)
	_targeted = false
	_time = 0.0
	if indicator != null:
		indicator.visible = false
		indicator.position = indicator_offset
		prop_sprite.scale = Vector2.ONE
		sparkle_hint.modulate.a = 1.0


func _ready() -> void:
	indicator.visible = false
	_apply_visual_and_physics()
	_refresh_indicator_texture()


func _draw_ledger() -> void:
	prop_sprite.draw_texture_rect(preload("res://assets/sprites/market/houses/ledger.png"), Rect2(-21, -23, 42, 31), false)


func _draw_oilpaper() -> void:
	prop_sprite.draw_rect(Rect2(9, -23, 17, 16), Color("f8d588"))
	prop_sprite.draw_line(Vector2(12, -22), Vector2(12, -8), Color("a4714d"))
	prop_sprite.draw_rect(Rect2(17, -19, 6, 6), Color("985036"))
	prop_sprite.draw_rect(Rect2(19, -17, 3, 3), Color("ffec64"))
	prop_sprite.draw_line(Vector2(6, -12), Vector2(18, -12), Color("ab5033"))


func setup_from_room_config(cfg: Dictionary, npc_data: Dictionary = {}) -> void:
	interactable_id = String(cfg.get("id", npc_data.get("interactable_id", interactable_id)))
	solid = bool(cfg.get("solid", true))
	collider_size = MapGeometry.vector(cfg.get("collider_size"), collider_size)
	collider_offset = MapGeometry.vector(cfg.get("collider_offset"), collider_offset)
	trigger_size = MapGeometry.vector(cfg.get("trigger_size"), trigger_size)
	trigger_offset = MapGeometry.vector(cfg.get("trigger_offset"), trigger_offset)
	indicator_offset = MapGeometry.vector(cfg.get("indicator_offset"), indicator_offset)
	gentle_breathe = bool(cfg.get("gentle_breathe", false))
	_hotspot_only = bool(cfg.get("hotspot_only", false))
	_anchor_bottom = bool(cfg.get("anchor_bottom", true))
	_override_sprite_path = String(cfg.get("sprite_path", ""))
	z_index = int(cfg.get("z_index", 0))
	_sprite_frames_path = String(npc_data.get("sprite_frames", ""))
	if _sprite_frames_path != "":
		indicator_offset.y = minf(-56.0, indicator_offset.y) * MapGeometry.PERSON_SCALE
	_default_facing = String(npc_data.get("default_facing", GameConstants.DIRECTION_DOWN))
	if is_node_ready():
		_apply_visual_and_physics()
		_refresh_indicator_texture()


func _apply_visual_and_physics() -> void:
	if interactable_id == "gate_milestone" and not prop_sprite.draw.is_connected(_draw_ledger):
		prop_sprite.draw.connect(_draw_ledger)
	if interactable_id == "raine_desk" and not prop_sprite.draw.is_connected(_draw_oilpaper):
		prop_sprite.draw.connect(_draw_oilpaper)
	prop_sprite.visible = false
	anim_sprite.visible = false

	if _sprite_frames_path != "":
		anim_sprite.visible = true
		anim_sprite.sprite_frames = DataManager.load_sprite_frames(_sprite_frames_path)
		MapGeometry.fit_person(anim_sprite)
		var idle_name: String = "idle_%s" % _default_facing
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(idle_name):
			anim_sprite.play(idle_name)
	elif not _hotspot_only:
		prop_sprite.visible = true
		var data: Dictionary = DataManager.interactables.get(interactable_id, {})
		var sprite_path: String = _override_sprite_path if _override_sprite_path != "" else String(data.get("sprite_path", ""))
		var variant: Dictionary = data.get("sprite_variant", {})
		if not variant.is_empty():
			_original_path = sprite_path
			_variant_flag = variant.flag
			_variant_path = variant.path
		if data.has("wind_dial"):
			_needle = WIND_POINTER.instantiate() as Sprite2D
			add_child(_needle)
		var tex: Texture2D = DataManager.load_texture(sprite_path)
		prop_sprite.texture = tex
		prop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if tex != null and _anchor_bottom:
			prop_sprite.offset = Vector2(0.0, -float(tex.get_height()) * 0.5 + 8.0)
		else:
			prop_sprite.offset = Vector2.ZERO

	sparkle_hint.texture = DataManager.load_texture(GameConstants.INDICATOR_NEW_PATH)
	sparkle_hint.position = indicator_offset * 0.6

	var s_rect := RectangleShape2D.new()
	s_rect.size = collider_size
	solid_shape.shape = s_rect
	solid_shape.position = collider_offset
	solid_shape.disabled = not solid

	var t_rect := RectangleShape2D.new()
	t_rect.size = trigger_size
	interact_shape.shape = t_rect
	interact_shape.position = trigger_offset

	indicator.position = indicator_offset
	indicator.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func face_towards(world_pos: Vector2) -> void:
	if not anim_sprite.visible or anim_sprite.sprite_frames == null:
		return
	var diff: Vector2 = world_pos - global_position
	var dir: String = GameConstants.DIRECTION_DOWN
	if absf(diff.x) > absf(diff.y):
		dir = GameConstants.DIRECTION_RIGHT if diff.x > 0.0 else GameConstants.DIRECTION_LEFT
	else:
		dir = GameConstants.DIRECTION_DOWN if diff.y > 0.0 else GameConstants.DIRECTION_UP
	var anim_name: String = "idle_%s" % dir
	if anim_sprite.sprite_frames.has_animation(anim_name):
		anim_sprite.play(anim_name)


func _process(delta: float) -> void:
	_time += delta
	if _targeted:
		indicator.visible = GameState.ui_mode != GameConstants.UIMode.DIALOGUE
		indicator.position = indicator_offset + Vector2(0.0, sin(_time * 6.0) * 2.2)
	if gentle_breathe and prop_sprite.visible:
		var breath: float = 1.0 + sin(_time * 2.6) * 0.03
		prop_sprite.scale = Vector2(1.0, breath)
	if sparkle_hint.visible:
		sparkle_hint.modulate.a = 0.42 + 0.35 * sin(_time * 3.8)


func is_targeted() -> bool:
	return _targeted


func set_targeted(active: bool) -> void:
	_targeted = active
	indicator.visible = active
	_refresh_indicator_texture()


func _refresh_indicator_texture() -> void:
	if interactable_id.is_empty() or not is_inside_tree() or is_queued_for_deletion():
		return
	if _needle != null:
		_point_dial(GameState.wind_direction(interactable_id))
	if not _variant_flag.is_empty():
		var desired: String = _variant_path if preview_variant or GameState.has_flag(_variant_flag) else _original_path
		if prop_sprite.texture.resource_path != desired:
			prop_sprite.texture = DataManager.load_texture(desired)
			if _anchor_bottom:
				prop_sprite.offset.y = -prop_sprite.texture.get_height() * 0.5 + 8.0
	var summary: Dictionary = GameState.get_interactable_summary(interactable_id)
	var is_done: bool = bool(summary.get("is_exhausted", false))
	var path: String = GameConstants.INDICATOR_DONE_PATH if is_done else GameConstants.INDICATOR_NEW_PATH
	indicator.texture = DataManager.load_texture(path)
	sparkle_hint.visible = _hotspot_only and (not is_done) and (not _targeted)


func _point_dial(direction: int) -> void:
	if direction == _direction:
		return
	var quarter: float = TAU / GameConstants.WIND_DIRECTIONS.size()
	if _turn != null:
		_turn.kill()
	if _direction < 0:
		_needle.rotation = direction * quarter
	else:
		_needle.rotation = _direction * quarter
		_turn = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_turn.tween_property(_needle, "rotation", (_direction + 1) * quarter, 0.18)
	_direction = direction


func interact() -> void:
	if interactable_id == "":
		return
	if _needle != null:
		GameState.turn_wind_dial(interactable_id)
		return
	var resolved: Dictionary = GameState.resolve_default_interaction(interactable_id)
	if resolved.is_empty():
		return
	var entry: Dictionary = resolved.get("entry", {})
	var payload: Dictionary = {
		"lines": entry.get("lines", []),
		"choices": entry.get("choices", []),
		"actions": entry.get("actions", []),
		"staging": entry.get("staging", {}),
		"meta": {
			"type": GameConstants.META_TYPE_INTERACTABLE,
			"interactable_id": interactable_id,
			"display_name": String(resolved.get("display_name", interactable_id)),
			"stage_index": int(resolved.get("stage_index", 0)),
			"total_stages": int(resolved.get("total_stages", 1)),
		},
	}
	if resolved.has("morning"):
		payload.meta = {"type": GameConstants.META_TYPE_DIALOGUE, "morning": resolved.morning,
			"interactable_id": interactable_id, "title": resolved.get("chapter", "")}
	elif not String(resolved.get("chapter", "")).is_empty():
		payload.meta = {"type": GameConstants.META_TYPE_DIALOGUE, "milestone": true, "title": resolved.chapter}
	elif resolved.has("tale"):
		payload.meta = {
			"type": GameConstants.META_TYPE_DIALOGUE, "tale": resolved.tale,
			"title": "✦ %s　%d / %d" % [resolved.display_name, resolved.stage_index + 1, resolved.total_stages]
		}
	if entry.get("choice_detail", false):
		payload["choice_detail"] = prop_sprite.texture
	EventBus.dialogue_requested.emit(payload)
