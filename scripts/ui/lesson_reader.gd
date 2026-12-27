class_name LessonReader
extends Control

signal closed

const ROWS := 11
const PAPER := preload("res://assets/sprites/ui/field_journal.png")

var _chapter: Label
var _title: Label
var _body: Label
var _image: TextureRect
var _counter: Label
var _progress: Label
var _previous: Button
var _next: Button
var _rows: Array[Button] = []
var _groups: Dictionary = {}
var _category: String
var _id: String
var _page: int
var _first: int
var _commands := MenuCommands.new(GameConstants.UIMode.JOURNAL)


func _ready() -> void:
	var background := TextureRect.new()
	background.texture = PAPER
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label("旅途教学", Rect2(32, 39, 270, 60), 40)
	_progress = _label("", Rect2(35, 103, 264, 40), 20)
	_command("←", Rect2(34, 161, 50, 48), _switch_group.bind(-1))
	_chapter = _label("", Rect2(83, 161, 169, 48), 23)
	_command("→", Rect2(250, 161, 50, 48), _switch_group.bind(1))
	for i: int in ROWS:
		var row: Button = _command("", Rect2(29, 226 + 53 * i, 280, 49), _pick.bind(i))
		_rows.append(row)
	_command("返回  X", Rect2(69, 847, 194, 51), closed.emit)
	_title = _label("", Rect2(395, 48, 563, 69), 37)
	_image = TextureRect.new()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.position = Vector2(388, 152)
	_image.size = Vector2(620, 420)
	add_child(_image)
	_body = _label("", Rect2(391, 588, 612, 202), 24)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.theme_type_variation = &"Label"
	_body.add_theme_color_override("font_color", Color("43281c"))
	_body.add_theme_constant_override("line_spacing", 7)
	_previous = _command("←  上一页", Rect2(390, 829, 183, 55), _turn.bind(-1))
	_counter = _label("", Rect2(572, 829, 221, 55), 22)
	_next = _command("下一页  →", Rect2(797, 829, 196, 55), _turn.bind(1))


func _label(caption: String, box: Rect2, pixels: int) -> Label:
	var item := Label.new()
	add_child(item)
	item.theme_type_variation = &"InkTitle"
	item.add_theme_font_size_override("font_size", pixels)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.position = box.position
	item.size = box.size
	item.text = caption
	return item


func _command(caption: String, box: Rect2, action: Callable) -> Button:
	var button := Button.new()
	add_child(button)
	button.theme_type_variation = &"IndexEntry"
	button.position = box.position
	button.size = box.size
	button.add_theme_font_size_override("font_size", 22)
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_commands.bind_button(button, action)
	return button


func refresh(lesson_id: String = "") -> void:
	_groups.clear()
	var progress: Dictionary = GameState.lesson_index()
	for chapter: String in LessonBook.CHAPTERS:
		for id: String in progress.entries:
			if DataManager.tutorials[id].chapter == chapter:
				_groups.get_or_add(chapter, []).append(id)
	if _groups.is_empty():
		return
	_id = progress.last if progress.last in progress.entries else progress.entries.front()
	if lesson_id in progress.entries:
		_id = lesson_id
	_category = DataManager.tutorials[_id].chapter
	_display(_id, progress.pages.get(_id, 0))


func _display(id: String, page: int) -> void:
	if not GameState.read_lesson(id, page):
		return
	_commands.invalidate()
	_id = id
	_page = page
	var entry: Dictionary = DataManager.tutorials[id]
	var leaf: Dictionary = entry.pages[_page]
	_title.text = entry.title
	_chapter.text = _category
	_body.text = leaf.text
	_image.texture = DataManager.load_texture(leaf.image) if ResourceLoader.exists(leaf.image) else null
	var shrink: bool = _image.texture and (_image.texture.get_width() > _image.size.x or _image.texture.get_height() > _image.size.y)
	_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if shrink else CanvasItem.TEXTURE_FILTER_NEAREST
	_counter.text = "%d  /  %d" % [_page + 1, entry.pages.size()]
	_previous.visible = _page > 0
	_next.visible = _page < entry.pages.size() - 1
	var state: Dictionary = GameState.lesson_index()
	_progress.text = "已读  %d / %d" % [state.read.size(), state.entries.size()]
	var ids: Array = _groups[_category]
	_first = clampi(ids.find(id) - floori(ROWS * 0.5), 0, maxi(0, ids.size() - ROWS))
	for i: int in _rows.size():
		var button: Button = _rows[i]
		button.visible = i + _first < ids.size()
		if button.visible:
			var key: String = ids[i + _first]
			button.theme_type_variation = &"IndexChosen" if key == id else &"IndexEntry"
			button.text = ("" if key in state.read else "· ") + DataManager.tutorials[key].title


func _pick(index: int) -> void:
	var ids: Array = _groups[_category]
	if _first + index < ids.size():
		var key: String = ids[_first + index]
		_display(key, GameState.lesson_index().pages.get(key, 0))


func _switch_group(step: int, last: bool = false) -> void:
	var names: Array = _groups.keys()
	_category = names[posmod(names.find(_category) + step, names.size())]
	_first = 0
	_pick(_groups[_category].size() - 1 if last else 0)


func _turn(step: int) -> void:
	_display(_id, _page + step)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_PATH_ACTION):
		_switch_group(-1 if event is InputEventKey and event.shift_pressed else 1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
		_turn(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT) or event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_turn(1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP) or event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		var ids: Array = _groups[_category]
		var step: int = -1 if event.is_action_pressed(GameConstants.ACTION_MOVE_UP) else 1
		var target: int = ids.find(_id) + step
		if target < 0 or target >= ids.size():
			_switch_group(step, step < 0)
		else:
			_pick(target - _first)
