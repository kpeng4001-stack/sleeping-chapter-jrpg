class_name MemoryArt
extends RefCounted

const Beat = GameConstants.Memory
const DOOR := Vector2(612, 195)
const WIDTH := 856
const HOME_ORIGIN := Vector2(316, -54)
const WINDOW_CENTER := Vector2(592, 284)
const WINDOW_HIT := Rect2(538, 232, 108, 104)

const PEAR := preload("res://assets/sprites/market/landscape/pear.png")
const IRIS := preload("res://assets/sprites/market/landscape/iris.png")
const STONES := preload("res://assets/sprites/market/landscape/stones.png")
const HAY := preload("res://assets/sprites/market/landscape/hay.png")
const SIGN := preload("res://assets/sprites/market/landscape/east_sign.png")
const FLAGS := preload("res://assets/sprites/market/landscape/flags.png")
const HOME := preload("res://assets/sprites/market/houses/raine_home.png")
const MILL := preload("res://assets/sprites/market/ridge/mill.png")
const SAILS := preload("res://assets/sprites/market/landscape/sails.png")
const BRIDGE := preload("res://assets/sprites/market/landscape/footbridge.png")
const WHEAT := preload("res://assets/sprites/market/landscape/patch.png")
const REEDS := preload("res://assets/sprites/market/ridge/reeds.png")
const ELM := preload("res://assets/sprites/market/landscape/elm.png")
const FATHER := preload("res://assets/sprites/windbell/field/father.png")
const YOUNG_RAINE := preload("res://assets/sprites/windbell/field/young_raine.png")
const RAINE := preload("res://assets/sprites/windbell/field/raine.png")
const CHART := preload("res://assets/sprites/ui/old_bridge_chart.svg")
const PAPER := preload("res://assets/sprites/ui/bindery_paper.png")
const INK := Color("5b3828")
const RED := Color("a44129")
const GOLD := Color("ffdf69")
const DUSK := Color("141724")

var _sky := Starfall.new()
var _field: SubViewport
var _people: Node2D
var _dad: Sprite2D
var _boy: Sprite2D
var _adult: Sprite2D
var _c: Control
var _time: float
var _age: float


func attach(canvas: Control) -> void:
	_field = SubViewport.new()
	_field.size = Vector2i(GameConstants.WORLD_VIEWPORT_WIDTH, GameConstants.WORLD_VIEWPORT_HEIGHT)
	_field.transparent_bg = true
	_field.gui_disable_input = true
	_field.snap_2d_transforms_to_pixel = true
	_field.snap_2d_vertices_to_pixel = true
	canvas.add_child(_field)
	_people = Node2D.new()
	_people.y_sort_enabled = true
	_field.add_child(_people)
	_dad = _person(FATHER)
	_boy = _person(YOUNG_RAINE)
	_adult = _person(RAINE)
	_adult.visible = false


func _person(sheet: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = sheet
	sprite.hframes = sheet.get_width() / GameConstants.FIELD_CELL
	sprite.vframes = sheet.get_height() / GameConstants.FIELD_CELL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = GameConstants.FIELD_PERSON_OFFSET
	_people.add_child(sprite)
	return sprite


func paint(canvas: Control, beat: int, time: float, elapsed: float) -> void:
	_c = canvas
	_time = time
	_age = elapsed
	if beat == Beat.FLASH:
		_sky.paint_flash(canvas, elapsed, time)
		return
	if beat in [Beat.MIST, Beat.WIND]:
		_mist(beat == Beat.WIND)
		return
	_c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	if beat == Beat.CHART:
		_village(false, Vector2(142, 46))
		_c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
		_chart(false, false)
		_c.draw_set_transform(Vector2.ZERO)
		return
	_village(beat == Beat.LIT, HOME_ORIGIN)
	_family(beat)
	_c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
	_c.draw_texture(_field.get_texture(), Vector2.ZERO)
	_c.draw_set_transform(Vector2.ZERO)
	if beat == Beat.WINDOW:
		_window_halo()
	elif beat == Beat.LIT:
		_lit_glow()


func recall(canvas: Control, age: float) -> void:
	_c = canvas
	var turn: float = 1.0 - smoothstep(0.0, 0.32, age)
	_c.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color("24170ebf"))
	_c.draw_set_transform(Vector2(108, -22 + 32 * turn), -0.025 * turn, Vector2(1.6, 1.6))
	_chart(true, true)
	_c.draw_set_transform(Vector2.ZERO)


