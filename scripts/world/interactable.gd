class_name Interactable
extends Node2D

const HD_BASE_Y: float = -10.0

@export var interactable_id: String = ""
@export var solid: bool = true
@export var collider_size: Vector2 = Vector2(16, 14)
@export var collider_offset: Vector2 = Vector2(0, 2)
@export var trigger_size: Vector2 = Vector2(22, 20)
@export var trigger_offset: Vector2 = Vector2(0, 2)
@export var indicator_offset: Vector2 = Vector2(0, -14)
@export var gentle_breathe: bool = false

@onready var prop_sprite: Sprite2D = $Sprite2D
@onready var hd_sprite: Sprite2D = $HdSprite
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var sparkle_hint: Sprite2D = $SparkleHint
@onready var solid_shape: CollisionShape2D = $SolidBody/CollisionShape2D
@onready var interact_shape: CollisionShape2D = $InteractArea/CollisionShape2D
@onready var indicator: Sprite2D = $Indicator

var _targeted: bool = false
var _time: float = 0.0
var _sprite_frames_path: String = ""
var _hd_sprite_path: String = ""
var _hotspot_only: bool = false
var _default_facing: String = GameConstants.DIRECTION_DOWN


func _ready() -> void:
	indicator.visible = false
	if not EventBus.state_changed.is_connected(_refresh_indicator_texture):
		EventBus.state_changed.connect(_refresh_indicator_texture)
	_apply_visual_and_physics()
	_refresh_indicator_texture()


func setup_from_room_config(cfg: Dictionary, npc_data: Dictionary = {}) -> void:
	interactable_id = String(cfg.get("id", npc_data.get("interactable_id", interactable_id)))
	solid = bool(cfg.get("solid", true))
	collider_size = _arr_to_vec2(cfg.get("collider_size", []), collider_size)
	collider_offset = _arr_to_vec2(cfg.get("collider_offset", []), collider_offset)
	trigger_size = _arr_to_vec2(cfg.get("trigger_size", []), trigger_size)
	trigger_offset = _arr_to_vec2(cfg.get("trigger_offset", []), trigger_offset)
	indicator_offset = _arr_to_vec2(cfg.get("indicator_offset", []), indicator_offset)
	gentle_breathe = bool(cfg.get("gentle_breathe", false))
	_hotspot_only = bool(cfg.get("hotspot_only", false))
	z_index = int(cfg.get("z_index", 0))
	_sprite_frames_path = String(npc_data.get("sprite_frames", ""))
	_hd_sprite_path = String(npc_data.get("hd_sprite", cfg.get("hd_sprite", "")))
	_default_facing = String(npc_data.get("default_facing", GameConstants.DIRECTION_DOWN))
	if is_node_ready():
		_apply_visual_and_physics()
		_refresh_indicator_texture()


func _arr_to_vec2(raw: Variant, fallback: Vector2) -> Vector2:
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 2:
		var arr: Array = raw
		return Vector2(float(arr[0]), float(arr[1]))
	return fallback


func _apply_visual_and_physics() -> void:
	prop_sprite.visible = false
	hd_sprite.visible = false
	anim_sprite.visible = false

	if _hd_sprite_path != "" and ResourceLoader.exists(_hd_sprite_path):
		hd_sprite.visible = true
		hd_sprite.texture = DataManager.load_texture(_hd_sprite_path)
		hd_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hd_sprite.position = Vector2(0.0, HD_BASE_Y)
	elif _sprite_frames_path != "":
		anim_sprite.visible = true
		anim_sprite.sprite_frames = DataManager.load_sprite_frames(_sprite_frames_path)
		anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var idle_name: String = "idle_%s" % _default_facing
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(idle_name):
			anim_sprite.play(idle_name)
	elif not _hotspot_only:
		prop_sprite.visible = true
		var data: Dictionary = DataManager.get_interactable(interactable_id)
		var sprite_path: String = String(data.get("sprite_path", ""))
		prop_sprite.texture = DataManager.load_texture(sprite_path)
		prop_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	sparkle_hint.texture = DataManager.load_texture(GameConstants.INDICATOR_NEW_PATH)
	sparkle_hint.position = indicator_offset * 0.4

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


func _process(delta: float) -> void:
	_time += delta
	if _targeted:
		indicator.position = indicator_offset + Vector2(0.0, sin(_time * 6.0) * 1.6)
	if gentle_breathe and prop_sprite.visible:
		var breath: float = 1.0 + sin(_time * 2.6) * 0.03
		prop_sprite.scale = Vector2(1.0, breath)
	if hd_sprite.visible:
		hd_sprite.position.y = HD_BASE_Y + sin(_time * 2.4) * 0.35
	if sparkle_hint.visible:
		sparkle_hint.modulate.a = 0.42 + 0.35 * sin(_time * 3.8)


func set_targeted(active: bool) -> void:
	_targeted = active
	indicator.visible = active
	_refresh_indicator_texture()


func _refresh_indicator_texture() -> void:
	if interactable_id == "":
		return
	var summary: Dictionary = GameState.get_interactable_summary(interactable_id)
	var is_done: bool = bool(summary.get("is_exhausted", false))
	var path: String = GameConstants.INDICATOR_DONE_PATH if is_done else GameConstants.INDICATOR_NEW_PATH
	indicator.texture = DataManager.load_texture(path)
	sparkle_hint.visible = _hotspot_only and (not is_done) and (not _targeted)


func interact() -> void:
	if interactable_id == "":
		return
	var resolved: Dictionary = GameState.resolve_default_interaction(interactable_id)
	if resolved.is_empty():
		return
	var entry: Dictionary = resolved.get("entry", {})
	var payload: Dictionary = {
		"lines": entry.get("lines", []),
		"choices": entry.get("choices", []),
		"actions": entry.get("actions", []),
		"meta": {
			"type": GameConstants.META_TYPE_INTERACTABLE,
			"interactable_id": interactable_id,
			"display_name": String(resolved.get("display_name", interactable_id)),
			"stage_index": int(resolved.get("stage_index", 0)),
			"total_stages": int(resolved.get("total_stages", 1)),
		},
	}
	EventBus.dialogue_requested.emit(payload)
