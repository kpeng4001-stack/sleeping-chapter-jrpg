class_name DialogueLog
extends Control

const MAX_ENTRIES := 64
const SCROLL_STEP := 72

var _entries: Array[Dictionary] = []
var _panel: PanelContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _count: Label
var _close_btn: Button
var _empty: Label
var _footer: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Color("120a07b8")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"Folio"
	_panel.material = preload("res://assets/themes/atlas_inlay.tres")
	_panel.position = Vector2(104.0, 82.0)
	_panel.size = Vector2(872.0, 776.0)
	add_child(_panel)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 28)
	pad.add_theme_constant_override("margin_right", 28)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(pad)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	pad.add_child(vbox)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)
	var heading := Label.new()
	heading.theme_type_variation = &"InkTitle"
	heading.add_theme_font_size_override("font_size", 30)
	heading.text = "对话记录"
	header.add_child(heading)
	_count = Label.new()
	_count.theme_type_variation = &"PostHint"
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	header.add_child(_count)
	_close_btn = Button.new()
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_btn.custom_minimum_size = Vector2(124.0, 40.0)
	_close_btn.theme_type_variation = &"ParchmentAction"
	_close_btn.pressed.connect(close)
	header.add_child(_close_btn)
	_close_btn.text = "返回  [X]"
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = Color("b07a3c9e")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(rule)
	_empty = Label.new()
	_empty.theme_type_variation = &"InkNote"
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty.text = "眼下还没有可翻看的对白。"
	_empty.visible = false
	vbox.add_child(_empty)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list)
	_footer = Label.new()
	_footer.theme_type_variation = &"PostHint"
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_footer)
	EventBus.input_device_changed.connect(_refresh_prompts.unbind(1))
	_refresh_prompts()


func _refresh_prompts() -> void:
	var gp: bool = GameState.gamepad_mode
	_close_btn.text = "返回  " + InputPrompts.bracket(GameConstants.ACTION_CANCEL, gp)
	_footer.text = "↑↓ 翻阅   ·   R3 / B 返回对白" if gp else "↑↓ / 滚轮翻阅   ·   L / X / 右键返回对白"


func is_open() -> bool:
	return visible


func count() -> int:
	return _entries.size()


func clear() -> void:
	_entries.clear()
	if visible:
		close()


func record(scene: String, speaker: String, text: String, party: bool) -> void:
	var cleaned: String = text.strip_edges()
	if cleaned.is_empty():
		return
	var entry: Dictionary = {"scene": scene, "speaker": speaker, "text": cleaned, "party": party}
	if not _entries.is_empty() and _entries.back() == entry:
		return
	_entries.append(entry)
	if _entries.size() > MAX_ENTRIES:
		_entries.pop_front()


func open() -> void:
	if visible or _entries.is_empty():
		return
	_rebuild()
	visible = true
	EventBus.sfx_requested.emit("page_turn", -8.0)
	_scroll_to_bottom.call_deferred()


func close() -> void:
	if not visible:
		return
	visible = false
	EventBus.sfx_requested.emit("cancel", -8.0)


func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if event.is_action_pressed(GameConstants.ACTION_CANCEL) or event.is_action_pressed(GameConstants.ACTION_DIALOGUE_LOG):
		close()
		return true
	if event.is_action_pressed(GameConstants.ACTION_MOVE_UP, true):
		scroll_by(-SCROLL_STEP)
		return true
	if event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN, true):
		scroll_by(SCROLL_STEP)
		return true
	return true


func scroll_by(delta: int) -> void:
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	var upper: float = maxf(0.0, bar.max_value - bar.page)
	_scroll.scroll_vertical = clampi(_scroll.scroll_vertical + delta, 0, int(ceilf(upper)))


func _scroll_to_bottom() -> void:
	if not is_inside_tree():
		return
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	_scroll.scroll_vertical = int(ceilf(bar.max_value))


func _rebuild() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_count.text = "共 %d 句" % _entries.size()
	_empty.visible = _entries.is_empty()
	_scroll.visible = not _entries.is_empty()
	var last_scene: String = ""
	for entry: Dictionary in _entries:
		var scene: String = String(entry.scene)
		if not scene.is_empty() and scene != last_scene:
			last_scene = scene
			var tag := Label.new()
			tag.theme_type_variation = &"SceneTag"
			tag.text = scene
			_list.add_child(tag)
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		_list.add_child(row)
		var speaker: String = String(entry.speaker)
		if not speaker.is_empty():
			var name_label := Label.new()
			name_label.theme_type_variation = &"InkTitle"
			name_label.add_theme_font_size_override("font_size", 19)
			name_label.add_theme_color_override("font_color", Color("922e14") if entry.party else Color("17574b"))
			name_label.text = speaker
			row.add_child(name_label)
		var body := Label.new()
		body.theme_type_variation = &"InkNote"
		body.add_theme_font_size_override("font_size", 20)
		body.add_theme_color_override("font_color", Color("291f17") if not speaker.is_empty() else Color("4d3625"))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.text = String(entry.text)
		row.add_child(body)
		var sep := ColorRect.new()
		sep.custom_minimum_size = Vector2(0.0, 1.0)
		sep.color = Color("b07a3c42")
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list.add_child(sep)
