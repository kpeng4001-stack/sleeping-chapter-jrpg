class_name Prelude
extends Control

signal finished

const Beat = GameConstants.Memory
const START := Vector2(270, 350)
const EDGE := Vector2(270, 249)
const MILL := Vector2(270, 195)
const HOME := Vector2(442, 195)
const SPEED := 96.0

var beat: int = Beat.BOOTS
var child: Vector2 = START
var father: Vector2 = START + Vector2(0, -28)
var right: bool = false
var skipping: bool = false
var elapsed: float = 0
var time: float = 0
var facing: int = 2
var walking: bool = false
var _turning: bool = false
var _tiles_fell: bool = false
var _distance: float = 0
var _art: MemoryArt = MemoryArt.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


func begin() -> void:
	show()
	set_process(true)
	_go(Beat.BOOTS)


func _go(next: int, sound: String = "") -> void:
	beat = next
	elapsed = 0
	if not sound.is_empty():
		EventBus.sfx_requested.emit(sound, -8.0)
	queue_redraw()


func _finish() -> void:
	set_process(false)
	hide()
	finished.emit()


func _process(delta: float) -> void:
	if skipping:
		return
	time += delta
	elapsed += delta
	walking = false
	if beat in [Beat.LEAD, Beat.WAIT, Beat.BOOT, Beat.SOCK, Beat.LOOK, Beat.CHASE]:
		_walk(Input.get_vector(GameConstants.ACTION_MOVE_LEFT, GameConstants.ACTION_MOVE_RIGHT, GameConstants.ACTION_MOVE_UP, GameConstants.ACTION_MOVE_DOWN), delta)
	if beat == Beat.STARS and elapsed >= 1.1 and not _tiles_fell:
		_tiles_fell = true
		EventBus.sfx_requested.emit("impact", -7.0)
	queue_redraw()


func _walk(direction: Vector2, delta: float) -> void:
	var previous: Vector2 = child
	var step: float = delta * SPEED
	var target: Vector2 = child + direction * step
	target.y = clampf(target.y, 177, START.y)
	if target.y > 222 and absf(target.x - MILL.x) > 26:
		if child.y <= 222:
			target.y = 222
		else:
			target.x = clampf(target.x, 244, 296)
	child = target.clamp(Vector2(62, 177), Vector2(482, 350))
	walking = not child.is_equal_approx(previous)
	if walking:
		facing = (1 if direction.x < 0 else 3) if absf(direction.x) > absf(direction.y) else (2 if direction.y < 0 else 0)
		_distance += child.distance_to(previous)
		if _distance >= 24:
			_distance -= 24
			EventBus.sfx_requested.emit("step_wood" if child.y > 226 else "step_grass", -16.0)
	if beat == Beat.LEAD:
		father = father.move_toward(Vector2(270, clampf(child.y + 38, EDGE.y, 322)), step)
		if child.y <= 221:
			father = EDGE
			_go(Beat.WAIT)
	elif beat in [Beat.WAIT, Beat.BOOT, Beat.SOCK]:
		var turning: bool = direction.y > 0
		if turning and not _turning and beat != Beat.SOCK:
			_go(beat + 1, "step_wood_b")
		_turning = turning
	elif beat == Beat.CHASE:
		father = father.move_toward(MILL if father.y > MILL.y else HOME, step)


func handle_input(event: InputEvent) -> void:
	var accept: bool = event.is_action_pressed(GameConstants.ACTION_INTERACT)
	var cancel: bool = event.is_action_pressed(GameConstants.ACTION_CANCEL)
	if skipping:
		if accept:
			_finish()
		elif cancel:
			skipping = false
		return
	if cancel:
		if beat in [Beat.PLACE, Beat.WRONG, Beat.TRACE, Beat.TURN]:
			_go(Beat.LOOK, "page_turn")
		else:
			skipping = true
			queue_redraw()
		return
	var move_right: bool = event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT)
	if beat in [Beat.PLACE, Beat.WRONG] and (move_right or event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT)):
		right = move_right
		_go(Beat.PLACE, "cursor")
	elif beat == Beat.TRACE and event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_go(Beat.TURN, "scan")
	elif beat == Beat.TURN and move_right:
		_go(Beat.CHASE, "page_turn")
	elif accept:
		_confirm()


func _confirm() -> void:
	match beat:
		Beat.PENCIL:
			_go(Beat.LEAD, "equip")
		Beat.WAIT, Beat.BOOT, Beat.SOCK:
			if child.distance_to(father) < 36:
				_go(Beat.PAPER, "page_turn")
		Beat.PLACE, Beat.WRONG:
			_go(Beat.TRACE if right else Beat.WRONG, "confirm" if right else "invalid")
		Beat.LOOK:
			_go(Beat.PLACE, "page_turn")
		Beat.CHASE:
			if father == HOME and child.distance_to(HOME) < 46:
				_go(Beat.LAMP, "heal")
		Beat.LEAD, Beat.TRACE, Beat.TURN:
			return
		Beat.STARS:
			if elapsed >= 1.65:
				_go(Beat.COPY, "seal_resonance")
		Beat.STOVE:
			_go(Beat.STARS, "gust")
		Beat.COPY:
			_go(Beat.BUNS, "scan")
		Beat.TEAR:
			_finish()
		_:
			_go(beat + 1, "page_turn" if beat in [Beat.PAPER, Beat.CREASE, Beat.BUNS] else "cursor")


func _draw() -> void:
	if not visible:
		return
	var key: String = Beat.keys()[beat].to_lower()
	var lines: Array = DataManager.journey.prelude[key]
	_art.paint(self, beat, child, father, right, time, elapsed, facing, walking)
	draw_rect(Rect2(0, 0, 1080, 68), Color("172337"))
	draw_rect(Rect2(0, 742, 1080, 218), Color("172337"))
	draw_rect(Rect2(40, 744, 1000, 3), Color("cc985a"))
	var title: String = "十年前    /    麦穗镇    ·    十一岁的莱恩" if beat < Beat.POST else "十年后    /    流星之夜"
	var chart: bool = beat in [Beat.PLACE, Beat.WRONG, Beat.TRACE, Beat.TURN]
	_text(title, 42, 44, 24, Color("f3cf88"))
	_text("X  收图" if chart else "X  跳过序幕", 878, 44, 22, Color("fff0c9"))
	if skipping:
		_text("跳到次晨？", 62, 806, 30, Color("ffd88d"))
		_text("Z  保留旧图和菜单，跳到阁楼　　 X  继续序幕", 62, 867, 26)
		return
	if beat in [Beat.BOOT, Beat.SOCK]:
		_text("靠近爹按 Z", 805, 807, 23)
	_text(lines[0], 62, 806, 30, Color("ffd88d"))
	for i: int in range(1, lines.size()):
		_text(lines[i], 62, 817 + i * 46, 27)
	if beat not in [Beat.LEAD, Beat.PLACE, Beat.LOOK, Beat.TRACE, Beat.TURN, Beat.CHASE] and (beat != Beat.STARS or elapsed >= 1.65):
		_text("Z  ▸", 968, 918, 23, Color("ffd88d"))


func _text(value: String, x: int, y: int, pixels: int, color: Color = Color("fff5de")) -> void:
	draw_string(get_theme_font("font", "Label"), Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)
