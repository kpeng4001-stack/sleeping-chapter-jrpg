class_name StudyTree
extends Control

signal picked(id: String)

var _hero: Dictionary
var _build: Dictionary
var _focus: String
var _points: Dictionary = {}
var _parents: Dictionary = {}
var _growth: Dictionary


func present(hero: Dictionary, build: Dictionary, selected: String, growth: Dictionary, grid: Array = []) -> void:
	AtlasMotion.clear(self)
	_hero = hero
	_build = build
	_focus = selected
	_growth = growth
	_points.clear()
	_parents.clear()
	if not grid.is_empty():
		for i: int in grid.size():
			_points[grid[i]] = Vector2((float(i % 3) + 0.5) / 3, (floorf(i / 3.0) + 0.5) / 2)
		queue_redraw()
		return
	var paths: Array = hero.get("study_paths", [])
	var cols: int = 1
	for branch: Array in paths:
		cols = maxi(cols, branch.size())
	for i: int in paths.size():
		var branch: Array = paths[i]
		for j: int in branch.size():
			var id: String = branch[j]
			var y: float = (i + 0.5) / paths.size()
			if j == 0 and _points.has(id):
				y = (y + _points[id].y) * 0.5
			_points[id] = Vector2((j + 0.5) / cols, y)
			if j > 0:
				_parents[id] = branch[j - 1]
	queue_redraw()


func neighbor(direction: Vector2) -> String:
	var result: String = _focus
	var best: float = INF
	for id: String in _points:
		var delta: Vector2 = (_points[id] - _points[_focus]) * size
		if delta.dot(direction) < 1.0:
			continue
		var score: float = delta.length() + absf(delta.cross(direction)) * 2.0
		if score < best:
			result = id
			best = score
	return result


func _gui_input(event: InputEvent) -> void:
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or (event is InputEventMouseMotion and not event.relative.is_zero_approx()):
		for id: String in _points:
			if Rect2(_points[id] * size - Vector2(78, 43), Vector2(156, 86)).has_point(event.position):
				if id != _focus:
					picked.emit(id)
				if click:
					accept_event()
				return


func _rank(id: String) -> int:
	if id in _hero.get("ex_skills", []):
		return int(id in _build.available)
	return _build.ranks.get(id, int(id in _hero.skills))


func _center(id: String) -> Vector2:
	return _points[id] * size - Vector2(0, 12)


func _cord(id: String) -> PackedVector2Array:
	var a: Vector2 = _center(_parents[id])
	var b: Vector2 = _center(id)
	var corner: Vector2 = Vector2((b.x - a.x) * 0.30, 0)
	return PackedVector2Array([a, a + corner, b - corner, b])


func accent(cue: AtlasMotion.Cue, trace: bool = false) -> void:
	var path: PackedVector2Array = []
	if trace and _parents.has(_focus):
		path = _cord(_focus)
		path[0].x += 28
		path[3].x -= 32
	AtlasMotion.on(self).play(cue, false, _center(_focus), path)


func _draw() -> void:
	for id: String in _parents:
		var cord: PackedVector2Array = _cord(id)
		var mid: Vector2 = (cord[0] + cord[3]) / 2
		var ink: Color = Color("ffcf75") if _rank(id) else Color("a47146")
		draw_polyline(cord, Color("100704"), 6.0, true)
		_diamond(mid, 8, Color("31150c"))
		draw_polyline(cord, ink, 2.0, true)
		_diamond(mid, 6, ink)
		_diamond(mid, 3, Color("6d3012"))
	for id: String in _points:
		_draw_node(id, _center(id))


func _diamond(point: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([point + Vector2.UP * radius, point + Vector2.RIGHT * radius, point + Vector2.DOWN * radius, point + Vector2.LEFT * radius]), color)


func _blocked(id: String) -> bool:
	if _rank(id) > 0:
		return false
	if not _growth.unlocked or id in _hero.get("ex_skills", []):
		return true
	if _parents.has(id) and _rank(_parents[id]) == 0:
		return true
	var skill: Dictionary = DataManager.get_skill(id)
	var talent: Dictionary = _hero.get("talents", {}).get(id, {})
	if _growth.stats.level < skill.get("learn_level", talent.get("learn_level", 1)):
		return true
	return skill.has("unlock_flag") and skill.unlock_flag not in _growth.completed


