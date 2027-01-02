class_name TitleScreen
extends Control

signal start_requested(replay: bool)
signal continue_requested
signal quit_requested

const ISLAND := preload("res://assets/sprites/ui/star_isle.png")
const STAR := Vector2(768, 172)
const GOLD := Color("f4ca79")
const IVORY := Color("fff4cf")
const INK := Color("121937")

@onready var _quit: ColorRect = $Quit
@onready var _resume: Button = $Options/Continue
@onready var _new: Button = $Options/New
@onready var _replay: Button = $Options/Replay

var _commands := MenuCommands.new(GameConstants.UIMode.TITLE)
var _selected: Button
var _options: Array[Button] = []
var _leaving: bool = false
var _age: float = 0.0
var _shortcut: String


func _ready() -> void:
	for node: Node in $Options.get_children():
		var button: Button = node as Button
		_commands.bind_button(button, _activate.bind(button))
		button.gui_input.connect(_hover.bind(button))
	_commands.bind_button(_quit.get_node("Paper/Stay"), _ask_quit.bind(false))
	_commands.bind_button(_quit.get_node("Paper/Leave"), quit_requested.emit)
	EventBus.input_device_changed.connect(queue_redraw.unbind(1))
	visibility_changed.connect(_on_visibility_changed)
	set_process(false)


func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())


func open(entries: Array[Dictionary], returning: bool = false) -> void:
	_commands.invalidate()
	var has_record: bool = false
	var playable: bool = false
	_shortcut = "查看存档状态"
	for entry: Dictionary in entries:
		if entry.status != GameConstants.SlotStatus.EMPTY:
			has_record = true
		if entry.status == GameConstants.SlotStatus.READY:
			playable = true
			var room: Dictionary = DataManager.get_room(entry.data.current_room_id)
			_shortcut = "选择存档　·　" + room.get("name", "旧旅程")
			break
	_resume.visible = has_record
	_replay.visible = has_record
	_options.clear()
	for node: Node in $Options.get_children():
		if node is Button and node.visible:
			_options.append(node)
	$Options.position.y = 382 if has_record else 438
	_quit.hide()
	if not returning or _selected not in _options:
		_selected = _resume if playable else _new
	_select(_selected, false)
	show()


func _hover(event: InputEvent, button: Button) -> void:
	if GameState.ui_mode == GameConstants.UIMode.TITLE and not _quit.visible and event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_select(button)


func _select(button: Button, audible: bool = true) -> void:
	if button != _selected:
		_commands.invalidate()
	if audible and button != _selected:
		EventBus.sfx_requested.emit("cursor", -10.0)
	_selected = button
	for entry: Button in _options:
		entry.theme_type_variation = &"OpeningChosen" if button == entry else &"OpeningEntry"
	$Hint.text = _shortcut if button == _resume else str(button.get_meta("hint"))
	queue_redraw()


func _step(direction: int) -> void:
	_select(_options[wrapi(_options.find(_selected) + direction, 0, _options.size())])


func _activate(button: Button) -> void:
	if not visible or _quit.visible or button not in _options or GameState.ui_mode != GameConstants.UIMode.TITLE:
		return
	_select(button, false)
	EventBus.sfx_requested.emit("confirm", -9.0)
	if button == _resume:
		continue_requested.emit()
	elif button == _new or button == _replay:
		start_requested.emit(button == _replay)
	elif button == $Options/Settings:
		EventBus.audio_menu_requested.emit()
	else:
		_ask_quit(true)


func exit_pending() -> bool:
	return visible and _quit.visible


func _ask_quit(value: bool) -> void:
	_quit.visible = value
	_choose_exit(false)


func _choose_exit(value: bool) -> void:
	_commands.invalidate()
	_leaving = value
	$Quit/Paper/Leave.theme_type_variation = &"OrderChosen" if value else &"ParchmentAction"
	$Quit/Paper/Stay.theme_type_variation = &"ParchmentAction" if value else &"OrderChosen"