func _mist(warmer: bool) -> void:
	_c.draw_set_transform(Vector2.ZERO)
	var rect := Rect2(Vector2.ZERO, _c.size)
	_c.draw_rect(rect, DUSK)
	var glow := Color("3b2c38" if warmer else "22283d")
	var band := PackedVector2Array([Vector2(0, 320), Vector2(1080, 320), Vector2(1080, 960), Vector2(0, 960)])
	_c.draw_polygon(band, PackedColorArray([Color(glow, 0.0), Color(glow, 0.0), Color(glow, 0.78), Color(glow, 0.78)]))
	var tint := Color("8d7a6e" if warmer else "56617d", 0.42 if warmer else 0.32)
	_c.draw_texture_rect(MILL, Rect2(442, 134, 196, 258), false, tint)
	_c.draw_set_transform(Vector2(540, 212), _time * 0.24, Vector2(1.6, 1.6))
	_c.draw_texture(SAILS, -SAILS.get_size() * 0.5, tint)
	_c.draw_set_transform(Vector2.ZERO)
	for i: int in 44:
		var rx: float = fposmod(i * 73.0 + _time * (18.0 + i % 5 * 4.0), 1140.0) - 30.0
		var ry: float = 590.0 + float(i * 41 % 220)
		var width: float = 18.0 + float(i % 7) * 9.0
		var alpha: float = 0.12 + 0.08 * sin(_time * 1.4 + i)
		_c.draw_rect(Rect2(rx, ry, width, 2.0), Color("ffe4a8" if warmer else "b8d8e0", alpha))
	for i: int in 24:
		var mx: float = fposmod(i * 157.0 + _time * 22.0, 1080.0)
		var my: float = 120.0 + float(i * 97 % 420) + sin(_time * 1.6 + i) * 14.0
		_c.draw_circle(Vector2(mx, my), 1.6 + float(i % 3) * 0.6, Color("ffe8aa", 0.24 + 0.18 * sin(_time * 2.1 + i)))
	if warmer:
		var ghost: float = smoothstep(0.0, 0.7, _age) * 0.16
		_c.draw_texture_rect(CHART, Rect2(140, 232, 800, 418), false, Color("ffe9bd", ghost))


func _sunset_sky() -> void:
	var top := Color("6a5d82")
	var mid := Color("c9846b")
	var low := Color("f0be7a")
	_c.draw_polygon(PackedVector2Array([Vector2(0, -80), Vector2(WIDTH, -80), Vector2(WIDTH, -20), Vector2(0, -20)]),
		PackedColorArray([top, top, mid, mid]))
	_c.draw_polygon(PackedVector2Array([Vector2(0, -20), Vector2(WIDTH, -20), Vector2(WIDTH, 40), Vector2(0, 40)]),
		PackedColorArray([mid, mid, low, low]))


