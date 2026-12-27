class_name MemoryArt
extends RefCounted

const Beat = GameConstants.Memory
const BRIDGE_START := Vector2(270, 500)
const DOOR := Vector2(612, 195)
const WIDTH := 856
const PEAR := preload("res://assets/sprites/market/landscape/pear.png")
const IRIS := preload("res://assets/sprites/market/landscape/iris.png")
const STONES := preload("res://assets/sprites/market/landscape/stones.png")
const HAY := preload("res://assets/sprites/market/landscape/hay.png")
const SIGN := preload("res://assets/sprites/market/landscape/east_sign.png")
const FLAGS := preload("res://assets/sprites/market/landscape/flags.png")
const HOME := preload("res://assets/sprites/market/houses/raine_home.png")
const INN := preload("res://assets/sprites/market/houses/windbell_inn.png")
const MILL := preload("res://assets/sprites/market/ridge/mill.png")
const SAILS := preload("res://assets/sprites/market/landscape/sails.png")
const BRIDGE := preload("res://assets/sprites/market/landscape/footbridge.png")
const WHEAT := preload("res://assets/sprites/market/landscape/patch.png")
const REEDS := preload("res://assets/sprites/market/ridge/reeds.png")
const ELM := preload("res://assets/sprites/market/landscape/elm.png")
const FATHER := preload("res://assets/sprites/windbell/field/father.png")
const YOUNG_RAINE := preload("res://assets/sprites/windbell/field/young_raine.png")
const RAINE := preload("res://assets/sprites/windbell/field/raine.png")
const HILDA := preload("res://assets/sprites/windbell/field/hilda.png")
const CHART := preload("res://assets/sprites/ui/old_bridge_chart.svg")
const QUILL := preload("res://assets/sprites/ui/survey_quill.svg")
const PAPER := preload("res://assets/sprites/ui/bindery_paper.png")
const INK := Color("5b3828")
const RED := Color("a44129")
const GOLD := Color("ffdf69")

const STRIDE := 48.0

var _sky := Starfall.new()
var _field: SubViewport
var _people: Node2D
var _dad: Sprite2D
var _boy: Sprite2D
var _boy_stride: float = 0
var _dad_stride: float = 0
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


