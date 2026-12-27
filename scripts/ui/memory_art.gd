class_name MemoryArt
extends RefCounted

const Beat = GameConstants.Memory
const HOME := preload("res://assets/sprites/market/houses/raine_home.png")
const INN := preload("res://assets/sprites/market/houses/windbell_inn.png")
const MILL := preload("res://assets/sprites/market/ridge/mill.png")
const SAILS := preload("res://assets/sprites/market/landscape/sails.png")
const BRIDGE := preload("res://assets/sprites/market/landscape/footbridge.png")
const WHEAT := preload("res://assets/sprites/market/landscape/patch.png")
const REEDS := preload("res://assets/sprites/market/ridge/reeds.png")
const ELM := preload("res://assets/sprites/market/landscape/elm.png")
const RAINE := preload("res://assets/sprites/windbell/field/raine.png")
const HILDA := preload("res://assets/sprites/windbell/field/hilda.png")
const PAPER := preload("res://assets/sprites/ui/bindery_paper.png")
const INK := Color("5b3828")
const RED := Color("a44129")
const GOLD := Color("ffdf69")
const NIGHT := Color("13253f")

var _c: Control
var _time: float
var _age: float


func paint(canvas: Control, beat: int, child: Vector2, father: Vector2, right: bool, time: float, elapsed: float, facing: int, walking: bool) -> void:
	_c = canvas
	_time = time
	_age = elapsed
	_c.draw_set_transform(Vector2.ZERO, 0, Vector2(2, 2))
	if beat >= Beat.STOVE:
		_night(beat)
	elif beat in [Beat.PLACE, Beat.WRONG, Beat.TRACE, Beat.TURN, Beat.CREASE, Beat.POST]:
		_chart(beat, right)
	else:
		_village(beat, child, father, facing, walking)
	_c.draw_set_transform(Vector2.ZERO)


func _figure(sheet: Texture2D, foot: Vector2, row: int, size: float, moving: bool, tint: Color = Color.WHITE) -> void:
	var frame: int = int(_time * 10) % 6 if moving else 0
	_c.draw_circle(foot - Vector2(0, 4), size * 0.15, Color("42322e66"))
	_c.draw_texture_rect_region(sheet, Rect2(foot.round() - Vector2(size / 2, size), Vector2.ONE * size), Rect2(frame * 64, row * 64, 64, 64), tint)


