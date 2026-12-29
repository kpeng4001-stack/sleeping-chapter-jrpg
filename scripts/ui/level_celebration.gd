class_name LevelCelebration
extends Control

const LOCKET := preload("res://assets/themes/atlas_locket.tres")
const GOLD := Color("ffd988")
const CREAM := Color("fff3d5")
const MINT := Color("9cf0c1")
const MUTED := Color("e4c79c")

var _changes: Array[Dictionary]
var _phase: float
var _caption: String


func play(changes: Array[Dictionary]) -> Tween:
	_changes = changes
	_caption = _milestone_caption(changes[0])
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(616, 114 + 124 * changes.size())
	for i: int in changes.size():
		var hero: Dictionary = DataManager.get_character(changes[i].id)
		var face := TextureRect.new()
		face.material = LOCKET
		face.texture = DataManager.get_portrait_texture(hero.portrait)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.position = Vector2(28, 66 + i * 124)
		face.size = Vector2(82, 82)
		add_child(face)
	var motion: Tween = create_tween()
	motion.tween_property(self, "modulate:a", 1.0, 0.14).from(0.0)
	motion.parallel().tween_method(_advance, 0.0, 1.0, 1.25)
	motion.parallel().tween_callback(EventBus.sfx_requested.emit.bind("boost_up", -7.0)).set_delay(0.34)
	motion.tween_interval(2.0)
	motion.tween_property(self, "modulate:a", 0.0, 0.25)
	motion.tween_callback(queue_free)
	return motion


func _milestone_caption(change: Dictionary) -> String:
	var earned: PackedStringArray = []
	for entry: Dictionary in DataManager.battle_rules.growth.milestones:
		if change.before.stats.level < entry.level and entry.level <= change.after.stats.level:
			var reward: String = "%s  %s +%d" % [entry.name, GameConstants.GROWTH_STATS[entry.stat], entry.value]
			if entry.has("study_points"):
				reward += "  技艺点 +%d" % entry.study_points
			earned.append(reward)
	if not earned.is_empty():
		return "里程碑  ·  %s    已计入" % " / ".join(earned)
	var target: Dictionary = change.after.next_milestone
	if target.is_empty():
		return "已达最高等级"
	return "下一站  ·  Lv.%d  %s    还需 %d EXP" % [target.level, target.name, change.after.milestone_exp]


func _advance(value: float) -> void:
	_phase = value
	queue_redraw()


func _text(value: String, x: int, y: int, width: int, color: Color, font_size: int = 20, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font: Font = get_theme_font(&"font", &"InkTitle" if font_size > 20 else &"InkNote")
	draw_string(font, Vector2(x, y), value, align, width, font_size, color)


func _draw() -> void:
	var h: int = int(size.y)
	var body := Rect2(4, 24, size.x - 8, h - 28)
	draw_style_box(get_theme_stylebox(&"panel", &"ModalCard"), body)
	draw_style_box(get_theme_stylebox(&"panel", &"ToastPanel"), Rect2(134, 0, 348, 52))
	draw_texture_rect(get_theme_icon(GameConstants.TOAST_LEVEL, &"Reward"), Rect2(229, 7, 36, 36), false)
	_text("等级提升", 265, 34, 120, CREAM, 26)
	for i: int in _changes.size():
		_draw_member(i, 62 + i * 124)
	_text(_caption, 22, h - 22, int(size.x) - 44, Color(GOLD, 0.55 + 0.45 * smoothstep(0.22, 0.52, _phase)))
	_sparkles()


func _draw_member(index: int, y: int) -> void:
	var change: Dictionary = _changes[index]
	var before: Dictionary = change.before
	var after: Dictionary = change.after
	var points: int = after.points - before.points
	_text(DataManager.get_character(change.id).name, 124, y + 25, 96, CREAM, 23, HORIZONTAL_ALIGNMENT_LEFT)
	_text("Lv.%d" % before.stats.level, 224, y + 25, 72, MUTED, 21)
	_text("→", 294, y + 25, 28, GOLD, 22)
	var progress: float = smoothstep(0.04, 0.32, _phase)
	var level_alpha: float = 0.62 + 0.38 * smoothstep(0.08, 0.28, _phase)
	_text("Lv.%d" % after.stats.level, 322, y + 25, 84, Color(GOLD, level_alpha), 25 if progress >= 1.0 else 22)
	if points > 0:
		_text("技艺点 +%d" % points, 422, y + 25, 160, Color(MINT, 0.55 + 0.45 * smoothstep(0.16, 0.38, _phase)), 20, HORIZONTAL_ALIGNMENT_RIGHT)
	var amount: float = lerpf(float(before.current) / maxf(1.0, float(before.need)), 1.0, progress)
	if progress >= 1.0 and after.need > 0:
		amount = smoothstep(0.32, 0.6, _phase) * float(after.current) / float(after.need)
	var bar_rect := Rect2(124, y + 36, 458, 10)
	draw_style_box(get_theme_stylebox(&"background", &"ExperienceBar"), bar_rect)
	if amount > 0.005:
		draw_style_box(get_theme_stylebox(&"fill", &"ExperienceBar"), Rect2(bar_rect.position, Vector2(bar_rect.size.x * amount, bar_rect.size.y)))
	var x: int = 122
	for key: String in GameConstants.GROWTH_STATS:
		var gain: int = after.stats[key] - before.stats[key]
		var fade: float = 0.52 + 0.48 * smoothstep(0.12, 0.36, _phase - (x - 122) / 2600.0)
		var label: String = "%s +%d" % [GameConstants.GROWTH_STATS[key], gain]
		_text(label, x, y + 73 + roundi(4 * (1.0 - fade)), 92, Color(CREAM, fade), 19)
		x += 92
	x = 122
	for key: String in GameConstants.ATTRIBUTES:
		var gain: int = after.stats[key] - before.stats[key]
		var attr_alpha: float = 0.48 + 0.52 * smoothstep(0.20, 0.48, _phase)
		_text("%s +%d" % [GameConstants.ATTRIBUTES[key], gain], x, y + 101, 115, Color(MINT, attr_alpha), 19)
		x += 115
	draw_line(Vector2(28, y + 117), Vector2(size.x - 28, y + 117), Color(0.76, 0.52, 0.28, 0.42), 1.2)


func _sparkles() -> void:
	for i: int in 18:
		var t: float = clampf((_phase - 0.26 - (i % 4) * 0.05) * 1.82, 0.0, 1.0)
		var radius: float = sin(t * PI) * (4 + i % 5)
		var pos := Vector2(24 + i * 33, 62 + (i * 23) % 56 - 108 * t)
		var dx := Vector2.RIGHT * radius
		var dy := Vector2.DOWN * radius
		if radius > 0.5:
			draw_colored_polygon(PackedVector2Array([pos - dy, pos + dx * 0.52, pos + dy, pos - dx * 0.52]), GOLD)
