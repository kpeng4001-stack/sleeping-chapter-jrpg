class_name Prelude
extends Control

signal sundown
signal starfall
signal crossing
signal finished

const Beat = GameConstants.Memory
const START := MemoryArt.BRIDGE_START
const EDGE := Vector2(250, 249)
const MILL := Vector2(270, 195)
const HOME := MemoryArt.DOOR
const SPEED := 96.0
const TALK_RADIUS := 36.0
const WINDOW_RADIUS := 46.0
const DOORSTEP := HOME - Vector2(34, 0)
const STAR_DELAY := Starfall.READY

@onready var chronicle := WindChronicle.new()
var beat: int = Beat.BOOTS
var child: Vector2 = START
var father: Vector2 = START + Vector2(-30, -28)
var right: bool = false
var skipping: bool = false
var elapsed: float = 0
var time: float = 0
var facing: int = 2
var _turning: bool = false
var _tiles_fell: bool = false
var _distance: float = 0
var _destination: Vector2 = Vector2.ZERO
var _art: MemoryArt = MemoryArt.new()
@onready var _caption: MemoryCaption = preload("res://scenes/ui/memory_caption.tscn").instantiate()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.attach(self)
	add_child(_caption)
	chronicle.name = "Chronicle"
	add_child(chronicle)
	chronicle.crossing.connect(_crossing)
	chronicle.skipped.connect(_finish)
	set_process(false)


func begin(replay: bool = false) -> void:
	child = START
	father = START + Vector2(-30, -28)
	right = false
	skipping = false
	time = 0.0
	facing = 2
	_turning = false
	_tiles_fell = false
	_distance = 0.0
	_destination = Vector2.ZERO
	_caption.replaying = replay
	_caption.hide()
	show()
	queue_redraw()
	chronicle.begin(replay)


func _crossing() -> void:
	crossing.emit()
	_caption.show()
	set_process(true)
	_go(Beat.BOOTS)


func _go(next: int, sound: String = "") -> void:
	beat = next
	if beat == Beat.POST:
		sundown.emit()
	elif beat == Beat.STARS:
		starfall.emit()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if beat >= Beat.STARS else CanvasItem.TEXTURE_FILTER_NEAREST
	_art.advance(0, 0)
	elapsed = 0
	_caption.present(beat, skipping, beat != Beat.STARS)
	_refresh_direction()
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
	if beat == Beat.STARS:
		if not _tiles_fell and elapsed >= Starfall.IMPACT:
			_tiles_fell = true
			EventBus.sfx_requested.emit("impact", -7.0)
		if elapsed >= Starfall.WRITING and elapsed - delta < Starfall.WRITING:
			EventBus.sfx_requested.emit("seal_resonance", -10.0)
		if elapsed >= STAR_DELAY and elapsed - delta < STAR_DELAY:
			_caption.present(beat, false)
	if beat in [Beat.LEAD, Beat.WAIT, Beat.BOOT, Beat.SOCK, Beat.LOOK, Beat.CHASE]:
		var direction := Input.get_vector(GameConstants.ACTION_MOVE_LEFT, GameConstants.ACTION_MOVE_RIGHT, GameConstants.ACTION_MOVE_UP, GameConstants.ACTION_MOVE_DOWN)
		if not direction.is_zero_approx():
			_destination = Vector2.ZERO
		elif _destination != Vector2.ZERO:
			var waypoint: Vector2 = _destination
			if child.y > 222 and absf(waypoint.x - MILL.x) > 26:
				waypoint = MILL
			elif child.y <= 222 and absf(child.x - MILL.x) > 26 and waypoint.y > 222:
				waypoint = MILL
			direction = child.direction_to(waypoint)
			delta = minf(delta, child.distance_to(waypoint) / SPEED)
		_walk(direction, delta)
		if child.is_equal_approx(_destination):
			_destination = Vector2.ZERO
	queue_redraw()