func _village(beat: int, child: Vector2, father: Vector2, facing: int, walking: bool) -> void:
	_c.draw_rect(Rect2(0, 0, 540, 480), Color("95a850"))
	_c.draw_rect(Rect2(0, 170, 540, 60), Color("dcad69"))
	for i: int in 440:
		var p := Vector2(i * 97 % 540, i * i * 31 % 360)
		_c.draw_rect(Rect2(p, Vector2(3, 2)), Color("ffee9d70"))
	_c.draw_rect(Rect2(0, 232, 540, 106), Color("407e85"))
	for i: int in 126:
		var x: float = fposmod(i * 53 + _time * 12, 540)
		_c.draw_rect(Rect2(int(x), 235 + i * 47 % 99, 4 + i % 12, 1), Color("c0e6c780"))
	for i: int in 6:
		_c.draw_texture(WHEAT, Vector2(i * 102 - 28, -12))
		_c.draw_texture(WHEAT, Vector2(i * 102 - 28, 330))
	for x: int in [-12, 38, 143, 342, 458, 486]:
		_c.draw_texture_rect(REEDS, Rect2(x, 205 + x % 7, 54, 35), false)
		_c.draw_texture_rect(REEDS, Rect2(x + 23, 307, 64, 39), false)
	for x: int in [-72, 130, 282, 448]:
		_c.draw_texture_rect(ELM, Rect2(x, 43, 132, 130), false)
	_c.draw_texture_rect(BRIDGE, Rect2(216, 217, 108, 144), false)
	_c.draw_texture_rect(MILL, Rect2(213, 30, 114, 150), false)
	_c.draw_set_transform(Vector2(540, 195), _time * 0.43, Vector2(1.55, 1.55))
	_c.draw_texture(SAILS, -SAILS.get_size() / 2)
	_c.draw_set_transform(Vector2.ZERO, 0, Vector2(2, 2))
	for x: int in [94, 442]:
		_c.draw_texture_rect(HOME, Rect2(x - 67, 46, 134, 134), false, Color("a2c7cb") if x == 94 else Color.WHITE)
		_pinwheel(Vector2(x + 24, 85), x == 442)
		if beat >= Beat.LAMP and x == 442:
			_c.draw_circle(Vector2(x, 88), 23, Color("ffee7677"))
			_c.draw_circle(Vector2(x, 88), 7, GOLD)
	_c.draw_rect(Rect2(0, 0, 540, 380), Color("ffac3515"))
	var approach: float = clampf(_age * 1.8, 0, 1) if beat == Beat.BOOTS else 1.0
	var walking_home: bool = beat == Beat.CHASE and father.x < 442
	var dad: Vector2 = father + Vector2(0, (1 - approach) * 32)
	var boy: Vector2 = child + Vector2(0, (1 - approach) * 65)
	if beat >= Beat.LAMP:
		boy = Vector2(404, 208)
	_figure(RAINE, dad, 1 if beat >= Beat.LAMP else (3 if walking_home else 0), 80, walking_home or (walking and beat == Beat.LEAD), Color("e6ba84"))
	if beat >= Beat.BOOT:
		for side: int in [-1, 1]:
			_c.draw_rect(Rect2(dad.x + side * 9 - 5, dad.y - 13, 10, 6), Color("e9b077"))
		for i: int in 2:
			var pos: Vector2 = dad + Vector2(14 + i * 6, -29 if beat >= Beat.CHASE else -5)
			_c.draw_rect(Rect2(pos, Vector2(5, 10)), INK)
			_c.draw_rect(Rect2(pos + Vector2(2, 7), Vector2(6, 4)), INK)
			if beat >= Beat.SOCK:
				_c.draw_rect(Rect2(pos, Vector2(5, 3)), Color("f7e4ba"))
	_figure(RAINE, boy, 3 if beat >= Beat.LAMP else facing, 46, walking)
	if beat <= Beat.PENCIL:
		var tip := Vector2(274 + approach * 20, 343)
		_c.draw_line(tip, tip + Vector2(12, -4), RED, 4)
		_c.draw_circle(tip, 2, GOLD)
		_c.draw_arc(tip, 12 + sin(_time * 5), 0, TAU, 24, GOLD, 2)


func _pinwheel(center: Vector2, broken: bool) -> void:
	for i: int in (3 if broken else 4):
		var end: Vector2 = center + Vector2.RIGHT.rotated(i * PI / 2 + 0.3) * 16
		_c.draw_line(center, end, INK, 6)
		_c.draw_line(center, end, Color("ffec99") if i % 2 else Color("f35e45"), 4)
	_c.draw_circle(center, 3, GOLD)


func _chart(beat: int, right: bool) -> void:
	_c.draw_rect(Rect2(0, 0, 540, 480), INK)
	_c.draw_texture_rect(PAPER, Rect2(32, 65, 476, 286), false)
	_c.draw_rect(Rect2(43, 81, 454, 127), Color("ebc77488"))
	_c.draw_dashed_line(Vector2(40, 208), Vector2(500, 208), INK, 1, 6)
	_c.draw_line(Vector2(40, 277), Vector2(500, 277), Color("63969b"), 32)
	_c.draw_texture_rect(BRIDGE, Rect2(246, 239, 48, 76), false)
	_c.draw_texture_rect(MILL, Rect2(232, 90, 76, 92), false)
	_c.draw_texture_rect(SAILS, Rect2(226, 84, 88, 88), false)
	var x: int = 420 if right else 120
	_c.draw_rect(Rect2(x - 54, 95, 108, 106), Color("ffefa6ab"))
	_c.draw_texture_rect(HOME, Rect2(x - 42, 104, 84, 84), false)
	_c.draw_line(Vector2(270, 332), Vector2(270, 224), RED, 3)
	if beat >= Beat.TURN:
		_c.draw_line(Vector2(270, 224), Vector2(270, 190), RED, 3)
	if beat >= Beat.CREASE:
		_c.draw_line(Vector2(270, 190), Vector2(x, 190), RED, 3)
		_c.draw_circle(Vector2(x, 130), 10, GOLD)
		for fold: int in [401, 409]:
			_c.draw_line(Vector2(fold, 80), Vector2(fold, 343), Color("724b3266"), 2)
		if beat == Beat.POST:
			_c.draw_set_transform(Vector2.ZERO)
			_c.draw_rect(Rect2(114, 450, 400, 74), Color("fff2bd"))
			_c.draw_string(_c.get_theme_font("font"), Vector2(132, 497), DataManager.journey.address, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, INK)
	else:
		_c.draw_rect(Rect2(x - 54, 95, 108, 106), RED, false, 2)