func _banks() -> void:
	_sunset_sky()
	_c.draw_rect(Rect2(0, 0, WIDTH, 690), Color("95a850"))
	_c.draw_rect(Rect2(0, 170, WIDTH, 60), Color("dcad69"))
	_c.draw_rect(Rect2(230, 444, 80, 246), Color("dcad69"))
	for i: int in 680:
		var p := Vector2(i * 97 % WIDTH, i * i * 31 % 680)
		_c.draw_rect(Rect2(p, Vector2(3, 2)), Color("ffee9d70"))
	_c.draw_rect(Rect2(0, 232, WIDTH, 214), Color("407e85"))
	for i: int in 346:
		var x: float = fposmod(i * 53 + _time * 12, WIDTH)
		_c.draw_rect(Rect2(int(x), 235 + i * 47 % 205, 4 + i % 12, 1), Color("c0e6c780"))
	for i: int in 9:
		_c.draw_texture(WHEAT, Vector2(i * 102 - 28, -12))
	for x: int in [-74, 28, 130, 311, 413, 515]:
		_c.draw_texture(WHEAT, Vector2(x, 444))
		_c.draw_texture(WHEAT, Vector2(x, 556))
	for x: int in [-12, 38, 143, 342, 458, 504, 650, 724, 800]:
		_c.draw_texture_rect(REEDS, Rect2(x, 205 + x % 7, 54, 35), false)
		_c.draw_texture_rect(REEDS, Rect2(x + 23, 418, 64, 39), false)
	for spot: Vector2 in [Vector2(70, 304), Vector2(385, 370), Vector2(642, 296), Vector2(151, 403)]:
		_c.draw_texture_rect(STONES, Rect2(spot, Vector2(42, 26)), false)
		_c.draw_texture(IRIS, spot + Vector2(-20, 4))
	_c.draw_texture_rect_region(BRIDGE, Rect2(214, 216, 112, 112), Rect2(0, 0, 112, 112))
	_c.draw_texture_rect_region(BRIDGE, Rect2(214, 328, 112, 144), Rect2(0, 16, 112, 144))
	_c.draw_texture(HAY, Vector2(142, 480))
	_c.draw_texture(PEAR, Vector2(340, 405))
	_c.draw_texture(ELM, Vector2(0, 390))


func _village(lit: bool, view: Vector2) -> void:
	var origin: Vector2 = -2.0 * view
	_c.draw_set_transform(origin, 0.0, Vector2(2, 2))
	_banks()
	for x: int in [-72, 130, 292, 375, 454, 672, 758]:
		_c.draw_texture_rect(PEAR if x in [130, 375, 672] else ELM, Rect2(x, 43, 132, 130), false)
	_c.draw_texture_rect(FLAGS, Rect2(355, 83, 152, 32), false)
	_c.draw_texture_rect(SIGN, Rect2(318, 125, 42, 52), false)
	_c.draw_texture_rect(HAY, Rect2(477, 130, 54, 48), false)
	_c.draw_texture_rect(MILL, Rect2(213, 30, 114, 150), false)
	_c.draw_set_transform(origin + Vector2(540, 195), _time * 0.43, Vector2(1.55, 1.55))
	_c.draw_texture(SAILS, -SAILS.get_size() / 2)
	_c.draw_set_transform(origin, 0.0, Vector2(2, 2))
	for x: int in [94, int(DOOR.x)]:
		_c.draw_texture_rect(HOME, Rect2(x - 67, 46, 134, 134), false, Color("a2c7cb") if x == 94 else Color.WHITE)
		_pinwheel(Vector2(x + 24, 85), x == int(DOOR.x))
		if lit and x == int(DOOR.x):
			var bloom: float = smoothstep(0.0, 0.45, _age)
			_c.draw_circle(Vector2(x, 88), 26.0 * (0.7 + 0.3 * bloom), Color("ffee76", 0.54 * bloom))
			_c.draw_circle(Vector2(x, 88), 8.0, Color(GOLD, bloom))
	_c.draw_rect(Rect2(0, -80, WIDTH, 770), Color("ff9f3b", 0.14))


