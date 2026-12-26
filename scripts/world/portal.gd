class_name MapPortal
extends Area2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var shape_node: CollisionShape2D = $CollisionShape2D

var target_room: String = ""
var target_spawn: String = GameConstants.DEFAULT_SPAWN_KEY
var _requires_flag: String
var _blocked_dialogue: String
var _cooldown: float = 0.45


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)


func setup_from_config(cfg: Dictionary) -> void:
	target_room = String(cfg.get("target_room", ""))
	target_spawn = String(cfg.get("target_spawn", GameConstants.DEFAULT_SPAWN_KEY))
	_requires_flag = cfg.get("requires_flag", "")
	_blocked_dialogue = cfg.get("blocked_dialogue", "")
	if cfg.get("show_label", false):
		var label: Label = Label.new()
		label.text = cfg.label
		label.theme = preload("res://assets/themes/jrpg_theme.tres")
		label.theme_type_variation = &"ExitLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(-44, -26)
		label.size = Vector2(88, 22)
		label.z_index = 21
		add_child(label)
	var sprite_path: String = String(cfg.get("sprite_path", ""))
	if sprite_path != "":
		sprite.texture = DataManager.load_texture(sprite_path)
	var raw_size: Variant = cfg.get("size", [24, 16])
	var rect := RectangleShape2D.new()
	if typeof(raw_size) == TYPE_ARRAY and (raw_size as Array).size() >= 2:
		var arr: Array = raw_size
		rect.size = Vector2(float(arr[0]), float(arr[1]))
	else:
		rect.size = Vector2(24.0, 16.0)
	shape_node.shape = rect


func _on_body_entered(body: Node2D) -> void:
	if _cooldown > 0.0 or not GameState.can_player_move():
		return
	if body is Player and target_room != "":
		_cooldown = 0.6
		if not _requires_flag.is_empty() and not GameState.has_flag(_requires_flag):
			EventBus.dialogue_id_requested.emit(_blocked_dialogue)
			return
		var visit: Dictionary = DataManager.town.visit(target_room, GameState.day_minute())
		if not visit.is_empty() and visit.hosts.is_empty():
			var when: String = ("明日 " if visit.tomorrow else "") + TownSchedule.clock(visit.next)
			EventBus.toast_requested.emit("暂不接待　·　" + when + " 再来吧", GameConstants.TOAST_INFO)
			return
		EventBus.room_transition_requested.emit(target_room, target_spawn)
