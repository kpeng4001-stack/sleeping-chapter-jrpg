class_name MemoryCaption
extends Control

const Beat = GameConstants.Memory
const LOCATION := Rect2(18, 12, 386, 92)
const ACTION := Rect2(844, 12, 218, 58)
const SKIP := Rect2(128, 824, 398, 64)
const RESUME := Rect2(595, 824, 316, 64)
const CARD := Rect2(40, 702, 1000, 236)
const PROMPT := Rect2(40, 764, 1000, 174)
const LIGHT_BTN := Rect2(296, 846, 488, 66)
const COMPASS := preload("res://assets/sprites/ui/atlas_pin.svg")
const FATHER := preload("res://assets/sprites/portraits/father.png")
const SON := preload("res://assets/sprites/portraits/young_raine.png")
const CREAM := Color("fff1cd")
const GOLD := Color("ffde96")
const IVORY := Color("fff9e6")
const INK := Color("0d1324")
const RED := Color("922f1c")

@onready var bust: TextureRect = $Bust
@onready var body: Label = $Body
@onready var speaker: PanelContainer = $Speaker

var replaying: bool = false
var _beat: int = Beat.MIST
var _lines: Array
var _skip: bool = false
var _advance: bool = true
var _hover: Rect2


func _ready() -> void:
	EventBus.input_device_changed.connect(queue_redraw.unbind(1))


func present(beat: int, skipping: bool, advance: bool = true) -> void:
	_beat = beat
	_skip = skipping
	_advance = advance
	_hover = Rect2()
	_lines = DataManager.journey.prelude[Beat.keys()[beat].to_lower()]
	var portrait: Texture2D
	match beat:
		Beat.AWAY:
			portrait = FATHER
		Beat.PROMISE, Beat.LIT:
			portrait = SON
	var dark_title: bool = _is_dark()
	bust.texture = portrait
	bust.visible = not skipping and portrait != null
	bust.flip_h = false
	var right: bool = portrait == FATHER
	bust.position.x = 746 if right else 36
	speaker.visible = bust.visible
	speaker.position.x = bust.position.x + 19
	$Speaker/Name.text = _lines[0] if bust.visible else ""
	body.visible = not skipping and advance and not dark_title and beat != Beat.WINDOW
	body.text = "\n".join(_lines.slice(1))
	if bust.visible:
		body.position = Vector2(88 if right else 342, 743)
		body.size = Vector2(648, 130)
	else:
		body.position = Vector2(228, 766)
		body.size = Vector2(765, 104)
	queue_redraw()


func _is_dark() -> bool:
	return _beat in [Beat.MIST, Beat.WIND]


func hover(point: Vector2) -> void:
	var targets: Array[Rect2] = [SKIP, RESUME] if _skip else ([ACTION, LIGHT_BTN] if _beat == Beat.WINDOW else [ACTION])
	var next := Rect2()
	for rect: Rect2 in targets:
		if rect.has_point(point):
			next = rect
			break
	if next != _hover:
		_hover = next
		queue_redraw()


func _label(at: Vector2, text: String, pixels: int, color: Color, width: int = -1, bold: bool = false) -> void:
	var font: Font = get_theme_font("font", "InkTitle" if bold else "Label")
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT, width, pixels, color)


func _outlined(at: Vector2, text: String, pixels: int, color: Color, width: int) -> void:
	var font: Font = get_theme_font("font", "InkTitle")
	draw_string_outline(font, at + Vector2(1, 2), text, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, 6, Color(INK, 0.9))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, color)


func _choice(rect: Rect2, text: String, focused: bool = false) -> void:
	var focus: bool = focused or rect == _hover
	draw_style_box(get_theme_stylebox("normal", "OrderChosen" if focus else "Order"), rect)
	_label(rect.position + Vector2(0, 42), text, 22, CREAM if focus else RED, int(rect.size.x), true)


func _draw() -> void:
	if _lines.is_empty():
		return
	var dark_title: bool = _is_dark()
	if not dark_title and (_advance or _skip):
		draw_style_box(get_theme_stylebox("panel", "HudPanel"), LOCATION)
		var dawn: bool = _beat == Beat.FLASH
		_label(Vector2(124, 50), "麦穗镇 · 破晓前" if dawn else "麦穗镇 · 旧桥", 22, Color("ffe5a8"), -1, true)
		_label(Vector2(124, 79), "十年后　青白强光" if dawn else "十年前　十一岁的莱恩", 17, CREAM)
	var gp: bool = GameState.gamepad_mode
	var ok_b: String = InputPrompts.bracket(GameConstants.ACTION_INTERACT, gp)
	var cancel_b: String = InputPrompts.bracket(GameConstants.ACTION_CANCEL, gp)
	if _skip:
		draw_rect(get_rect(), Color("26120780"))
		draw_style_box(get_theme_stylebox("panel", "Postcard"), CARD)
		_label(Vector2(0, 784), "结束重温？" if replaying else "跳过序幕？", 30, RED, 1080, true)
		_choice(SKIP, ok_b + ("  返回标题" if replaying else "  直接从二楼阁楼醒来"))
		_choice(RESUME, cancel_b + "  继续梦境")
		return
	draw_style_box(get_theme_stylebox("panel", "PromptPanel" if _hover == ACTION else "HudRibbonRight"), ACTION)
	_label(ACTION.position + Vector2(0, 36), cancel_b + (" 结束重温" if replaying else " 跳过序幕"), 20, CREAM, int(ACTION.size.x))
	if not _advance:
		return
	var tap: String = "[A]" if gp else "[Z / 点击]"
	if dark_title:
		_outlined(Vector2(70, 466), _lines[0], 22, GOLD, 940)
		_outlined(Vector2(70, 536), _lines[1], 36, IVORY, 940)
		_outlined(Vector2(720, 888), "▼  %s 继续" % tap, 20, Color(GOLD, 0.92), 300)
		return
	if _beat == Beat.WINDOW:
		draw_style_box(get_theme_stylebox("panel", "Postcard"), PROMPT)
		_label(Vector2(0, 816), _lines[1], 23, Color("3c2419"), 1080, true)
		_choice(LIGHT_BTN, "%s  %s" % [tap, _lines[0]], _hover == LIGHT_BTN)
		return
	draw_style_box(get_theme_stylebox("panel", "Postcard"), CARD)
	if not bust.visible:
		draw_texture_rect(COMPASS, Rect2(92, CARD.get_center().y - 56.4, 94, 112.8), false)
		_label(Vector2(body.position.x, CARD.position.y + 50), _lines[0], 23, RED, -1, true)
	var x: int = 508 if bust.texture == FATHER else 775
	_label(Vector2(x, 904), "▼  %s 继续" % tap, 18, RED, 232)