func handle_input(event: InputEvent) -> void:
	var cancel: bool = event.is_action_pressed(GameConstants.ACTION_CANCEL)
	var accept: bool = event.is_action_pressed(GameConstants.ACTION_INTERACT)
	if _quit.visible:
		if cancel or (accept and not _leaving):
			_ask_quit(false)
		elif accept:
			quit_requested.emit()
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
			_choose_exit(event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT))
	elif cancel:
		_ask_quit(true)
	elif accept:
		_activate(_selected)
	elif event.is_action_pressed(GameConstants.ACTION_NEW_GAME):
		_activate(_new)
	elif event.is_action_pressed(GameConstants.ACTION_LOAD_MENU):
		_activate(_resume)
	elif event.is_action_pressed(GameConstants.ACTION_AUDIO_MENU):
		EventBus.audio_menu_requested.emit()
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_step(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_step(1)


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _diamond(at: Vector2, radius: float, tint: Color) -> void:
	var a := Vector2(radius, 0)
	var b := Vector2(0, radius)
	draw_colored_polygon(PackedVector2Array([at - a, at - b, at + a, at + b]), tint)


func _sky() -> void:
	draw_texture_rect(ISLAND, Rect2(Vector2.ZERO, size), false)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(700, 0), Vector2(700, 960), Vector2(0, 960)]), PackedColorArray([Color("080e2b4f"), Color("080e2b00"), Color("080e2b00"), Color("080e2bde")]))
	var flare: float = (sin(_age * 1.5) + 1.0) * 0.5
	draw_circle(STAR, 18 + flare * 12, Color("83eeff", 0.06 + flare * 0.15))
	for i: int in 4:
		var axis := Vector2.RIGHT.rotated(PI * i / 2 + 0.17)
		draw_line(STAR, STAR + axis * (26 + 26 * flare), Color("dcffff", 0.38 * flare), 1.6, true)
	for i: int in 42:
		var fraction: float = fposmod(_age * (0.055 + i % 7 * 0.01) + i * 0.618, 1.0)
		var at := Vector2(fposmod(i * 181.0 + 69 * fraction, 1080.0), fposmod(i * 523.0, 900.0) - 102 * fraction)
		_diamond(at, 0.8 + i % 4 * 0.44, Color(IVORY, sin(fraction * PI) * 0.64))
	for i: int in 14:
		var phase: float = _age * (1.2 + (i % 5) * 0.25) + i * 1.37
		var shimmer: float = maxf(0.0, sin(phase))
		var rx: float = 470.0 + fposmod(i * 113.0, 560.0) + sin(phase * 0.5) * 10.0
		var ry: float = 742.0 + float(i % 7) * 28.0
		var span: float = (14.0 + float(i % 4) * 7.0) * (0.65 + 0.35 * shimmer)
		draw_line(Vector2(rx - span, ry), Vector2(rx + span, ry), Color(GOLD, 0.16 + 0.32 * shimmer), 1.5, true)
	var hint_text: String = $Hint.text
	if not hint_text.is_empty():
		var hint_font: Font = $Hint.get_theme_font("font")
		var hint_size: int = $Hint.get_theme_font_size("font_size")
		var text_w: float = hint_font.get_string_size(hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x
		var mid_x: float = $Hint.position.x + $Hint.size.x * 0.5
		var mid_y: float = $Hint.position.y + $Hint.size.y * 0.5
		var half_w: float = maxf(96.0, text_w * 0.5 + 34.0)
		var wing: float = 36.0
		var half_h: float = 17.0
		var core_col := Color("0a112a96")
		var edge_col := Color("0a112a00")
		draw_polygon(
			PackedVector2Array([Vector2(mid_x - half_w - wing, mid_y - half_h), Vector2(mid_x - half_w, mid_y - half_h), Vector2(mid_x - half_w, mid_y + half_h), Vector2(mid_x - half_w - wing, mid_y + half_h)]),
			PackedColorArray([edge_col, core_col, core_col, edge_col])
		)
		draw_rect(Rect2(mid_x - half_w, mid_y - half_h, half_w * 2.0, half_h * 2.0), core_col)
		draw_polygon(
			PackedVector2Array([Vector2(mid_x + half_w, mid_y - half_h), Vector2(mid_x + half_w + wing, mid_y - half_h), Vector2(mid_x + half_w + wing, mid_y + half_h), Vector2(mid_x + half_w, mid_y + half_h)]),
			PackedColorArray([core_col, edge_col, edge_col, core_col])
		)
		_diamond(Vector2(mid_x - half_w + 10.0, mid_y), 3.0, Color(GOLD, 0.58))
		_diamond(Vector2(mid_x + half_w - 10.0, mid_y), 3.0, Color(GOLD, 0.58))


func _masthead() -> void:
	var font: Font = get_theme_font("font", &"InkTitle")
	var legend: String = DataManager.journey.register.band
	var mid := Vector2(280, 307)
	for i: int in 4:
		var at := Vector2([53, 173, 272, 381][i], [265, 256, 264, 257][i])
		var pixels: int = [120, 92, 109, 94][i]
		draw_string_outline(font, at + Vector2(1, 5), legend[i], HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 8, Color("101536c8"))
		draw_string(font, at + Vector2(0, 3), legend[i], HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color("bc7938"))
		draw_string(font, at, legend[i], HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, IVORY)
	for side: int in [-1, 1]:
		var axis := Vector2(side, 0)
		draw_line(mid + axis * 88, mid + axis * 212, GOLD, 1.2, true)
		_diamond(mid + axis * 88, 4, GOLD)
		_diamond(mid + axis * 100, 2, GOLD)
	draw_string(font, mid + Vector2(-100, 9), "苍 环 大 陆", HORIZONTAL_ALIGNMENT_CENTER, 200, 22, GOLD)


func _draw() -> void:
	if not visible or not _selected or not is_node_ready():
		return
	_sky()
	_masthead()
	var rect := Rect2(_selected.global_position - global_position, _selected.size)
	var center: Vector2 = rect.get_center()
	var left := Vector2(center.x - 154, center.y)
	var right := Vector2(center.x + 154, center.y)
	var inset := Vector2(32, 27)
	draw_colored_polygon(PackedVector2Array([left, left + Vector2(32, -27), right - inset, right, right + Vector2(-32, 27), left + inset]), Color("12234ac5"))
	var key := Vector2(center.x + 94, center.y)
	var gp: bool = GameState.gamepad_mode
	if gp:
		draw_circle(key, 12.0, Color("1a334e", 0.86))
		draw_arc(key, 12.0, 0.0, TAU, 28, Color(GOLD, 0.86), 1.6, true)
	else:
		draw_rect(Rect2(key - Vector2(11, 12), Vector2(22, 24)), Color(GOLD, 0.74), false, 1.5, true)
	draw_string(get_theme_font("font", &"OpeningNote"), key + Vector2(-10, 6), InputPrompts.key(GameConstants.ACTION_INTERACT, gp), HORIZONTAL_ALIGNMENT_CENTER, 20, 16, IVORY)
	for side: int in [-1, 1]:
		var rim: Vector2 = center + Vector2(0, side * 27)
		draw_line(rim - Vector2(123, 0), rim + Vector2(123, 0), Color(GOLD, 0.85), 1.2, true)
		var spot: Vector2 = center + Vector2(side * (134 + sin(_age * 3) * 3), 0)
		_diamond(spot, 8, GOLD)
		_diamond(spot, 4, INK)
		_diamond(spot + Vector2(side * 14, 0), 3, IVORY)