func _person(sheet: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = sheet
	sprite.hframes = sheet.get_width() / GameConstants.FIELD_CELL
	sprite.vframes = sheet.get_height() / GameConstants.FIELD_CELL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = GameConstants.FIELD_PERSON_OFFSET
	_people.add_child(sprite)
	return sprite


func advance(child_distance: float, father_distance: float, running: bool = false) -> bool:
	var previous: float = _boy_stride
	_boy_stride = _step(_boy, _boy_stride, child_distance, running)
	_dad_stride = _step(_dad, _dad_stride, father_distance, running)
	return child_distance > 0.001 and FieldStride.landed(previous, _boy_stride)


func _step(sprite: Sprite2D, phase: float, distance: float, running: bool) -> float:
	if distance <= 0.001:
		sprite.frame_coords.x = 0
		return 0.0
	var cycle: float = FieldStride.cycle(phase, distance, GameConstants.RUN_STRIDE if running else STRIDE)
	var start: int = GameConstants.IDLE_FRAMES + (GameConstants.STRIDE_FRAMES if running else 0)
	sprite.frame_coords.x = start + FieldStride.frame(cycle, GameConstants.STRIDE_FRAMES)
	return cycle


func paint(canvas: Control, beat: int, child: Vector2, father: Vector2, right: bool, time: float, elapsed: float, facing: int) -> void:
	_c = canvas
	_time = time
	_age = elapsed
	_c.draw_set_transform(Vector2.ZERO, 0, Vector2(2, 2))
	if beat >= Beat.STARS:
		_sky.paint(canvas, beat, elapsed, time)
	elif beat >= Beat.STOVE:
		_night(beat)
	elif beat in [Beat.PLACE, Beat.WRONG, Beat.TRACE, Beat.TURN, Beat.CREASE, Beat.POST]:
		_village(Beat.WAIT, Vector2(270, 218))
		_c.draw_set_transform(Vector2.ZERO, 0, Vector2(2, 2))
		_chart(beat, right)
	else:
		_village(beat, child)
		_family(beat, child, father, facing)
		_c.draw_set_transform(Vector2.ZERO, 0, Vector2(2, 2))
		_c.draw_texture(_field.get_texture(), Vector2.ZERO)
	_c.draw_set_transform(Vector2.ZERO)


func _night_figure(sheet: Texture2D, foot: Vector2, row: int, size: int) -> void:
	var side: int = GameConstants.FIELD_CELL
	var anchor: Vector2 = (Vector2(0.5, 0.9375) * size).round()
	_c.draw_texture_rect_region(sheet, Rect2(foot - anchor, Vector2.ONE * size), Rect2(0, row * side, side, side))


static func view_origin(child: Vector2) -> Vector2:
	return (child - Vector2(270, 297)).clamp(Vector2.ZERO, Vector2(WIDTH - 540, BRIDGE_START.y - 297)).round()


func _banks() -> void:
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


func _village(beat: int, child: Vector2) -> void:
	var origin: Vector2 = -2 * view_origin(child)
	_c.draw_set_transform(origin, 0, Vector2(2, 2))
	_banks()
	for x: int in [-72, 130, 292, 375, 454, 672, 758]:
		_c.draw_texture_rect(PEAR if x in [130, 375, 672] else ELM, Rect2(x, 43, 132, 130), false)
	_c.draw_texture_rect(FLAGS, Rect2(355, 83, 152, 32), false)
	_c.draw_texture_rect(SIGN, Rect2(318, 125, 42, 52), false)
	_c.draw_texture_rect(HAY, Rect2(477, 130, 54, 48), false)
	_c.draw_texture_rect(MILL, Rect2(213, 30, 114, 150), false)
	_c.draw_set_transform(origin + Vector2(540, 195), _time * 0.43, Vector2(1.55, 1.55))
	_c.draw_texture(SAILS, -SAILS.get_size() / 2)
	_c.draw_set_transform(origin, 0, Vector2(2, 2))
	for x: int in [94, int(DOOR.x)]:
		_c.draw_texture_rect(HOME, Rect2(x - 67, 46, 134, 134), false, Color("a2c7cb") if x == 94 else Color.WHITE)
		_pinwheel(Vector2(x + 24, 85), x == DOOR.x)
		if beat >= Beat.LAMP and x == DOOR.x:
			_c.draw_circle(Vector2(x, 88), 23, Color("ffee7677"))
			_c.draw_circle(Vector2(x, 88), 7, GOLD)
	_c.draw_rect(Rect2(0, 0, WIDTH, 690), Color("ffac3515"))
	if beat <= Beat.PENCIL:
		var approach: float = _approach(beat)
		var tip := Vector2(274 + approach * 20, BRIDGE_START.y - 7)
		_c.draw_line(tip, tip + Vector2(12, -4), RED, 4)
		_c.draw_circle(tip, 2, GOLD)
		_c.draw_arc(tip, 12 + sin(_time * 5), 0, TAU, 24, GOLD, 2)


func _approach(beat: int) -> float:
	return clampf(_age * 1.8, 0, 1) if beat == Beat.BOOTS else 1.0


func _family(beat: int, child: Vector2, father: Vector2, facing: int) -> void:
	_people.position = -view_origin(child)
	var approach: float = _approach(beat)
	var walking_home: bool = beat == Beat.CHASE and father.x < DOOR.x
	var dad: Vector2 = father + Vector2(0, (1 - approach) * 32)
	var boy: Vector2 = child + Vector2(0, (1 - approach) * 65)
	if beat >= Beat.LAMP:
		boy = DOOR + Vector2(-38, 13)
	var direction: int = 0
	if beat == Beat.LEAD:
		direction = 2
	elif beat == Beat.CHASE:
		direction = 2 if dad.y > DOOR.y else (3 if walking_home else 1)
	elif beat >= Beat.LAMP:
		direction = 1
	elif beat >= Beat.WAIT:
		direction = 3 if boy.x > dad.x else 1
	if beat >= Beat.BOOT:
		direction += 4
	var boy_direction: int = facing
	if beat >= Beat.LAMP:
		boy_direction = 3
	elif beat <= Beat.PENCIL or beat == Beat.PAPER:
		boy_direction = 1
	if beat == Beat.BOOTS and approach < 1.0:
		_step(_dad, 0.0, approach * 32, false)
		_step(_boy, 0.0, approach * 65, false)
	else:
		if _dad.frame_coords.x < GameConstants.IDLE_FRAMES or beat == Beat.BOOTS:
			_dad.frame_coords.x = floori(_time * 1.55) % GameConstants.IDLE_FRAMES
		if _boy.frame_coords.x < GameConstants.IDLE_FRAMES or beat == Beat.BOOTS:
			_boy.frame_coords.x = floori(_time * 1.9) % GameConstants.IDLE_FRAMES
	_dad.position = dad.round()
	_dad.frame_coords.y = direction
	_boy.position = boy.round()
	_boy.frame_coords.y = boy_direction


func _pinwheel(center: Vector2, broken: bool) -> void:
	for i: int in (3 if broken else 4):
		var end: Vector2 = center + Vector2.RIGHT.rotated(i * PI / 2 + 0.3) * 16
		_c.draw_line(center, end, INK, 6)
		_c.draw_line(center, end, Color("ffec99") if i % 2 else Color("f35e45"), 4)
	_c.draw_circle(center, 3, GOLD)


static func house_at(point: Vector2) -> int:
	for i: int in 2:
		if Rect2(66 + i * 300, 95, 108, 106).has_point(point / 2):
			return i
	return -1


func recall(canvas: Control, age: float) -> void:
	_c = canvas
	var turn: float = 1.0 - smoothstep(0.0, 0.32, age)
	_c.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color("24170ebf"))
	_c.draw_set_transform(Vector2(108, -22 + 32 * turn), -0.025 * turn, Vector2(1.6, 1.6))
	_chart(Beat.CREASE, true, true)
	_c.draw_set_transform(Vector2.ZERO)


