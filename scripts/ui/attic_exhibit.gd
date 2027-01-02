class_name AtticExhibit
extends Control

signal completed

const FOLIO := Rect2(44, 26, 992, 614)
const SKY_RECT := Rect2(84, 108, 912, 424)
const MAP_RECT := Rect2(82, 102, 594, 450)
const PLATE_RECT := Rect2(76, 108, 456, 434)
const BTN_PREV := Rect2(84, 570, 178, 46)
const BTN_MAIN := Rect2(388, 570, 316, 46)
const BTN_CLOSE := Rect2(818, 570, 178, 46)
const COMPASS_ART := preload("res://assets/sprites/market/houses/compass.png")
const BRUSH := preload("res://assets/sprites/ui/atlas_brush.svg")
const INK := Color("402619")
const RED := Color("972d1b")
const TEAL := Color("14564e")
const GOLD := Color("ffdf7e")
const CREAM := Color("fff2cd")

const SKY_SPOTS := [Vector2(0.84, 0.67), Vector2(0.54, 0.34), Vector2(0.289, 0.34)]
const MAP_PINS := [Vector2(0.50, 0.57), Vector2(0.16, 0.69), Vector2(0.34, 0.27), Vector2(0.945, 0.89)]

var mode: String = ""
var selected: int = 0
var traced: bool = false
var rotated: bool = false
var flipped: bool = false
var visited: Array[bool] = []
var page: int = 0

var _sky := Starfall.new()
var _time: float = 0.0
var _housing: float = 0.0
var _target_housing: float = 0.0
var _hover: Rect2
var _pages: Array = []


func _ready() -> void:
	hide()
	set_process(false)
	EventBus.input_device_changed.connect(queue_redraw.unbind(1))


func open(kind: String) -> void:
	mode = kind
	selected = 0
	traced = false
	rotated = false
	flipped = false
	page = 0
	_time = 0.0
	_housing = 0.0
	_target_housing = 0.0
	_hover = Rect2()
	visited.clear()
	_pages.clear()
	if mode == "world_map":
		for i: int in MAP_PINS.size():
			visited.append(i == 0)
	elif mode == "chronicle":
		_pages = DataManager.get_book("book_sol_chronicle").get("pages", [])
	show()
	set_process(mode in ["window", "compass"])
	queue_redraw()
	EventBus.sfx_requested.emit("wind_dial" if mode == "compass" else "page_turn", -9.0)


func dismiss() -> void:
	mode = ""
	hide()
	set_process(false)


func _finish() -> void:
	var cue: String = "latch" if mode == "compass" else "page_turn"
	dismiss()
	EventBus.sfx_requested.emit(cue, -9.0)
	completed.emit()


func _process(delta: float) -> void:
	_time += delta
	if not is_equal_approx(_housing, _target_housing):
		_housing = move_toward(_housing, _target_housing, delta * 5.2)
	queue_redraw()


func _select_spot(index: int) -> void:
	var count: int = SKY_SPOTS.size() if mode == "window" else MAP_PINS.size()
	var next: int = posmod(index, count)
	if next == selected:
		return
	selected = next
	if mode == "world_map" and selected < visited.size():
		visited[selected] = true
	EventBus.sfx_requested.emit("cursor", -11.0)
	queue_redraw()


func _spin_compass(direction: int) -> void:
	if flipped:
		return
	rotated = true
	_target_housing += float(direction) * PI * 0.5
	EventBus.sfx_requested.emit("wind_dial", -8.0)
	queue_redraw()


func _flip_compass() -> void:
	if not rotated:
		_spin_compass(1)
		return
	if not flipped:
		flipped = true
		set_process(false)
		EventBus.sfx_requested.emit("latch", -8.0)
		queue_redraw()
		return
	_finish()


func _turn_chronicle(delta: int) -> void:
	if _pages.is_empty():
		_finish()
		return
	var next: int = clampi(page + delta, 0, _pages.size() - 1)
	if next != page:
		page = next
		EventBus.sfx_requested.emit("page_turn", -8.0)
		queue_redraw()


func _confirm() -> void:
	match mode:
		"window":
			if traced:
				_finish()
			elif selected < 2:
				_select_spot(selected + 1)
			else:
				traced = true
				EventBus.sfx_requested.emit("quill", -7.0)
				queue_redraw()
		"world_map":
			var unseen: int = visited.find(false)
			if unseen >= 0:
				_select_spot(unseen)
				EventBus.sfx_requested.emit("scan", -10.0)
			else:
				_finish()
		"compass":
			_flip_compass()
		"chronicle":
			if page + 1 < _pages.size():
				_turn_chronicle(1)
			else:
				_finish()


