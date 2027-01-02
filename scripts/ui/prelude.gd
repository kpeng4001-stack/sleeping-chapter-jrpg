class_name Prelude
extends Control

signal starfall
signal crossing
signal finished

const Beat = GameConstants.Memory
const FLASH_DELAY := Starfall.READY

var beat: int = Beat.MIST
var skipping: bool = false
var shake_enabled: bool = true
var elapsed: float = 0.0
var time: float = 0.0
var _tiles_fell: bool = false
var _art: MemoryArt = MemoryArt.new()
@onready var _caption: MemoryCaption = preload("res://scenes/ui/memory_caption.tscn").instantiate()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.attach(self)
	add_child(_caption)
	set_process(false)


func begin(replay: bool = false) -> void:
	skipping = false
	time = 0.0
	elapsed = 0.0
	_tiles_fell = false
	_caption.replaying = replay
	_caption.show()
	show()
	set_process(true)
	crossing.emit()
	_go(Beat.MIST, "page_turn")


func _go(next: int, sound: String = "") -> void:
	beat = next
	if beat == Beat.FLASH:
		starfall.emit()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if beat in [Beat.MIST, Beat.WIND, Beat.FLASH] else CanvasItem.TEXTURE_FILTER_NEAREST
	elapsed = 0.0
	_caption.present(beat, skipping, beat != Beat.FLASH)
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
	if beat == Beat.FLASH:
		if not _tiles_fell and elapsed >= Starfall.IMPACT:
			_tiles_fell = true
			EventBus.sfx_requested.emit("impact", -6.0)
		if elapsed >= FLASH_DELAY and elapsed - delta < FLASH_DELAY:
			_caption.present(beat, false, true)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_caption.hover(event.position)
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
	if point.y < MemoryCaption.ACTION.end.y or (beat not in [Beat.MIST, Beat.WIND] and MemoryCaption.LOCATION.has_point(point)):
		return
	if beat == Beat.WINDOW:
		if MemoryArt.WINDOW_HIT.has_point(point) or MemoryCaption.LIGHT_BTN.has_point(point):
			_confirm()
		else:
			EventBus.sfx_requested.emit("cursor", -12.0)
		return
	_confirm()


func _cancel() -> void:
	skipping = not skipping
	_caption.present(beat, skipping, beat != Beat.FLASH or elapsed >= FLASH_DELAY)
	queue_redraw()


func handle_input(event: InputEvent) -> void:
	var accept: bool = event.is_action_pressed(GameConstants.ACTION_INTERACT)
	var cancel: bool = event.is_action_pressed(GameConstants.ACTION_CANCEL)
	if cancel:
		_cancel()
		return
	if skipping:
		if accept:
			_finish()
		return
	if accept:
		_confirm()


func _confirm() -> void:
	match beat:
		Beat.WINDOW:
			_go(Beat.LIT, "heal")
		Beat.LIT:
			_go(Beat.FLASH, "gust")
		Beat.FLASH:
			if elapsed >= FLASH_DELAY:
				_finish()
		_:
			_go(beat + 1, "page_turn" if beat in [Beat.WIND, Beat.CHART] else "cursor")


func _draw() -> void:
	if not visible:
		return
	var jitter := Vector2.ZERO
	if shake_enabled and beat == Beat.FLASH and _tiles_fell:
		var since: float = elapsed - Starfall.IMPACT
		if since >= 0.0 and since < 0.36:
			var power: float = (1.0 - since / 0.36) * 7.0
			jitter = Vector2(roundf(sin(since * 82.0) * power), roundf(cos(since * 67.0) * power * 0.6))
	draw_set_transform(jitter)
	_art.paint(self, beat, time, elapsed)
	draw_set_transform(Vector2.ZERO)
