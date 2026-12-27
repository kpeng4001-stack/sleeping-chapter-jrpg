class_name Passbook
extends Control

signal turned

const Page = GameConstants.Register
const INK := Color("473025")
const RED := Color("9d3927")
const GOLD := Color("ffe6a2")
const NIGHT := Color("111d33")
const PAPER := preload("res://assets/sprites/ui/bindery_paper.png")
const QUILL := preload("res://assets/sprites/ui/survey_quill.svg")
const BRIDGE := preload("res://assets/sprites/market/landscape/footbridge.png")
const FATHER := preload("res://assets/sprites/windbell/field/raine.png")

var page: int
var choice: int
var wrong: bool
var elapsed: float
var _ink: Dictionary


func _ready() -> void:
	dismiss()


func dismiss() -> void:
	hide()
	set_process(false)


func open(section: String) -> void:
	_ink = DataManager.journey.register
	match section:
		"address":
			page = Page.FRONT
		"sign":
			page = Page.BAND
		"title":
			page = Page.TITLE
		"read":
			page = Page.READ
	choice = 0
	wrong = false
	elapsed = 0
	show()
	set_process(page == Page.TITLE)
	queue_redraw()


func _process(delta: float) -> void:
	var last: float = elapsed
	elapsed += delta
	if last < 1.25 and elapsed >= 1.25:
		EventBus.sfx_requested.emit("skillet_bash", -18.0)
	if last < 1.66 and elapsed >= 1.66:
		EventBus.sfx_requested.emit("skillet_bash", -21.0)
	if elapsed >= 2.5:
		set_process(false)
	queue_redraw()


func select(index: int) -> void:
	if page not in [Page.TOWN, Page.KITCHEN]:
		return
	choice = index
	wrong = false
	queue_redraw()
	EventBus.sfx_requested.emit("cursor", -12.0)


func _option_rect(index: int) -> Rect2:
	return Rect2(118 + 185 * index, 238 if page == Page.TOWN else 312, 180, 56)


func pick(point: Vector2, submit: bool = true) -> void:
	if page in [Page.TOWN, Page.KITCHEN]:
		var index: int = int(point.x >= 303)
		if not _option_rect(index).has_point(point):
			return
		if choice != index:
			select(index)
	if submit:
		confirm()


func confirm() -> void:
	if page == Page.TITLE and elapsed < 2.5:
		return
	if page in [Page.TOWN, Page.KITCHEN] and choice == 0:
		wrong = true
		queue_redraw()
		EventBus.sfx_requested.emit("invalid", -12.0)
		return
	match page:
		Page.TOWN, Page.KITCHEN, Page.BAND, Page.RAINE, Page.HILDA:
			EventBus.sfx_requested.emit("quill", -7.0)
		Page.TITLE:
			EventBus.sfx_requested.emit("scan", -10.0)
		_:
			EventBus.sfx_requested.emit("page_turn", -10.0)
	if page in [Page.ADDRESS, Page.SIGNED, Page.TITLE, Page.READ]:
		dismiss()
		turned.emit()
		return
	page += 1
	choice = 0
	wrong = false
	queue_redraw()


func _label(s: String, x: int, y: int, width: int, pixels: int, color: Color) -> void:
	draw_string(get_theme_font("font", "InkTitle"), Vector2(x, y), s, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, color)


func _draw() -> void:
	if not visible:
		return
	if page == Page.TITLE:
		_title()
		return
	draw_rect(Rect2(0, 0, 1080, 655), Color("100e19aa"))
	draw_texture_rect(PAPER, Rect2(50, 84, 980, 510), false)
	draw_line(Vector2(540, 125), Vector2(540, 556), Color("97603d80"), 3)
	for i: int in 2:
		var x: int = 103 + 460 * i
		_label(_ink.columns[i], x, 206, 410, 39, RED)
		for j: int in 4:
			draw_line(Vector2(x, 226 + j * 74), Vector2(x + 410, 226 + j * 74), Color("97603d70"), 1)
	_label(_ink.report, 570, 284, 399, 26, INK)
	_label(_ink.year, 570, 359, 399, 23, RED)
	if page == Page.FRONT:
		draw_rect(Rect2(132, 244, 340, 72), Color("ffe8b6"))
		_label(_ink.home, 132, 292, 340, 33, INK)
		draw_texture_rect(BRIDGE, Rect2(242, 347, 112, 134), false)
		draw_texture_rect_region(FATHER, Rect2(251, 321, 98, 98), Rect2(0, 0, GameConstants.FIELD_CELL, GameConstants.FIELD_CELL), Color("dbac79"))
	else:
		if page >= Page.KITCHEN:
			_label(_ink.town, 105, 284, 404, 32, INK)
		if page >= Page.ADDRESS:
			_label(_ink.place, 105, 359, 404, 32, INK)
		if page >= Page.RAINE:
			_label(_ink.band, 120, 433, 374, 36, RED)
		if page >= Page.HILDA:
			_label(_ink.names[0], 115, 509, 133, 31, INK)
		if page >= Page.SIGNED:
			_label(_ink.names[1], 243, 509, 161, 31, INK)
			_lunchbox()
		if page in [Page.TOWN, Page.KITCHEN]:
			_options()
		elif page < Page.SIGNED:
			draw_texture(QUILL, [Vector2(390, 332), Vector2(166, 406), Vector2(321, 407)][page - Page.BAND])
	_label(_ink.retry if wrong else _ink.prompts[page], 98, 636, 884, 26, GOLD)


func _options() -> void:
	var options: Array = [_ink.home, _ink.town] if page == Page.TOWN else [_ink.inn, _ink.place]
	for i: int in 2:
		var rect: Rect2 = _option_rect(i)
		if choice == i:
			draw_rect(rect, RED)
		_label(options[i], int(rect.position.x), int(rect.position.y) + 38, 180, 26, GOLD if i == choice else INK)


func _lunchbox() -> void:
	draw_rect(Rect2(417, 479, 52, 32), RED, false, 3)
	draw_line(Vector2(415, 490), Vector2(471, 490), RED, 3)
	draw_arc(Vector2(443, 479), 11, PI, TAU, 20, RED, 3)


func _title() -> void:
	var fade: float = clampf(elapsed - 0.5, 0, 1)
	draw_rect(Rect2(0, 0, 1080, 960), NIGHT)
	if fade <= 0:
		return
	var gold := Color(GOLD, fade)
	draw_rect(Rect2(411, 548, 258, 76), Color("edd49a", fade))
	_label(_ink.town, 411, 600, 258, 34, Color(INK, fade))
	draw_rect(Rect2(349, 534, 382, 25), Color("73442a", fade))
	var rise: int = roundi(26 * (1.0 - fade))
	for i: int in 6:
		var end := Vector2(540, 236) + Vector2.UP.rotated(i * PI / 3) * 39 * fade
		draw_line(Vector2(540, 236), end, gold, 2, true)
		draw_circle(end, 4, gold)
	draw_arc(Vector2(540, 236), 30, 0, TAU * fade, 60, gold, 2, true)
	_label(_ink.band, 0, 460 + rise, 1080, 112, Color("744529", fade))
	_label(_ink.band, 0, 455 + rise, 1080, 112, gold)
	draw_line(Vector2(228, 493), Vector2(852, 493), gold, 2)
	if elapsed >= 2.5:
		_label(_ink.prompts[Page.TITLE], 0, 832, 1080, 24, gold)
