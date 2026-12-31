class_name TrailGuide
extends Control

signal read_requested(id: String)

const PIN := preload("res://assets/sprites/ui/atlas_pin.svg")
const PAPER := Rect2(584, 114, 478, 92)
const INK := Color("402619")
const RUST := Color("942f18")

@onready var body: Label = $Body
@onready var _read: Button = $Read

var project: Callable
var lesson_id: String = ""
var target: Vector2
var _via: Vector2
var _tip: Dictionary = {}
var _near: bool
var _age: float = 0.0
var _point_at: Vector2
var _feet: Vector2
var _first_read: bool
var _covered: bool


func _ready() -> void:
	visibility_changed.connect(_visibility)
	_read.pressed.connect(_open)
	$Fold.pressed.connect(fold)
	body.add_theme_color_override("font_color", INK)
	_visibility()


func _visibility() -> void:
	set_process(is_visible_in_tree())


func present(entry: Dictionary, focus: String, covered: bool) -> void:
	_covered = covered
	if entry.is_empty():
		hide()
		return
	if lesson_id != entry.id:
		_age = 0.0
	lesson_id = entry.id
	_tip = entry.tip
	target = entry.position
	_via = Vector2(_tip.via[0], _tip.via[1]) if _tip.has("via") else Vector2.INF
	_first_read = GameState.lesson_index().last.is_empty()
	_read.text = "图解 F1" if _first_read else "看图解"
	update_target(focus)
	show()
	_project()


func update_target(id: String) -> void:
	if _tip.is_empty():
		return
	_near = id == _tip.target and _tip.has("near")
	body.text = _tip.near if _near else _tip.text
	queue_redraw()


func shortcut() -> String:
	return lesson_id if is_visible_in_tree() and _first_read else ""


func _open() -> void:
	if is_visible_in_tree() and GameState.can_player_move() and lesson_id == GameState.field_lesson().get("id"):
		read_requested.emit(lesson_id)


func fold() -> bool:
	if not is_visible_in_tree() or not GameState.dismiss_field_lesson(lesson_id):
		return false
	hide()
	EventBus.sfx_requested.emit("page_turn", -8.0)
	return true


func _process(delta: float) -> void:
	_age += delta
	_project()
	queue_redraw()


func _project() -> void:
	if not project.is_valid():
		return
	var view: Vector4 = project.call(target, _via)
	_point_at = Vector2(view.x, view.y)
	_feet = Vector2(view.z, view.w)
	var clear: bool = not _covered and (_feet.y > PAPER.end.y + 112 or _feet.x < PAPER.position.x - 48)
	if body.visible != clear:
		body.visible = clear
		_read.visible = clear
		$Fold.visible = clear


func _draw() -> void:
	if _tip.is_empty() or not project.is_valid():
		return
	if not _tip.get("quiet", false):
		_point(_point_at)
	if not body.visible:
		return
	draw_style_box(get_theme_stylebox("panel", "Postcard"), PAPER)
	draw_texture_rect(PIN, Rect2(600, 125, 24, 28), false)
	draw_string(get_theme_font("font", "InkTitle"), Vector2(630, 147), _tip.heading, HORIZONTAL_ALIGNMENT_LEFT, 248, 18, RUST)


func _point(at: Vector2) -> void:
	var y: float = clampf(at.y - 48, 282, 770)
	if at.x < 69:
		TrailMark.paint(self, Vector2(26, y), "←", _age, Vector2.LEFT)
	elif at.x > 1011:
		TrailMark.paint(self, Vector2(1054, y), "→", _age, Vector2.RIGHT)
	elif at.y < 248:
		TrailMark.paint(self, Vector2(at.x, 251), "↑", _age, Vector2.UP)
	elif _tip.has("near") and at.y < 816:
		var mark: String = "Z" if _near else "!"
		if at.x < 545:
			TrailMark.paint(self, Vector2(at.x + 48, y), mark, _age, Vector2.LEFT)
		else:
			TrailMark.paint(self, Vector2(at.x - 48, y), mark, _age, Vector2.RIGHT)
	else:
		var tip := Vector2(at.x, clampf(at.y - 26, 321, 804))
		if absf(tip.x - _feet.x) < 68 and tip.y - _feet.y < 81:
			if tip.x < 540:
				TrailMark.paint(self, tip + Vector2(65, 0), "←", _age, Vector2.LEFT)
			else:
				TrailMark.paint(self, tip - Vector2(65, 0), "→", _age, Vector2.RIGHT)
		else:
			TrailMark.paint(self, tip, "↓", _age)
