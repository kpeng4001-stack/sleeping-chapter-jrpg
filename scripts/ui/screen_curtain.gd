class_name ScreenCurtain
extends Control

enum Style { NONE, FADE, BATTLE_IN, BATTLE_OUT }

const INK := Color("120a07")
const BRASS := Color("e5b756")
const FLASH := Color("fff4cf")

var _style: Style = Style.NONE
var _elapsed: float = 0.0
var _duration: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)


func is_active() -> bool:
	return _style != Style.NONE


func play_room() -> void:
	_start(Style.FADE, 0.22)


func play_battle_in() -> void:
	_start(Style.BATTLE_IN, 0.34)


func play_battle_out() -> void:
	_start(Style.BATTLE_OUT, 0.22)


func clear() -> void:
	_style = Style.NONE
	_elapsed = 0.0
	_duration = 0.0
	visible = false
	set_process(false)
	queue_redraw()


func _start(style: Style, duration: float) -> void:
	_style = style
	_elapsed = 0.0
	_duration = duration
	visible = true
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if _style == Style.NONE:
		set_process(false)
		return
	_elapsed += delta
	if _elapsed >= _duration:
		clear()
		return
	queue_redraw()


func _draw() -> void:
	if _style == Style.NONE or _duration <= 0.0:
		return
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
	if _style == Style.FADE or _style == Style.BATTLE_OUT:
		var peak: float = 0.86 if _style == Style.FADE else 0.82
		var alpha: float = peak * (1.0 - ease_out)
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, alpha))
		var edge: float = 14.0 * (1.0 - ease_out)
		if edge >= 1.0:
			draw_rect(Rect2(0.0, 0.0, size.x, edge), Color(BRASS, alpha * 0.22))
			draw_rect(Rect2(0.0, size.y - edge, size.x, edge), Color(BRASS, alpha * 0.22))
		return
	var blade: float = size.y * 0.5 * (1.0 - ease_out)
	if blade >= 1.0:
		var trim: float = minf(3.0, blade)
		draw_rect(Rect2(0.0, 0.0, size.x, blade), Color(INK, 0.96))
		draw_rect(Rect2(0.0, size.y - blade, size.x, blade), Color(INK, 0.96))
		draw_rect(Rect2(0.0, blade - trim, size.x, trim), Color(BRASS, 0.85 * (1.0 - t)))
		draw_rect(Rect2(0.0, size.y - blade, size.x, trim), Color(BRASS, 0.85 * (1.0 - t)))
	if t < 0.32:
		var flash_alpha: float = 0.58 * (1.0 - smoothstep(0.0, 0.32, t))
		draw_rect(Rect2(Vector2.ZERO, size), Color(FLASH, flash_alpha))
