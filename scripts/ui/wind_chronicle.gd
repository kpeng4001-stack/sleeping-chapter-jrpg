class_name WindChronicle
extends Control

signal crossing
signal skipped

const CUTS := ["wind", "peach", "famine", "instrument", "release", "flight", "exodus", "course", "bridge"]
const PACE := Rect2(700, 20, 194, 58)
const SKIP := Rect2(908, 20, 144, 58)
const AGAIN := Rect2(20, 868, 152, 72)
const TURN := Rect2(884, 868, 176, 72)
const RELEASE := Rect2(355, 860, 370, 76)
const OPTIONS := [Rect2(283, 396, 514, 76), Rect2(283, 487, 514, 76), Rect2(283, 578, 514, 76)]
const GOLD := Color("ffde96")
const IVORY := Color("fff9e6")
const INK := Color("081129")

var cut: int = 0
var elapsed: float = 0.0
var manual: bool = false
var paused: bool = false
var _replay: bool
var _choice: int
var _hover: Rect2
var _read_time: float
var _scripture: Dictionary
var _art := ChronicleArt.new()


func _ready() -> void:
	hide()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_process(false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func begin(replay: bool) -> void:
	_replay = replay
	manual = false
	paused = false
	var story: Variant = DataManager.journey.get("overture")
	if not _usable(story):
		crossing.emit()
		return
	_scripture = story
	show()
	set_process(true)
	_seek(0)


func _usable(story: Variant) -> bool:
	if not story is Dictionary or not story.has_all(CUTS):
		return false
	for key: String in CUTS:
		var frame: Variant = story[key]
		if not frame is Dictionary or not frame.get("legend") is String or not frame.get("lines") is Array:
			return false
		if frame.lines.is_empty() or (key == "bridge" and frame.lines.size() != 2):
			return false
		for line: Variant in frame.lines:
			if not line is String:
				return false
		if typeof(frame.get("seconds")) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(frame.seconds):
			return false
		if (key == "release") != is_zero_approx(frame.seconds) or frame.seconds < 0:
			return false
	return true


func current() -> String:
	return CUTS[cut]


func _seek(index: int) -> void:
	if index >= CUTS.size():
		_end(false)
		return
	cut = maxi(0, index)
	elapsed = 0.0
	_read_time = 0.0
	_hover = Rect2()
	match current():
		"wind":
			EventBus.sfx_requested.emit("page_turn", -11.0)
		"famine", "exodus":
			EventBus.sfx_requested.emit("gust", -10.0)
		"instrument":
			EventBus.sfx_requested.emit("wind_dial", -10.0)
		"flight":
			EventBus.sfx_requested.emit("seal_resonance", -7.0)
		"bridge":
			EventBus.sfx_requested.emit("quill", -9.0)
	queue_redraw()


func _end(skip_all: bool) -> void:
	hide()
	set_process(false)
	paused = false
	if skip_all:
		skipped.emit()
	else:
		crossing.emit()


func _process(delta: float) -> void:
	if paused or not visible:
		return
	elapsed += delta
	_read_time += delta
	var duration: float = _scripture[current()].seconds
	if duration > 0 and not manual and _read_time >= duration:
		_seek(cut + 1)
	queue_redraw()


func _menu() -> void:
	paused = not paused
	_choice = 0
	_hover = Rect2()
	EventBus.sfx_requested.emit("cancel", -9.0)
	queue_redraw()


func _choose(index: int) -> void:
	match index:
		0:
			_end(true)
		1:
			_end(false)
		2:
			_menu()


func _pace() -> void:
	manual = not manual
	_read_time = 0.0
	EventBus.sfx_requested.emit("cursor", -10.0)
	queue_redraw()


func handle_input(event: InputEvent) -> void:
	if not visible:
		return
	var accept: bool = event.is_action_pressed(GameConstants.ACTION_INTERACT)
	var left: bool = event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT)
	var right: bool = event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT)
	if event.is_action_pressed(GameConstants.ACTION_CANCEL):
		_menu()
	elif paused:
		if accept:
			_choose(_choice)
		elif left or event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
			_move(-1)
		elif right or event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
			_move(1)
	elif event.is_action_pressed(GameConstants.ACTION_PATH_ACTION):
		_pace()
	elif left and cut > 0:
		_seek(cut - 1)
	elif accept or (right and current() != "release"):
		_seek(cut + 1)