func _draw_node(id: String, p: Vector2) -> void:
	var rank: int = _rank(id)
	var selected: bool = _focus == id
	var talent: bool = _hero.get("talents", {}).has(id)
	var title: String = _hero.talents[id].name if talent else DataManager.get_skill(id).name
	var blocked: bool = _blocked(id)
	var border: Color = Color("ffda88") if rank else Color("b68656")
	var radius: float = 32.0 if selected else 28.0
	draw_circle(p + Vector2(2, 4), radius + 3, Color("100600aa"), true, -1, true)
	if talent:
		_diamond(p, radius + 10, Color("50220d"))
		_diamond(p, radius + 8, border)
		_diamond(p, radius + 5, Color("672d12"))
	draw_circle(p, radius + 2, border, false, 1.5, true)
	if selected:
		draw_arc(p, radius + 5, 0, TAU, 64, Color("f99d3544"), 9.0, true)
		draw_arc(p, radius + 5, 0, TAU, 64, Color("fff0b2"), 2.0, true)
		for axis: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
			var tip: Vector2 = p + axis * (radius + 13)
			_diamond(tip, 9, Color("622812"))
			_diamond(tip, 7, Color("ffe3a0"))
			_diamond(tip, 3, Color("ae411b"))
	draw_circle(p, radius, Color("281407"), true, -1, true)
	var font: Font = get_theme_font("font", "InkTitle")
	var tint: Color = Color.WHITE if rank or selected else (Color("9e8f7c") if blocked else Color("f2dfbf"))
	if has_theme_icon(id, &"Technique"):
		draw_texture_rect(get_theme_icon(id, &"Technique"), Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, tint)
	else:
		draw_string(font, p + Vector2(-24, 9), title.left(1), HORIZONTAL_ALIGNMENT_CENTER, 48, 26, tint)
	if id in _hero.get("ex_skills", []):
		var crest := p + Vector2(-radius + 4, -radius + 7)
		draw_circle(crest, 14, Color("33170f"), true, -1, true)
		draw_circle(crest, 13, border, false, 1.5, true)
		draw_string(font, crest + Vector2(-13, 5), "EX", HORIZONTAL_ALIGNMENT_CENTER, 26, 13, Color("ffe595"))
	var tag: Vector2 = p + Vector2(radius - 6, radius - 10)
	if blocked and rank == 0:
		draw_texture_rect(get_theme_icon(&"locked", &"Technique"), Rect2(tag - Vector2(12, 12), Vector2(24, 24)), false)
	else:
		draw_circle(tag, 12, Color("27150f"), true, -1, true)
		draw_circle(tag, 11, border, false, 1.3, true)
		draw_string(font, tag + Vector2(-12, 6), str(rank) if rank else "+", HORIZONTAL_ALIGNMENT_CENTER, 24, 16, Color("fff1c6"))
	if id in _build.worn or id in _build.active or id == _build.ex:
		var badge := p + Vector2(radius - 5, -radius + 7)
		_diamond(badge, 13, Color("261308"))
		_diamond(badge, 11, Color("ffe7a2"))
		_diamond(badge, 9, Color("106154"))
		draw_polyline(PackedVector2Array([badge + Vector2(-4, 0), badge + Vector2(-1, 3), badge + Vector2(4, -3)]), Color("deffb6"), 2, true)
	var baseline := p + Vector2(-86, 57)
	if selected:
		var center := p + Vector2(0, 50)
		var ribbon := PackedVector2Array([Vector2(-83, -14), Vector2(83, -14), Vector2(73, 0), Vector2(83, 14), Vector2(-83, 14), Vector2(-73, 0), Vector2(-83, -14)])
		ribbon = Transform2D(0, center) * ribbon
		draw_colored_polygon(ribbon, Color("882916"))
		draw_polyline(ribbon, Color("d39850"), 1.5, true)
		for side: int in [-1, 1]:
			_diamond(center + Vector2(side * 68, 0), 4, Color("ffdb89"))
	draw_string_outline(font, baseline, title, HORIZONTAL_ALIGNMENT_CENTER, 172, 19, 4, Color("351408"))
	draw_string(font, baseline, title, HORIZONTAL_ALIGNMENT_CENTER, 172, 19, Color("fff2c9") if selected else (Color("ceb28d") if blocked else Color("fff0ce")))
