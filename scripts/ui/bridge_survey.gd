class_name BridgeSurvey
extends Control

signal located

const CHART: Texture2D = preload("res://assets/sprites/ui/bridge_survey.svg")
const QUILL: Texture2D = preload("res://assets/sprites/ui/survey_quill.svg")
const BRUSH: Texture2D = preload("res://assets/sprites/ui/atlas_brush.svg")
const PAPER := Rect2(40, 26, 1000, 615)
const ORIGIN := Vector2(92, 124)
const INK := Color("452818")
const RED := Color("9e321d")
const TEAL := Color("154e50")
const CREAM := Color("fff1be")

var tracing: int = 0
var selected: int = 0
var drawing: bool = false
var selecting: bool:
	get:
		return visible and not drawing and tracing == 0
var _chart: Dictionary = {}
var _note: String = ""
var _stroke: float = 0.0
var _pen: Tween


func unfold(chart: Dictionary) -> void:
	_chart = chart
	selected = chart.start
	_note = ""
	tracing = 0
	drawing = false
	show()
	queue_redraw()
	EventBus.sfx_requested.emit("page_turn", -9.0)


func fold() -> void:
	if _pen != null:
		_pen.kill()
		_pen = null
	tracing = 0
	drawing = false
	hide()


func _select(index: int) -> void:
	if index == selected or index < 0 or index >= _chart.sites.size():
		return
	selected = index
	_note = ""
	queue_redraw()
	EventBus.sfx_requested.emit("cursor", -12.0)


func _draw_to(value: float) -> void:
	_stroke = value
	queue_redraw()


func _mark() -> void:
	_note = _chart.sites[selected].note
	if selected != _chart.answer:
		queue_redraw()
		EventBus.sfx_requested.emit("invalid", -13.0)
		return
	tracing = 1
	_note = _chart.tracing[0]
	queue_redraw()
	located.emit()


func lift_sheet() -> void:
	tracing = 2
	_note = _chart.tracing[1]
	queue_redraw()
	EventBus.sfx_requested.emit("page_turn", -10.0)


func ink() -> void:
	_note = _chart.sites[selected].note
	drawing = true
	_draw_to(0.0)
	_pen = create_tween()
	_pen.tween_method(_draw_to, 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE)
	EventBus.sfx_requested.emit("scan", -9.0)


func _hint() -> void:
	_note = _chart.hint
	queue_redraw()


func handle_input(event: InputEvent) -> void:
	if not selecting:
		return
	if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
		_select(selected - 1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
		_select(selected + 1)
	elif event.is_action_pressed(GameConstants.ACTION_CANCEL):
		_hint()
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_mark()
	elif event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_select(_hit(event.position))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_hint()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var index: int = _hit(event.position)
			if index >= 0:
				_select(index)
				_mark()


func _hit(point: Vector2) -> int:
	var local: Vector2 = point - ORIGIN
	if local.y >= 0 and local.y <= 404:
		for i: int in range(_chart.sites.size()):
			if absf(local.x - float(_chart.sites[i].x)) <= 120:
				return i
	return -1


func _caption(value: String, rect: Rect2, pixels: int, color: Color, bold: bool = false) -> void:
	var font: Font = get_theme_font("font", "InkTitle" if bold else "Label")
	var base: float = (rect.size.y - font.get_height(pixels)) * 0.5 + font.get_ascent(pixels)
	draw_string(font, rect.position + Vector2(0, base), value, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, pixels, color)


func _draw() -> void:
	if _chart.is_empty():
		return
	draw_rect(get_rect(), Color("24170ead"))
	draw_style_box(get_theme_stylebox("panel", "Folio"), PAPER)
	_caption(_chart.title, Rect2(181, 48, 718, 60), 34, INK, true)
	_caption("莱恩手绘", Rect2(94, 62, 137, 36), 20, RED, true)
	_caption("水流  →", Rect2(777, 62, 145, 36), 21, TEAL, true)
	var bounds := Rect2(ORIGIN, CHART.get_size())
	draw_texture(CHART, ORIGIN)
	draw_rect(bounds, Color("9e743c"), false, 1.6)
	draw_rect(bounds.grow(5), Color("a1794e"), false, 1.0)
	for i: int in range(_chart.sites.size()):
		var site: Dictionary = _chart.sites[i]
		var label := Rect2(ORIGIN.x + site.x - 111, 490, 222, 44)
		if i == selected:
			draw_texture_rect(BRUSH, label.grow(2), false)
		_caption(site.label, label, 23, CREAM if i == selected else INK, i == selected)
	_draw_bridge(_chart.sites[selected])
	if tracing > 0:
		draw_rect(Rect2(92, 142, 144, 80), Color("edc786"))
		for x: int in [162, 170]:
			draw_line(Vector2(x, 142), Vector2(x, 222), Color("bb905a"), 2)
		draw_texture_rect(preload("res://assets/sprites/market/houses/raine_home.png"), Rect2(171, 151, 60, 60), false)
		draw_circle(Vector2(201, 169), 7, Color("ffed5e"))
		if tracing == 1:
			draw_colored_polygon(PackedVector2Array([Vector2(350, 194), Vector2(856, 132), Vector2(913, 373), Vector2(414, 464)]), Color("fffbe997"))
		if drawing:
			var cart: Texture2D = preload("res://assets/sprites/market/ridge/cart.png")
			for i: int in 2:
				var t: float = clampf((_stroke - 0.15 - i * 0.27) * 1.75, 0, 1)
				draw_texture_rect(cart, Rect2(804, 363 + i * 35 - t * 190, 42, 35), false)
	var message: String = _note if not _note.is_empty() else "沿车辙找出两岸相对的桥头"
	_caption(message, Rect2(82, 544, 916, 52), 23, TEAL if drawing or _note.is_empty() else RED, true)


func _draw_bridge(site: Dictionary) -> void:
	var north: Vector2 = ORIGIN + Vector2(site.x, site.north)
	var south: Vector2 = ORIGIN + Vector2(site.x, site.south)
	var tip: Vector2 = south.lerp(north, _stroke) if drawing else south
	if drawing:
		draw_line(south, tip, INK, 23, true)
		draw_line(south, tip, Color("efc07b"), 17, true)
		for y: int in range(int(south.y), int(tip.y), -8):
			draw_line(Vector2(tip.x - 9, y), Vector2(tip.x + 9, y), INK, 1.5, true)
		draw_line(south, tip, RED, 4, true)
	else:
		draw_line(south, north, Color("fff3c489"), 15, true)
		draw_dashed_line(south, north, RED, 3.5, 7.0, true, true)
	for point: Vector2 in [south, north]:
		draw_circle(point, 12, CREAM)
		draw_circle(point, 11, RED, false, 3, true)
		draw_circle(point, 4, RED)
	if not drawing or _stroke < 1.0:
		draw_texture(QUILL, tip - Vector2(2, 96))