func _cancel() -> void:
	if mode == "window" and not traced:
		selected = 2
		traced = true
		EventBus.sfx_requested.emit("quill", -7.0)
	_finish()


func handle_input(event: InputEvent) -> void:
	if not visible or mode.is_empty():
		return
	if event is InputEventMouseMotion:
		if not event.relative.is_zero_approx():
			_hover_at(event.position)
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_click(event.position)
		return
	if event.is_action_pressed(GameConstants.ACTION_CANCEL):
		_cancel()
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_confirm()
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) or event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_step(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT) or event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_step(1)


func _step(delta: int) -> void:
	match mode:
		"window", "world_map":
			_select_spot(selected + delta)
		"compass":
			_spin_compass(delta)
		"chronicle":
			_turn_chronicle(delta)


func _hover_at(point: Vector2) -> void:
	var next := Rect2()
	for rect: Rect2 in _buttons():
		if rect.has_point(point):
			next = rect
			break
	if next != _hover:
		_hover = next
		queue_redraw()


func _buttons() -> Array[Rect2]:
	if mode == "chronicle":
		return [BTN_PREV, BTN_MAIN, BTN_CLOSE]
	return [BTN_MAIN, BTN_CLOSE]


func _click(point: Vector2) -> void:
	if BTN_CLOSE.has_point(point):
		_cancel()
		return
	if mode == "chronicle" and BTN_PREV.has_point(point):
		_turn_chronicle(-1)
		return
	if BTN_MAIN.has_point(point):
		_confirm()
		return
	if mode == "window":
		for i: int in SKY_SPOTS.size():
			var center: Vector2 = SKY_RECT.position + SKY_RECT.size * SKY_SPOTS[i]
			if center.distance_to(point) <= 58.0:
				if i == 2 and selected == 2 and not traced:
					_confirm()
				else:
					_select_spot(i)
				return
	elif mode == "world_map":
		for i: int in MAP_PINS.size():
			var center: Vector2 = MAP_RECT.position + MAP_RECT.size * MAP_PINS[i]
			if center.distance_to(point) <= 56.0:
				_select_spot(i)
				return
			var row := Rect2(704, 152 + i * 58, 284, 48)
			if row.has_point(point):
				_select_spot(i)
				return
	elif mode == "compass":
		if Vector2(340, 338).distance_to(point) <= 180.0:
			if not rotated:
				_spin_compass(1)
			else:
				_flip_compass()


