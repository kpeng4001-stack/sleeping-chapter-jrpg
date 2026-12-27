class_name MemoryCaption
extends Control

const Beat = GameConstants.Memory
const LOCATION := Rect2(18, 12, 386, 92)
const ACTION := Rect2(844, 12, 218, 58)
const SKIP := Rect2(128, 824, 398, 64)
const RESUME := Rect2(595, 824, 316, 64)
const CARD := Rect2(40, 702, 1000, 236)
const PROMPT := Rect2(40, 782, 1000, 156)
const COMPASS := preload("res://assets/sprites/ui/atlas_pin.svg")
const FATHER := preload("res://assets/sprites/portraits/father.png")
const SON := preload("res://assets/sprites/portraits/young_raine.png")
const RAINE := preload("res://assets/sprites/portraits/raine.png")
const HILDA := preload("res://assets/sprites/portraits/hilda.png")
const CREAM := Color("fff1cd")
const RED := Color("922f1c")

@onready var bust: TextureRect = $Bust
@onready var body: Label = $Body
@onready var speaker: PanelContainer = $Speaker

var replaying: bool = false
var _beat: int = Beat.BOOTS
var _lines: Array
var _skip: bool
var _advance: bool
var _hover: Rect2


func present(beat: int, skipping: bool, advance: bool = true) -> void:
	_beat = beat
	_skip = skipping
	_advance = advance
	_hover = Rect2()
	_lines = DataManager.journey.prelude[Beat.keys()[beat].to_lower()]
	var portrait: Texture2D
	match beat:
		Beat.BOOTS, Beat.LAMP, Beat.AWAY:
			portrait = FATHER
		Beat.BACK, Beat.PAPER, Beat.WRONG, Beat.LATE, Beat.PROMISE, Beat.CREASE:
			portrait = SON
		Beat.CHIMNEY, Beat.COPY:
			portrait = RAINE
		Beat.STOVE, Beat.STILL, Beat.GUARD, Beat.BUNS:
			portrait = HILDA
	bust.texture = portrait
	bust.visible = not skipping and portrait != null
	bust.flip_h = portrait == HILDA
	var right: bool = portrait in [FATHER, HILDA]
	bust.position.x = 746 if right else 36
	speaker.visible = bust.visible
	speaker.position.x = bust.position.x + 19
	$Speaker/Name.text = _lines[0] if bust.visible else ""
	body.visible = not skipping and advance
	body.text = "\n".join(_lines.slice(1))
	if bust.visible:
		body.position = Vector2(88 if right else 342, 743)
		body.size = Vector2(648, 130)
	elif _is_prompt():
		body.position = Vector2(198, 827)
		body.size = Vector2(790, 69)
	else:
		body.position = Vector2(228, 766)
		body.size = Vector2(765, 104)
	queue_redraw()


func show_direction(instruction: String) -> void:
	if instruction.is_empty():
		instruction = _lines[1]
	if body.text != instruction:
		body.text = instruction


func _is_prompt() -> bool:
	return _beat in [Beat.PENCIL, Beat.LEAD, Beat.WAIT, Beat.BOOT, Beat.SOCK, Beat.PLACE, Beat.LOOK, Beat.TRACE, Beat.TURN, Beat.CHASE]


func hover(point: Vector2) -> void:
	var next := Rect2()
	for rect: Rect2 in ([SKIP, RESUME] if _skip else [ACTION]):
		if rect.has_point(point):
			next = rect
	if next != _hover:
		_hover = next
		queue_redraw()


func _label(at: Vector2, text: String, pixels: int, color: Color, width: int = -1, bold: bool = false) -> void:
	var font: Font = get_theme_font("font", "InkTitle" if bold else "Label")
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT, width, pixels, color)


func _choice(rect: Rect2, text: String) -> void:
	var focus: bool = rect == _hover
	draw_style_box(get_theme_stylebox("normal", "OrderChosen" if focus else "Order"), rect)
	_label(rect.position + Vector2(0, 41), text, 22, CREAM if focus else RED, int(rect.size.x), true)


func _draw() -> void:
	if _lines.is_empty():
		return
	var early: bool = _beat < Beat.POST
	var chart: bool = _beat in [Beat.PLACE, Beat.WRONG, Beat.TRACE, Beat.TURN]
	if _advance or _skip:
		draw_style_box(get_theme_stylebox("panel", "HudPanel"), LOCATION)
		_label(Vector2(124, 50), "麦穗镇 · 旧桥" if early else "麦穗镇 · 风铃驿站", 22, Color("ffe5a8"), -1, true)
		_label(Vector2(124, 79), "十年前　十一岁的莱恩" if early else "十年后　流星之夜", 17, CREAM)
	if _skip:
		draw_rect(get_rect(), Color("26120780"))
		draw_style_box(get_theme_stylebox("panel", "Postcard"), CARD)
		_label(Vector2(0, 784), "结束重温？" if replaying else "跳到次晨？", 30, RED, 1080, true)
		_choice(SKIP, "[Z]  返回标题" if replaying else "[Z]  保留旧图和菜单，跳到阁楼")
		_choice(RESUME, "[X]  继续序幕")
		return
	draw_style_box(get_theme_stylebox("panel", "PromptPanel" if _hover == ACTION else "HudRibbonRight"), ACTION)
	_label(ACTION.position + Vector2(0, 36), "[X] 收图" if chart else ("[X] 结束重温" if replaying else "[X] 跳过序幕"), 20, CREAM, int(ACTION.size.x))
	if not _advance:
		return
	var prompt: bool = _is_prompt()
	var page: Rect2 = PROMPT if prompt else CARD
	draw_style_box(get_theme_stylebox("panel", "Postcard"), page)
	if not bust.visible:
		var edge: int = 76 if prompt else 94
		draw_texture_rect(COMPASS, Rect2(92, page.get_center().y - edge * 0.6, edge, edge * 1.2), false)
		_label(Vector2(body.position.x, page.position.y + 50), _lines[0], 23, RED, -1, true)
	if _beat == Beat.WRONG:
		_label(Vector2(718, 904), "← → 重新选址　[Z] 落笔", 18, RED)
	if _beat == Beat.COPY:
		_label(Vector2(699, 904), "[Z / Enter] 描到菜单上", 18, RED, 282)
		return
	var next: bool = not prompt and _beat != Beat.WRONG
	if next:
		var x: int = 508 if bust.texture == FATHER else 775
		_label(Vector2(x, 904), "▼  [Z / Enter] 继续", 18, RED, 224)
