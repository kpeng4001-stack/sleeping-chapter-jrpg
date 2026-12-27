class_name LevelCelebration
extends Control

const GOLD := Color("ffd988")
const CREAM := Color("fff3d5")
const MINT := Color("9cf0c1")
const EDGE := Color("bd8b51")

var _changes: Array[Dictionary]
var _portraits: Array[Texture2D] = []
var _phase: float
var _caption: String


func play(changes: Array[Dictionary]) -> Tween:
	_changes = changes
	for change: Dictionary in changes:
		var hero: Dictionary = DataManager.get_character(change.id)
		_portraits.append(DataManager.get_portrait_texture(hero.portrait))
	_caption = _milestone_caption(changes[0])
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(596, 100 + 122 * changes.size())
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


func _text(value: String, x: int, y: int, width: int, color: Color, font_size: int = 20) -> void:
	var font: Font = get_theme_font(&"font", &"InkTitle" if font_size > 20 else &"InkNote")
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


func _draw() -> void:
	var h: int = int(size.y)
	var body := Rect2(2, 24, 592, h - 28)
	draw_rect(body.grow(3), Color("29170e"))
	draw_rect(body, Color("34241df8"))
	draw_rect(body, EDGE, false, 2)
	draw_rect(body.grow(-5), Color("774e30"), false)
	draw_style_box(get_theme_stylebox(&"panel", &"ToastPanel"), Rect2(124, 0, 348, 52))
	draw_texture_rect(get_theme_icon(GameConstants.TOAST_LEVEL, &"Reward"), Rect2(219, 7, 36, 36), false)
	_text("等级提升", 255, 34, 120, CREAM, 26)
	for i: int in _changes.size():
		_draw_member(i, 54 + i * 122)
	_text(_caption, 14, h - 18, 568, Color(GOLD, smoothstep(0.51, 0.76, _phase)))
	_sparkles()


func _draw_member(index: int, y: int) -> void:
	var change: Dictionary = _changes[index]
	var before: Dictionary = change.before
	var after: Dictionary = change.after
	var points: int = after.points - before.points
	var portrait := Rect2(22, y + 2, 78, 78)
	draw_rect(portrait, Color("644633"))
	draw_texture_rect(_portraits[index], portrait, false)
	draw_rect(portrait, EDGE, false, 2)
	_text(DataManager.get_character(change.id).name, 110, y + 25, 96, CREAM, 23)
	_text("Lv.%d" % before.stats.level, 210, y + 25, 74, CREAM, 22)
	_text("→", 284, y + 25, 30, GOLD, 22)
	var progress: float = smoothstep(0.04, 0.34, _phase)
	if progress >= 1.0:
		_text("Lv.%d" % after.stats.level, 314, y + 25, 82, GOLD, 25)
		_text("技艺点 +%d" % points, 418, y + 25, 146, MINT)
	var amount: float = lerpf(float(before.current) / before.need, 1.0, progress)
	if progress >= 1.0 and after.need > 0:
		amount = smoothstep(0.34, 0.6, _phase) * float(after.current) / after.need
	draw_rect(Rect2(119, y + 36, 449, 6), Color("1c1310"))
	draw_rect(Rect2(119, y + 36, 449 * amount, 6), GOLD)
	var x: int = 114
	for key: String in GameConstants.GROWTH_STATS:
		var gain: int = after.stats[key] - before.stats[key]
		var fade: float = smoothstep(0.34, 0.5, _phase - (x - 114) / 1800.0)
		var label: String = "%s +%d" % [GameConstants.GROWTH_STATS[key], gain]
		_text(label, x, y + 71 + roundi(8 * (1.0 - fade)), 92, Color(CREAM, fade), 19)
		x += 92
	x = 114
	for key: String in GameConstants.ATTRIBUTES:
		var gain: int = after.stats[key] - before.stats[key]
		_text("%s +%d" % [GameConstants.ATTRIBUTES[key], gain], x, y + 100, 115, Color(MINT, smoothstep(0.45, 0.76, _phase)), 19)
		x += 115
	draw_line(Vector2(22, y + 115), Vector2(574, y + 115), Color("805838"))


func _sparkles() -> void:
	for i: int in 18:
		var t: float = clampf((_phase - 0.3 - (i % 4) * 0.05) * 1.82, 0.0, 1.0)
		var radius: float = sin(t * PI) * (4 + i % 5)
		var pos := Vector2(20 + i * 33, 60 + (i * 23) % 56 - 110 * t)
		var dx := Vector2.RIGHT * radius
		var dy := Vector2.DOWN * radius
		if radius > 0.1:
			draw_colored_polygon(PackedVector2Array([pos - dy, pos + dx * 0.52, pos + dy, pos - dx * 0.52]), GOLD)