func _move(direction: int) -> void:
	_choice = wrapi(_choice + direction, 0, OPTIONS.size())
	EventBus.sfx_requested.emit("cursor", -10.0)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_point(event.position)
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_menu()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		_click(event.position)
	accept_event()


func _point(point: Vector2) -> void:
	_hover = Rect2()
	if paused:
		for i: int in OPTIONS.size():
			if OPTIONS[i].has_point(point) and _choice != i:
				_move(i - _choice)
		return
	for rect: Rect2 in [PACE, SKIP, AGAIN, TURN, RELEASE]:
		if rect.has_point(point):
			_hover = rect
			break


func _click(point: Vector2) -> void:
	if paused:
		for i: int in OPTIONS.size():
			if OPTIONS[i].has_point(point):
				_choose(i)
		return
	if SKIP.has_point(point):
		_menu()
	elif PACE.has_point(point):
		_pace()
	elif AGAIN.has_point(point):
		if cut > 0:
			_seek(cut - 1)
	elif current() == "release":
		if RELEASE.has_point(point) or point.distance_to(ChronicleArt.POLE) < 268:
			_seek(cut + 1)
	elif point.y > SKIP.end.y:
		_seek(cut + 1)


func _letter(line: String, center: Vector2, pixels: int, tint: Color, width: float = 980.0, small: bool = false) -> void:
	var font: Font = get_theme_font("font", &"OpeningNote" if small else &"InkTitle")
	var at := center + Vector2(-width * 0.5, pixels * 0.36)
	draw_string_outline(font, at + Vector2(1, 2), line, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, 6, Color(INK, tint.a * 0.9))
	draw_string(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, tint)


func _button(rect: Rect2, line: String, selected: bool = false) -> void:
	var center: Vector2 = rect.get_center()
	if selected or _hover == rect:
		var half := Vector2(rect.size.x * 0.48, 0)
		draw_rect(rect, Color(INK, 0.72))
		for side: int in [-1, 1]:
			var rim := center + Vector2(0, side * (rect.size.y * 0.5 - 2))
			draw_line(rim - half, rim + half, Color(GOLD, 0.72), 1.3, true)
	_letter(line, center, 27 if selected else 19, GOLD if selected or _hover == rect else Color(IVORY, 0.9), rect.size.x, not selected)


func _captions(frame: Dictionary) -> void:
	var alpha: float = smoothstep(0.03, 0.54, elapsed)
	if current() == "bridge":
		_letter(frame.lines[0], Vector2(540, 357), 30, Color(GOLD, alpha))
		_letter(frame.lines[1], Vector2(540, 457), 64, Color(IVORY, alpha))
		_letter(frame.legend, Vector2(540, 587), 25, Color(GOLD, alpha))
		return
	var two: bool = frame.lines.size() == 2
	var y: float = 745 if two else 772
	var center := Vector2(540, y - 64)
	var edge := Vector2(frame.legend.length() * 12 + 25, 0)
	for side: int in [-1, 1]:
		draw_line(center + edge * side, center + (edge + Vector2(76, 0)) * side, Color(GOLD, alpha), 1.2, true)
	_letter(frame.legend, center, 23, Color(GOLD, alpha))
	for i: int in frame.lines.size():
		_letter(frame.lines[i], Vector2(540, y + i * 52), 34 if two else 39, Color(IVORY, alpha))


func _draw() -> void:
	if not visible:
		return
	var frame: Dictionary = _scripture[current()]
	_art.paint(self, current(), elapsed, frame.seconds)
	_captions(frame)
	_button(PACE, "Tab   自动翻页" if manual else "Tab   手动翻页")
	_button(SKIP, "X   跳过")
	if cut > 0:
		_button(AGAIN, "←   回看")
	if current() == "release":
		_button(RELEASE, "Z　放飞六枚风信印", true)
	else:
		_button(TURN, "Z   继续   ›")
	if not manual and current() not in ["instrument", "release", "bridge"]:
		var duration: float = frame.seconds
		var closing: float = smoothstep(duration - 0.32, duration, _read_time)
		if closing > 0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(INK, closing * 0.92))
	if paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.84))
		_letter("序幕", Vector2(540, 293), 42, GOLD)
		var labels := ["结束重温，回到标题" if _replay else "跳过序幕，前往次晨", "从童年旧桥开始", "继续观看"]
		for i: int in OPTIONS.size():
			var label: String = labels[i]
			_button(OPTIONS[i], "Z　" + label if _choice == i else label, _choice == i)