func _walk(direction: Vector2, delta: float) -> void:
	var previous: Vector2 = child
	var old_father: Vector2 = father
	var step: float = delta * SPEED
	var target: Vector2 = child + direction * step
	if beat == Beat.CHASE and direction == Vector2.RIGHT:
		target = _follow_path(step)
	target.y = clampf(target.y, 177, START.y)
	if target.y > 222 and absf(target.x - MILL.x) > 26:
		if child.y <= 222:
			target.y = 222
		else:
			target.x = clampf(target.x, 244, 296)
	child = target.clamp(Vector2(62, 177), Vector2(HOME.x + 68, START.y))
	if not child.is_equal_approx(previous):
		facing = (1 if direction.x < 0 else 3) if absf(direction.x) > absf(direction.y) else (2 if direction.y < 0 else 0)
		_distance += child.distance_to(previous)
		if _distance >= 24:
			_distance -= 24
			EventBus.sfx_requested.emit("step_wood" if child.y > 226 else "step_grass", -16.0)
	if beat == Beat.LEAD:
		father = father.move_toward(Vector2(EDGE.x, clampf(child.y + 38, EDGE.y, START.y - 28)), step)
		if child.y <= 221:
			father = EDGE
			_go(Beat.WAIT)
	elif beat in [Beat.WAIT, Beat.BOOT, Beat.SOCK]:
		var turning: bool = direction.y > 0
		if turning and not _turning and beat != Beat.SOCK:
			_go(beat + 1, "step_wood_b")
		_turning = turning
	elif beat == Beat.CHASE:
		father = father.move_toward(MILL if father.y > MILL.y else HOME, step * 1.25)
	_art.advance(child.distance_to(previous), father.distance_to(old_father))
	_refresh_direction()


func _follow_path(step: float) -> Vector2:
	var turn: float = 0
	if absf(child.x - MILL.x) <= 26:
		turn = clampf(child.y - MILL.y, 0.0, step)
	var target := Vector2(child.x + step - turn, child.y - turn)
	if child.x <= DOORSTEP.x:
		target.x = minf(target.x, DOORSTEP.x)
	return target


func _can_talk() -> bool:
	return child.distance_to(father) < TALK_RADIUS


func _can_light() -> bool:
	return father == HOME and child.distance_to(HOME) < WINDOW_RADIUS


func _refresh_direction() -> void:
	if beat in [Beat.WAIT, Beat.BOOT, Beat.SOCK]:
		_caption.show_direction("按 Z 或点击爹，和他说话。" if _can_talk() else "")
	elif beat == Beat.CHASE:
		if _can_light():
			_caption.show_direction("按 Z 或点击窗户，把它涂亮。")
		elif child.distance_to(HOME) < WINDOW_RADIUS:
			_caption.show_direction("等爹走到门前，再一起点灯。")
		elif child.x > HOME.x:
			_caption.show_direction("到家门口啦。按住 ← 或 A 往回走，也可以点窗户。")
		else:
			_caption.show_direction("")


func _gui_input(event: InputEvent) -> void:
	if chronicle.visible:
		return
	if event is InputEventMouseMotion:
		_caption.hover(event.position)
		if event.relative.is_zero_approx() or skipping or beat not in [Beat.PLACE, Beat.WRONG]:
			return
		var house: int = MemoryArt.house_at(event.position)
		if house >= 0 and right != bool(house):
			right = bool(house)
			_go(Beat.PLACE, "cursor")
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_cancel()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		_click(event.position)
	accept_event()


func _click(point: Vector2) -> void:
	if skipping:
		if MemoryCaption.SKIP.has_point(point):
			_finish()
		elif MemoryCaption.RESUME.has_point(point):
			_cancel()
		return
	if MemoryCaption.ACTION.has_point(point):
		_cancel()
		return
	if point.y < MemoryCaption.ACTION.end.y or MemoryCaption.LOCATION.has_point(point):
		return
	match beat:
		Beat.LEAD:
			_destination = Vector2(270, 219)
		Beat.WAIT, Beat.BOOT, Beat.SOCK:
			if not _can_talk():
				_destination = father + Vector2(31, -6)
			else:
				_confirm()
		Beat.LOOK:
			if point.y < MemoryCaption.PROMPT.position.y:
				_destination = (point / 2 + MemoryArt.view_origin(child)).clamp(Vector2(62, 177), Vector2(HOME.x + 68, 220))
			else:
				_confirm()
		Beat.PLACE, Beat.WRONG:
			var house: int = MemoryArt.house_at(point)
			if house >= 0:
				right = bool(house)
				_confirm()
		Beat.TRACE:
			if Rect2(452, 166, 176, 232).has_point(point):
				_go(Beat.TURN, "scan")
		Beat.TURN:
			if MemoryArt.house_at(point) == 1:
				_go(Beat.CHASE, "page_turn")
		Beat.CHASE:
			if _can_light():
				_confirm()
			else:
				_destination = DOORSTEP
		_:
			_confirm()