func _caption(value: String, rect: Rect2, pixels: int, color: Color, bold: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font: Font = get_theme_font("font", "InkTitle" if bold else "Label")
	var base: float = (rect.size.y - font.get_height(pixels)) * 0.5 + font.get_ascent(pixels)
	draw_string(font, rect.position + Vector2(0, base), value, align, rect.size.x, pixels, color)


func _draw_btn(rect: Rect2, text: String, primary: bool = false, disabled: bool = false) -> void:
	var focus: bool = not disabled and (primary or rect == _hover)
	var kind: StringName = &"OrderChosen" if focus else &"ParchmentAction"
	draw_style_box(get_theme_stylebox("normal", kind), rect)
	var tint: Color = Color("8c7461") if disabled else (CREAM if focus else INK)
	_caption(text, rect, 20, tint, true)


func _draw() -> void:
	if not visible or mode.is_empty():
		return
	draw_rect(get_rect(), Color("1a110bc8"))
	draw_style_box(get_theme_stylebox("panel", "Folio"), FOLIO)
	match mode:
		"window":
			_draw_window()
		"world_map":
			_draw_world_map()
		"compass":
			_draw_compass()
		"chronicle":
			_draw_chronicle()


func _draw_window() -> void:
	_caption("阁楼木窗 · 破晓天幕", Rect2(140, 42, 800, 50), 30, INK, true)
	draw_rect(SKY_RECT.grow(5), INK)
	draw_rect(SKY_RECT.grow(3), Color("b58240"), false, 2.0)
	_sky.paint_window_sky(self, SKY_RECT, _time, traced, true)
	for i: int in SKY_SPOTS.size():
		var at: Vector2 = SKY_RECT.position + SKY_RECT.size * SKY_SPOTS[i]
		var active: bool = i == selected
		var pulse: float = 0.5 + 0.5 * sin(_time * 4.0 + i)
		draw_circle(at, 26.0 if active else 18.0, Color("162436", 0.58))
		draw_arc(at, (27.0 if active else 19.0) + (3.0 * pulse if active else 0.0), 0.0, TAU, 36, GOLD if active else Color("d5e6ef", 0.75), 2.8 if active else 1.8, true)
		var tag := Rect2(at.x - 68, at.y + 32, 136, 30)
		draw_rect(tag, Color("182032d9"))
		draw_rect(tag, GOLD if active else Color("98b2c4"), false, 1.4)
		_caption(DataManager.journey.exhibits.spots[i], tag, 17, GOLD if active else CREAM, active)
	if selected == 2 or traced:
		var loupe := Rect2(106, 362, 248, 148)
		draw_rect(loupe, Color("142038e8"))
		draw_rect(loupe, Color("84ffd0") if traced else GOLD, false, 2.2)
		_caption("放大检视 · 「登」字", Rect2(loupe.position.x, loupe.position.y + 6, loupe.size.x, 28), 17, GOLD, true)
		var font: Font = get_theme_font("font", "InkTitle")
		draw_string_outline(font, loupe.position + Vector2(36, 114), "登", HORIZONTAL_ALIGNMENT_LEFT, -1, 76, 6, Color("1d2b47"))
		draw_string(font, loupe.position + Vector2(36, 114), "登", HORIZONTAL_ALIGNMENT_LEFT, -1, 76, GOLD)
		var chip := Rect2(loupe.position + Vector2(88, 92), Vector2(28, 28))
		draw_rect(chip, Color("142038"))
		draw_rect(chip, Color("ff7f66"), false, 2.0)
		_caption("已描在菜单上" if traced else "右下缺一角", Rect2(loupe.position.x + 122, loupe.position.y + 56, 118, 64), 17, Color("8effd6") if traced else CREAM, true)
	var note_text: String = DataManager.journey.exhibits.traced if traced else DataManager.journey.exhibits.sky[selected]
	_caption(note_text, Rect2(84, 536, 912, 32), 20, TEAL if traced else RED, true)
	var ok: String = InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)
	var cancel: String = InputPrompts.bracket(GameConstants.ACTION_CANCEL, GameState.gamepad_mode)
	var main_label: String = ok + "  收好菜单" if traced else (ok + "  描下缺角" if selected == 2 else ok + "  查看下一处")
	_draw_btn(BTN_MAIN, main_label, true)
	_draw_btn(BTN_CLOSE, cancel + ("  描好合窗" if not traced else "  合窗"))


func _draw_world_map() -> void:
	_caption("墙上的苍环大陆草图 · 点读", Rect2(140, 40, 800, 50), 30, INK, true)
	draw_rect(MAP_RECT.grow(5), INK)
	draw_rect(MAP_RECT.grow(3), Color("b58240"), false, 2.0)
	draw_texture_rect(TownGuide.WORLD, MAP_RECT, false)
	for i: int in MAP_PINS.size():
		var at: Vector2 = MAP_RECT.position + MAP_RECT.size * MAP_PINS[i]
		var active: bool = i == selected
		var seen: bool = i < visited.size() and visited[i]
		draw_circle(at, 19.0 if active else 15.0, INK)
		draw_circle(at, 17.0 if active else 13.0, RED if active else (TEAL if seen else Color("5c4738")))
		draw_arc(at, 17.0 if active else 13.0, 0.0, TAU, 28, GOLD, 2.0, true)
		_caption("✓" if seen and not active else str(i + 1), Rect2(at.x - 16, at.y - 16, 32, 32), 17, CREAM, true)
	var side := Rect2(694, 102, 304, 450)
	draw_rect(side, Color("f6e4bf"))
	draw_rect(side, Color("b07a3c"), false, 1.8)
	_caption("图钉批注（%d / %d）" % [visited.count(true), MAP_PINS.size()], Rect2(side.position.x + 12, side.position.y + 10, side.size.x - 24, 34), 20, RED, true)
	for i: int in MAP_PINS.size():
		var row := Rect2(704, 152 + i * 58, 284, 48)
		var active: bool = i == selected
		if active:
			draw_texture_rect(BRUSH, row.grow(2), false)
		else:
			draw_rect(row, Color("e6cea2" if i % 2 == 0 else "efe0be"))
		var prefix: String = "✓ " if (i < visited.size() and visited[i]) else "· "
		_caption(prefix + DataManager.journey.exhibits.places[i], Rect2(row.position.x + 36, row.position.y, row.size.x - 50, row.size.y), 19, CREAM if active else INK, active, HORIZONTAL_ALIGNMENT_LEFT)
	var note_box := Rect2(708, 392, 276, 146)
	draw_rect(note_box, Color("fdf3d9"))
	draw_rect(note_box, Color("b07a3c"), false, 1.2)
	var font: Font = get_theme_font("font", "Label")
	draw_multiline_string(font, note_box.position + Vector2(12, 30), DataManager.journey.exhibits.pins[selected], HORIZONTAL_ALIGNMENT_LEFT, note_box.size.x - 24, 19, -1, INK, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND)
	var ok: String = InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)
	var cancel: String = InputPrompts.bracket(GameConstants.ACTION_CANCEL, GameState.gamepad_mode)
	var all_seen: bool = visited.find(false) < 0
	_draw_btn(BTN_MAIN, ok + ("  收起草图" if all_seen else "  看下一枚图钉"), true)
	_draw_btn(BTN_CLOSE, cancel + "  收图")