func _family(beat: int) -> void:
	_people.position = -HOME_ORIGIN
	var decade: float = smoothstep(0.75, 1.75, _age) if beat == Beat.LIT else 0.0
	_dad.visible = decade < 0.99
	_boy.visible = decade < 0.99
	_adult.visible = beat == Beat.LIT and decade > 0.01
	_dad.modulate.a = 1.0 - decade
	_boy.modulate.a = 1.0 - decade
	_adult.modulate.a = decade
	_dad.position = (DOOR + Vector2(26, 8)).round()
	_dad.frame_coords = Vector2i(floori(_time * 1.55) % GameConstants.IDLE_FRAMES, 1)
	_boy.position = (DOOR + Vector2(-34, 10)).round()
	_boy.frame_coords = Vector2i(floori(_time * 1.9) % GameConstants.IDLE_FRAMES, 3)
	_adult.position = (DOOR + Vector2(-18, 10)).round()
	_adult.frame_coords = Vector2i(floori(_time * 1.65) % GameConstants.IDLE_FRAMES, 2)


func _window_halo() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 4.2)
	_c.draw_circle(WINDOW_CENTER, 46.0 + 10.0 * pulse, Color("ffe58f", 0.12 + 0.08 * pulse))
	_c.draw_rect(WINDOW_HIT, Color("ffdf69", 0.55 + 0.32 * pulse), false, 3.0)
	TrailMark.paint(_c, WINDOW_CENTER + Vector2(0, -48), InputPrompts.key(GameConstants.ACTION_INTERACT, GameState.gamepad_mode), _time, Vector2.DOWN)


func _lit_glow() -> void:
	var bloom: float = smoothstep(0.0, 0.5, _age)
	var dusk_shift: float = smoothstep(0.7, 1.8, _age)
	if dusk_shift > 0.0:
		_c.draw_rect(Rect2(Vector2.ZERO, _c.size), Color("0d1629", dusk_shift * 0.48))
	for i: int in 5:
		var r: float = (28.0 + i * 24.0) * (0.75 + 0.25 * bloom)
		_c.draw_circle(WINDOW_CENTER, r, Color("ffea8a", (0.14 - i * 0.022) * bloom))
	_c.draw_circle(WINDOW_CENTER, 14.0 * bloom, Color("fff8cf", 0.92 * bloom))


func _pinwheel(center: Vector2, broken: bool) -> void:
	for i: int in (3 if broken else 4):
		var end: Vector2 = center + Vector2.RIGHT.rotated(i * PI / 2 + 0.3) * 16
		_c.draw_line(center, end, INK, 6)
		_c.draw_line(center, end, Color("ffec99") if i % 2 else Color("f35e45"), 4)
	_c.draw_circle(center, 3, GOLD)


func _chart(lit: bool, recalled: bool) -> void:
	if not recalled:
		_c.draw_rect(Rect2(0, 0, 540, 480), Color("24170ebf"))
	_c.draw_texture_rect(PAPER, Rect2(28, 57, 484, 288), false)
	_c.draw_texture_rect(CHART, Rect2(50, 86, 440, 230), false)
	_c.draw_rect(Rect2(47, 83, 446, 236), Color("956538"), false, 0.8)
	_c.draw_texture_rect(BRIDGE, Rect2(246, 235, 48, 76), false)
	_c.draw_texture_rect(MILL, Rect2(232, 90, 76, 92), false)
	_c.draw_texture_rect(SAILS, Rect2(226, 84, 88, 88), false)
	var x: int = 420
	_c.draw_texture_rect(HOME, Rect2(x - 42, 104, 84, 84), false)
	_pinwheel(Vector2(x + 15, 129), true)
	_c.draw_line(Vector2(270, 308), Vector2(270, 190), RED, 3)
	_c.draw_line(Vector2(270, 190), Vector2(x, 190), RED, 3)
	if lit:
		_c.draw_circle(Vector2(x, 130), 10, GOLD)
	else:
		_c.draw_circle(Vector2(x, 130), 9, Color("fff3c499"))
		_c.draw_arc(Vector2(x, 130), 10, 0.0, TAU, 24, RED, 1.5, true)
	for fold: int in [401, 409]:
		_c.draw_line(Vector2(fold, 80), Vector2(fold, 326), Color("724b3266"), 2)
