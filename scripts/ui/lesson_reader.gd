class_name LessonReader
extends Control

signal closed

const ROWS := 8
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
	background.show_behind_parent = true
	background.texture = PAPER
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label("旅途教学", Rect2(32, 36, 270, 58), 38)
	_progress = _label("", Rect2(35, 98, 264, 36), 20)
	_command("◀", Rect2(35, 150, 52, 42), _switch_group.bind(-1), &"ParchmentAction")
	_chapter = _label("", Rect2(88, 150, 158, 42), 22)
	_command("▶", Rect2(248, 150, 52, 42), _switch_group.bind(1), &"ParchmentAction")
	for i: int in ROWS:
		var row: Button = _command("", Rect2(26, 208 + 52 * i, 280, 46), _pick.bind(i))
		_rows.append(row)
	_command("返回  [X]", Rect2(72, 852, 200, 54), closed.emit, &"ParchmentAction")
	_title = _label("", Rect2(386, 44, 520, 66), 36)
	_image = TextureRect.new()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.position = Vector2(392, 146)
	_image.size = Vector2(612, 392)
	add_child(_image)
	_body = _label("", Rect2(400, 568, 592, 176), 23)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.theme_type_variation = &"Label"
	_body.add_theme_color_override("font_color", Color("43281c"))
	_body.add_theme_constant_override("line_spacing", 7)
	_previous = _command("◀ 上一页", Rect2(382, 848, 152, 50), _turn.bind(-1), &"ParchmentAction")
	_counter = _label("", Rect2(536, 848, 84, 50), 21)
	_next = _command("下一页 ▶", Rect2(622, 848, 152, 50), _turn.bind(1), &"ParchmentAction")
	var guide: Label = _label("↑↓ 选题  ·  ←→ 翻页  ·  Tab 换分类  ·  X 返回", Rect2(382, 776, 434, 32), 15)
	guide.theme_type_variation = &"PostHint"


func _draw() -> void:
	var frame := Rect2(384, 138, 628, 408)
	draw_rect(Rect2(frame.position + Vector2(4, 5), frame.size), Color("40200b38"))
	draw_rect(frame, Color("3c2115"))
	draw_rect(frame, Color("c49048"), false, 2.0)
	draw_rect(frame.grow(-4), Color("704624"), false, 1.0)
	var sheet := Rect2(384, 560, 624, 192)
	draw_rect(Rect2(sheet.position + Vector2(2, 3), sheet.size), Color("58301420"))
	draw_rect(sheet, Color("faf0d5ef"))
	draw_rect(sheet, Color("a971369e"), false, 1.4)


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


func _command(caption: String, box: Rect2, action: Callable, variation: StringName = &"IndexEntry") -> Button:
	var button := Button.new()
	add_child(button)
	button.theme_type_variation = variation
	button.position = box.position
	button.size = box.size
	button.add_theme_font_size_override("font_size", 21)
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
