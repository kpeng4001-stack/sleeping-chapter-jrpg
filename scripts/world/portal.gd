class_name MapPortal
extends Area2D

@onready var _waypost: Label = $Waypost
@onready var sprite: Sprite2D = $Sprite2D
@onready var shape_node: CollisionShape2D = $CollisionShape2D

var target_room: String = ""
var target_spawn: String = GameConstants.DEFAULT_SPAWN_KEY
var _requires_flag: String
var _blocked_dialogue: String


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup_from_config(cfg: Dictionary) -> void:
	target_room = String(cfg.get("target_room", ""))
	target_spawn = String(cfg.get("target_spawn", GameConstants.DEFAULT_SPAWN_KEY))
	_requires_flag = cfg.get("requires_flag", "")
	_blocked_dialogue = cfg.get("blocked_dialogue", "")
	_waypost.visible = cfg.get("show_label", false)
	if _waypost.visible:
		_waypost.text = cfg.label
		_waypost.reset_size()
		_waypost.position = Vector2(-floorf(_waypost.size.x * 0.5), -_waypost.size.y - 6)
	var sprite_path: String = String(cfg.get("sprite_path", ""))
	if sprite_path != "":
		sprite.texture = DataManager.load_texture(sprite_path)
	var rect := RectangleShape2D.new()
	rect.size = MapGeometry.vector(cfg.get("size"), Vector2(24.0, 16.0))
	shape_node.shape = rect


func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion() or not GameState.can_player_move():
		return
	if body is Player and target_room != "":
		var player_shape: CollisionShape2D = body.body_shape
		if not shape_node.shape.collide(shape_node.global_transform, player_shape.shape, player_shape.global_transform):
			return
		var reminder: String = GameState.departure_reminder(target_room)
		if not reminder.is_empty():
			body.stop_pointer()
			EventBus.toast_requested.emit(reminder, GameConstants.TOAST_INFO)
			return
		if not _requires_flag.is_empty() and not GameState.has_flag(_requires_flag):
			EventBus.dialogue_id_requested.emit(_blocked_dialogue)
			return
		var visit: Dictionary = DataManager.town.visit(target_room, GameState.day_minute())
		if not visit.is_empty() and visit.hosts.is_empty():
			var when: String = ("明日 " if visit.tomorrow else "") + TownSchedule.clock(visit.next)
			EventBus.toast_requested.emit("暂不接待　·　" + when + " 再来吧", GameConstants.TOAST_INFO)
			return
		EventBus.room_transition_requested.emit(target_room, target_spawn)