func _chart(beat: int, right: bool, recalled: bool = false) -> void:
	if not recalled:
		_c.draw_rect(Rect2(0, 0, 540, 480), Color("24170ebf"))
	_c.draw_texture_rect(PAPER, Rect2(28, 57, 484, 288), false)
	_c.draw_texture_rect(CHART, Rect2(50, 86, 440, 230), false)
	_c.draw_rect(Rect2(47, 83, 446, 236), Color("956538"), false, 0.8)
	_c.draw_texture_rect(BRIDGE, Rect2(246, 235, 48, 76), false)
	_c.draw_texture_rect(MILL, Rect2(232, 90, 76, 92), false)
	_c.draw_texture_rect(SAILS, Rect2(226, 84, 88, 88), false)
	var x: int = 420 if right else 120
	if beat in [Beat.PLACE, Beat.WRONG]:
		_c.draw_texture_rect(HOME, Rect2(540 - x - 42, 104, 84, 84), false, Color("ffffff95"))
		_pinwheel(Vector2(540 - x + 15, 129), not right)
	if beat in [Beat.PLACE, Beat.WRONG, Beat.TURN]:
		_c.draw_circle(Vector2(x, 151), 51, Color("fff1b2ab"))
		_c.draw_arc(Vector2(x, 151), 52, -1.2, 5.5, 56, RED, 2.0, true)
	_c.draw_texture_rect(HOME, Rect2(x - 42, 104, 84, 84), false)
	_pinwheel(Vector2(x + 15, 129), right)
	var tip := Vector2(270, 219)
	_c.draw_line(Vector2(270, 308), tip, RED, 3)
	if beat >= Beat.TURN:
		tip.y = 190
		_c.draw_line(Vector2(270, 219), tip, RED, 3)
	if beat >= Beat.CREASE:
		_c.draw_line(tip, Vector2(x, 190), RED, 3)
		_c.draw_circle(Vector2(x, 130), 10, GOLD)
		for fold: int in [401, 409]:
			_c.draw_line(Vector2(fold, 80), Vector2(fold, 326), Color("724b3266"), 2)
	elif beat in [Beat.PLACE, Beat.WRONG]:
		tip = Vector2(x + 31, 185)
	else:
		_c.draw_dashed_line(tip, Vector2(x, 190) if beat == Beat.TURN else Vector2(270, 171), RED, 2, 5)
		_c.draw_circle(tip, 5, GOLD)
		_c.draw_circle(tip, 4, RED, false, 1.5)
	if beat < Beat.CREASE:
		_c.draw_texture_rect(QUILL, Rect2(tip - Vector2(2, 48), Vector2(38, 49)), false)
	if beat == Beat.POST:
		_c.draw_set_transform(Vector2.ZERO)
		_c.draw_style_box(_c.get_theme_stylebox("panel", "HudRibbonRight"), Rect2(112, 463, 402, 66))
		_c.draw_string(_c.get_theme_font("font", "InkTitle"), Vector2(112, 504), DataManager.journey.address, HORIZONTAL_ALIGNMENT_CENTER, 402, 21, Color("ffedc3"))


func _night(beat: int) -> void:
	_c.draw_texture_rect(Starfall.NIGHT, Rect2(0, -47, 540, 480), false, Color("adbada"))
	_c.draw_rect(Rect2(0, 290, 540, 190), Color("4b4262"))
	for i: int in 226:
		var pos := Vector2(i * 139 % 540, 293 + i * 57 % 129)
		_c.draw_rect(Rect2(pos, Vector2(4 + i % 9, 2)), Color("8c799030"))
	for x: int in [82, 204, 307, 421, 497]:
		_c.draw_texture_rect(ELM, Rect2(x - 37, 157 + x % 13, 145, 150), false, Color("596599"))
	_c.draw_texture_rect(INN, Rect2(-37, 44, 328, 315), false, Color("ccc4db"))
	for i: int in 7:
		_c.draw_circle(Vector2(163, 286), 177 - i * 21, Color("ffc2760b"))
	for x: int in [292, 362]:
		_c.draw_circle(Vector2(x, 336), 13, Color("0f122a87"))
	_night_figure(HILDA, Vector2(362, 338), 1, 99)
	_night_figure(RAINE, Vector2(292, 338), 3, 93)
	if beat != Beat.STILL:
		for i: int in 30:
			var at := Vector2(fposmod(_time * 44 + i * 137, 540), 158 + i * 149 % 156 + sin(_time * 2 + i) * 9)
			_c.draw_rect(Rect2(at, Vector2(2, 1)), Color("ffdf97a5"))