func _cancel() -> void:
	_destination = Vector2.ZERO
	if skipping:
		skipping = false
	elif beat in [Beat.PLACE, Beat.WRONG, Beat.TRACE, Beat.TURN]:
		_go(Beat.LOOK, "page_turn")
	else:
		skipping = true
	_caption.present(beat, skipping, beat != Beat.STARS or elapsed >= STAR_DELAY)
	_refresh_direction()
	queue_redraw()


func handle_input(event: InputEvent) -> void:
	if chronicle.visible:
		chronicle.handle_input(event)
		return
	var accept: bool = event.is_action_pressed(GameConstants.ACTION_INTERACT)
	var cancel: bool = event.is_action_pressed(GameConstants.ACTION_CANCEL)
	if cancel:
		_cancel()
		return
	if skipping:
		if accept:
			_finish()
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
	_destination = Vector2.ZERO
	match beat:
		Beat.PENCIL:
			_go(Beat.LEAD, "equip")
		Beat.WAIT, Beat.BOOT, Beat.SOCK:
			if _can_talk():
				_go(Beat.PAPER, "page_turn")
			else:
				_destination = father + Vector2(31, -6)
		Beat.PLACE, Beat.WRONG:
			_go(Beat.TRACE if right else Beat.WRONG, "confirm" if right else "invalid")
		Beat.LOOK:
			_go(Beat.PLACE, "page_turn")
		Beat.CHASE:
			if _can_light():
				_go(Beat.LAMP, "heal")
			else:
				_destination = DOORSTEP
		Beat.LEAD:
			_destination = Vector2(MILL.x, 219)
		Beat.TRACE, Beat.TURN:
			EventBus.sfx_requested.emit("cursor", -12.0)
		Beat.STARS:
			if elapsed >= STAR_DELAY:
				_go(Beat.GUARD, "guard")
		Beat.STILL:
			_go(Beat.STARS, "gust")
		Beat.COPY:
			_go(Beat.BUNS, "scan")
		Beat.TEAR:
			_finish()
		_:
			_go(beat + 1, "page_turn" if beat in [Beat.PAPER, Beat.CREASE, Beat.BUNS] else "cursor")


func _draw() -> void:
	if not visible or chronicle.visible:
		return
	_art.paint(self, beat, child, father, right, time, elapsed, facing)
	if not skipping:
		_draw_direction()


func _draw_direction() -> void:
	var origin: Vector2 = MemoryArt.view_origin(child)
	match beat:
		Beat.PENCIL:
			TrailMark.paint(self, (START - origin) * 2 + Vector2(66, -40), "Z", time)
		Beat.LEAD:
			TrailMark.paint(self, (child - origin) * 2 - Vector2(0, 218), "↑", time, Vector2.UP)
		Beat.WAIT, Beat.BOOT, Beat.SOCK:
			var at := ((father - origin) * 2 + Vector2(-56, -67)).clamp(Vector2(102, 156), Vector2(944, 704))
			TrailMark.paint(self, at, "Z", time, Vector2.RIGHT)
		Beat.TRACE:
			TrailMark.paint(self, Vector2(489, 376), "↑", time, Vector2.UP)
		Beat.TURN:
			TrailMark.paint(self, Vector2(719, 334), "→", time, Vector2.RIGHT)
		Beat.CHASE:
			var aim: Vector2 = (HOME - origin) * 2
			if _can_light():
				TrailMark.paint(self, aim + Vector2(-18, -192), "Z", time, Vector2.RIGHT)
			elif child.distance_to(HOME) >= WINDOW_RADIUS:
				if child.x > HOME.x:
					TrailMark.paint(self, aim + Vector2(52, -148), "←", time, Vector2.LEFT)
				else:
					TrailMark.paint(self, Vector2(minf(aim.x - 64, 1007), 389), "→", time, Vector2.RIGHT)