func _night(beat: int) -> void:
	_c.draw_rect(Rect2(0, 0, 540, 480), NIGHT)
	for i: int in 153:
		_c.draw_circle(Vector2(i * 97 % 540, i * i * 13 % 285), 0.9 + sin(_time + i) * 0.5, Color("ffefae"))
	for i: int in 8:
		_c.draw_circle(Vector2(i * 83, 324), 69 + i % 3 * 9, Color("283956"))
	_c.draw_rect(Rect2(0, 306, 540, 70), Color("665669"))
	for i: int in 5:
		_c.draw_texture_rect(ELM, Rect2(310 + i * 52, 202 + i % 2 * 15, 111, 115), false, Color("596599"))
	_c.draw_texture_rect(INN, Rect2(12, 146, 242, 222), false, Color("9f9bc7"))
	_figure(HILDA, Vector2(330, 340), 1, 86, false)
	_figure(RAINE, Vector2(266, 346), 3, 81, false)
	if beat == Beat.STARS:
		for i: int in 6:
			var dir := Vector2.RIGHT.rotated(PI * i / 3 + 0.24)
			var tip := Vector2(270, 147) + dir * (14 + 200 * minf(_age, 1.25))
			_c.draw_line(tip - dir * 85, tip, Color("89d9ff"), 2)
			_c.draw_circle(tip, 5, GOLD)
			_c.draw_circle(tip, 12, Color("ffffa942"))
	if beat >= Beat.COPY:
		_c.draw_set_transform(Vector2.ZERO)
		_decree(Vector2(253, 252), GOLD, NIGHT, 64)
		if beat >= Beat.BUNS:
			var paper := Color("fbe4ac")
			var shift: float = minf(1, _age * 2) * 44 if beat == Beat.TEAR else 0.0
			_c.draw_rect(Rect2(178 - shift, 329, 340, 176), paper)
			_c.draw_rect(Rect2(518 + shift, 329, 358, 176), paper)
			_decree(Vector2(548 + shift, 431), INK, paper, 32)
			_c.draw_dashed_line(Vector2(518 + shift, 329), Vector2(518 + shift, 505), INK, 2, 6)
			_c.draw_set_transform(Vector2(-shift, 0))
			_c.draw_polyline(PackedVector2Array([Vector2(236, 470), Vector2(236, 395), Vector2(313, 395), Vector2(313, 354)]), INK, 9)
			_c.draw_dashed_line(Vector2(288, 452), Vector2(432, 394), RED, 3, 7)
			for x: int in [413, 450]:
				_c.draw_circle(Vector2(x, 392), 18, Color("c57c32"))
				_c.draw_line(Vector2(x - 6, 393), Vector2(x + 4, 382), GOLD, 4)


func _decree(pos: Vector2, ink: Color, background: Color, pixels: int) -> void:
	_c.draw_string(_c.get_theme_font("font"), pos, DataManager.journey.inscription, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, ink)
	_c.draw_rect(Rect2(pos + Vector2(pixels * 1.78, -pixels * 0.1), Vector2.ONE * pixels * 0.24), background)