func _draw_compass() -> void:
	_caption("父亲留下的旧罗盘 · 勘察", Rect2(140, 40, 800, 50), 30, INK, true)
	var center := Vector2(340, 338)
	var radius: float = 166.0
	draw_circle(center + Vector2(4, 8), radius + 12, Color("24120845"))
	draw_circle(center, radius + 12, Color("6c4324"))
	draw_circle(center, radius + 4, Color("c9964c"))
	draw_circle(center, radius - 6, Color("25343f") if flipped else Color("f8ebd0"))
	draw_arc(center, radius - 6, 0.0, TAU, 64, Color("704926"), 3.0, true)
	if not flipped:
		var labels := ["北", "东", "南", "西"]
		for i: int in 4:
			var angle: float = _housing - PI * 0.5 + i * PI * 0.5
			var dir := Vector2.RIGHT.rotated(angle)
			draw_line(center + dir * (radius - 30), center + dir * (radius - 10), INK, 3.0, true)
			var pos: Vector2 = center + dir * (radius - 50)
			_caption(labels[i], Rect2(pos.x - 18, pos.y - 16, 36, 32), 22, RED if i == 0 else INK, true)
		draw_texture_rect(COMPASS_ART, Rect2(center - Vector2(46, 46), Vector2(92, 92)), false, Color(1, 1, 1, 0.28))
		var jitter: float = sin(_time * 24.0) * 0.07
		var ne := Vector2.RIGHT.rotated(-PI * 0.25 + jitter)
		var perp: Vector2 = ne.orthogonal()
		draw_colored_polygon(PackedVector2Array([center + ne * 114, center + perp * 13, center - perp * 13]), RED)
		draw_colored_polygon(PackedVector2Array([center - ne * 78, center + perp * 11, center - perp * 11]), Color("45586b"))
		draw_circle(center, 11.0, Color("c9964c"))
		draw_circle(center, 5.0, INK)
		_caption("东北 · 老巴叔院子", Rect2(center.x + 28, center.y - 196, 176, 30), 18, TEAL, true)
	else:
		for i: int in 6:
			var angle: float = i * TAU / 6.0 - PI * 0.5
			var p: Vector2 = center + Vector2.RIGHT.rotated(angle) * 118.0
			draw_line(center, p, Color("72f2d0", 0.72), 2.2, true)
			draw_circle(p, 7.0, Starfall.SEALS[i])
		draw_arc(center, 118.0, 0.0, TAU, 48, GOLD, 2.2, true)
		draw_circle(center, 22.0, Color("84ffd6", 0.35))
		draw_rect(Rect2(center.x - 68, center.y - 67, 136, 30), Color("25343f"))
		draw_rect(Rect2(center.x - 86, center.y + 35, 172, 30), Color("25343f"))
		_caption("索尔王朝星纹", Rect2(center.x - 90, center.y - 68, 180, 32), 19, GOLD, true)
		_caption(DataManager.journey.exhibits.engraving, Rect2(center.x - 98, center.y + 34, 196, 32), 18, Color("b8ffee"), true)
	var card := Rect2(560, 140, 434, 392)
	draw_rect(card, Color("f6e4bf"))
	draw_rect(card, Color("b07a3c"), false, 2.0)
	var step: int = 2 if flipped else int(rotated)
	var ok_k: String = InputPrompts.key(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)
	var ok: String = InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)
	var cancel: String = InputPrompts.bracket(GameConstants.ACTION_CANCEL, GameState.gamepad_mode)
	var titles := ["针尖在响", "转过盒身", "十年前的寄件签"]
	var commands := ["[%s / ← →]  转动盒身" % ok_k, ok + "  翻开铜盖", ok + "  扣上铜盖"]
	var tint: Color = TEAL if rotated and not flipped else RED
	_caption(titles[step], Rect2(card.position + Vector2(24, 24), Vector2(380, 38)), 24, tint, true, HORIZONTAL_ALIGNMENT_LEFT)
	var font: Font = get_theme_font("font", "Label")
	var inset := Rect2(card.position + Vector2(24, 82), Vector2(386, 124))
	if flipped:
		draw_rect(inset, Color("fff4d7"))
		draw_rect(inset, Color("b07a3c"), false, 1.5)
		_caption(DataManager.journey.address, Rect2(inset.position + Vector2(12, 14), Vector2(362, 40)), 22, RED, true)
		draw_dashed_line(inset.position + Vector2(16, 63), inset.position + Vector2(370, 63), Color("ad845a"), 1.0, 5.0)
		_caption(DataManager.journey.exhibits.contents, Rect2(inset.position + Vector2(12, 68), Vector2(362, 40)), 20, INK)
	else:
		draw_line(inset.position, inset.position + Vector2(inset.size.x, 0), Color("b07a3c"), 1.5)
	var origin: Vector2 = inset.position + Vector2(0, 164 if flipped else 48)
	draw_multiline_string(font, origin, DataManager.journey.exhibits.compass[step], HORIZONTAL_ALIGNMENT_LEFT, inset.size.x, 21, -1, INK, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND)
	_draw_btn(BTN_MAIN, commands[step], true)
	_draw_btn(BTN_CLOSE, cancel + "  收起")


