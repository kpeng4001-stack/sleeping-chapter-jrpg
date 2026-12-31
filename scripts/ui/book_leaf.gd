class_name BookLeaf
extends Node2D

const TURN_SECONDS: float = 0.26
const STRIPS: int = 24

@onready var _left: PanelContainer = $"../LeftPage"
@onready var _right: PanelContainer = $"../RightPage"

var reverse: bool = false
var _paper: SubViewport
var _copies: Array[PanelContainer] = []
var _t: float = 1.0


func _ready() -> void:
	visibility_changed.connect(_stop)
	_stop()


func _stop() -> void:
	_t = 1.0
	set_process(false)
	queue_redraw()


func _prepare() -> void:
	_paper = SubViewport.new()
	_paper.disable_3d = true
	_paper.gui_disable_input = true
	_paper.transparent_bg = true
	_paper.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_paper)
	for i: int in 3:
		var page: PanelContainer = _left.duplicate(0) as PanelContainer
		page.theme = preload("res://assets/themes/jrpg_theme.tres")
		_paper.add_child(page)
		page.minimum_size_changed.connect(_fit.bind(page))
		_copies.append(page)


func _fit(page: PanelContainer) -> void:
	page.size = Vector2(_paper.size.x / 3, _paper.size.y)


func _copy(index: int, source: PanelContainer) -> void:
	var row: PanelContainer = _copies[index]
	var column: Node = row.get_child(0)
	var source_column: Node = source.get_child(0)
	var art: TextureRect = column.get_child(0)
	var source_art: TextureRect = source_column.get_child(0)
	art.texture = source_art.texture
	art.visible = source_art.visible
	var text: RichTextLabel = column.get_child(1)
	var original: RichTextLabel = source_column.get_child(1)
	text.text = original.text
	text.get_v_scroll_bar().value = original.get_v_scroll_bar().value
	(column.get_child(2) as Label).text = (source_column.get_child(2) as Label).text
	row.position = Vector2(index * _left.size.x, 0)
	_fit(row)


func capture(backwards: bool) -> void:
	reverse = backwards
	if not _paper:
		_prepare()
	_paper.size = Vector2i(maxi(1, roundi(_left.size.x) * 3), maxi(1, roundi(_left.size.y)))
	_copy(0, _right if reverse else _left)
	_copy(1, _left if reverse else _right)


func turn() -> void:
	if not is_visible_in_tree() or _left.size.x < 2:
		return
	_copy(2, _right if reverse else _left)
	_paper.render_target_update_mode = SubViewport.UPDATE_ONCE
	_t = 0.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta / TURN_SECONDS
	if _t >= 1:
		_stop()
	else:
		queue_redraw()


func _draw() -> void:
	if _t >= 1:
		return
	var size_px: Vector2 = _left.size
	var texture: Texture2D = _paper.get_texture()
	var old: Rect2 = _right.get_rect() if reverse else _left.get_rect()
	draw_texture_rect_region(texture, old, Rect2(Vector2.ZERO, Vector2(_paper.size.x / 3, _paper.size.y)))
	var angle: float = PI * _t
	var lift: float = sin(angle)
	var front: bool = _t < 0.5
	var right: bool = front != reverse
	var side: float = 1.0 if right else -1.0
	var spine: float = (_left.get_rect().end.x + _right.position.x) / 2
	var hinge: float = lerpf(spine, _right.position.x if right else _left.get_rect().end.x, absf(cos(angle)))
	var width: float = size_px.x * absf(cos(angle))
	draw_set_transform(Vector2(hinge, 0), 0, Vector2(side, 1))
	var shadow: Color = Color("361808", 0.4 * lift)
	var clear: Color = Color(shadow, 0)
	var falloff: float = width + lift * 48.0
	var down: Vector2 = Vector2(0, size_px.y)
	draw_polygon(PackedVector2Array([Vector2.ZERO, down, down + Vector2(falloff, 0), Vector2(falloff, 0)]), PackedColorArray([shadow, shadow, clear, clear]))
	if width < 1:
		return
	var last: Vector2 = Vector2.ZERO
	var last_ink: Color = Color.WHITE.darkened(0.26 * lift)
	var cell: float = 1.0 if front else 2.0
	var last_u: float = (cell + (0.0 if right else 1.0)) / 3.0
	for i: int in range(1, STRIPS + 1):
		var u: float = float(i) / STRIPS
		var arch: float = sin(PI * u)
		var p: Vector2 = Vector2(width * (u + 0.085 * arch * lift), -lift * (u * 10 + arch * 9))
		var light: float = 1.0 + lift * (0.22 * arch - 0.26 * (1.0 - u))
		var ink: Color = Color(light, light, light)
		var uv: float = (cell + (u if right else 1.0 - u)) / 3.0
		var strip: PackedVector2Array = PackedVector2Array([last, p, down + Vector2(p.x, -p.y), down + Vector2(last.x, -last.y)])
		var mapping: PackedVector2Array = PackedVector2Array([Vector2(last_u, 0), Vector2(uv, 0), Vector2(uv, 1), Vector2(last_u, 1)])
		draw_polygon(strip, PackedColorArray([last_ink, ink, ink, last_ink]), mapping, texture)
		last = p
		last_ink = ink
		last_u = uv