func _draw_chronicle() -> void:
	_caption("《永春之祸》插画残卷", Rect2(140, 40, 800, 50), 30, INK, true)
	if _pages.is_empty():
		return
	var entry: Dictionary = _pages[page]
	var plates: Array = DataManager.journey.exhibits.plates
	var plate_title: String = plates[page] if page < plates.size() else "第 %d 页" % (page + 1)
	draw_rect(PLATE_RECT.grow(5), INK)
	draw_rect(PLATE_RECT.grow(3), Color("b58240"), false, 2.0)
	var image_path: String = String(entry.get("image", ""))
	if not image_path.is_empty():
		var tex: Texture2D = DataManager.load_texture(image_path)
		if tex != null:
			draw_texture_rect(tex, PLATE_RECT, false)
	var ribbon := Rect2(PLATE_RECT.position.x, PLATE_RECT.end.y - 42, PLATE_RECT.size.x, 42)
	draw_rect(ribbon, Color("181210c8"))
	_caption(plate_title, ribbon, 21, GOLD, true)
	var text_box := Rect2(552, 108, 452, 434)
	draw_rect(text_box, Color("f7e7c5"))
	draw_rect(text_box, Color("b07a3c"), false, 1.8)
	_caption("第 %d / %d 页" % [page + 1, _pages.size()], Rect2(text_box.position.x + 20, text_box.position.y + 14, text_box.size.x - 40, 32), 19, TEAL, true, HORIZONTAL_ALIGNMENT_RIGHT)
	var font: Font = get_theme_font("font", "Label")
	draw_multiline_string(font, text_box.position + Vector2(22, 62), String(entry.get("body", "")), HORIZONTAL_ALIGNMENT_LEFT, text_box.size.x - 44, 20, -1, INK, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND)
	var notes: Array = entry.get("footnotes", [])
	if not notes.is_empty():
		var note_box := Rect2(text_box.position.x + 16, text_box.position.y + 278, text_box.size.x - 32, 140)
		draw_rect(note_box, Color("fcecd0"))
		draw_rect(note_box, Color("9e3422"), false, 1.5)
		draw_multiline_string(font, note_box.position + Vector2(12, 28), String(notes[0]), HORIZONTAL_ALIGNMENT_LEFT, note_box.size.x - 24, 17, -1, RED, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND)
	var ok: String = InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)
	var cancel: String = InputPrompts.bracket(GameConstants.ACTION_CANCEL, GameState.gamepad_mode)
	_draw_btn(BTN_PREV, "←  上一页", false, page <= 0)
	_draw_btn(BTN_MAIN, ok + ("  下一页  →" if page + 1 < _pages.size() else "  收入书架"), true)
	_draw_btn(BTN_CLOSE, cancel + "  合上残卷")
