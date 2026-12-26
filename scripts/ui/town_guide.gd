class_name TownGuide
extends Control

const PIN: Texture2D = preload("res://assets/sprites/ui/atlas_pin.svg")
const BRUSH: Texture2D = preload("res://assets/sprites/ui/atlas_brush.svg")

var destination: String = ""
enum Page { MAP, ROSTER, HOMES }

var _page: Page = Page.MAP
var roster: bool:
	get:
		return _page == Page.ROSTER
var _room: Dictionary = {}
var _point: Vector2
var _pins: Array[Dictionary] = []


func toggle(player: Vector2) -> void:
	if visible:
		hide()
		GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
		return
	if not GameState.can_player_move():
		return
	_room = DataManager.get_room(GameState.current_room_id)
	if not _room.has("guide"):
		return
	_page = Page.MAP
	destination = GameState.room_guidance().get("pin", "")
	_pins.clear()
	var stores: Dictionary = {}
	var locations: Dictionary = {}
	for entry: Dictionary in _room.portals:
		locations[entry.id] = entry.pos
		stores[entry.id] = DataManager.town.keeper(entry.target_room)
	for person: Dictionary in _room.npcs:
		locations[person.npc_id] = person.pos
	for prop: Dictionary in _room.interactables:
		locations[prop.id] = prop.pos
	for id: String in _room.guide.pins:
		var pos: Array = locations[id]
		var id_shop: String = stores.get(id, id if DataManager.shops.has(id) else "")
		_pins.append({"id": id, "name": _room.guide.pins[id], "pos": Vector2(pos[0], pos[1]), "shop": id_shop})
	_point = player
	GameState.set_ui_mode(GameConstants.UIMode.TOWN_GUIDE)
	show()
	queue_redraw()


func click_at(point: Vector2) -> void:
	if Rect2(86, 836, 196, 60).has_point(point):
		switch_page(-1)
	elif Rect2(282, 836, 196, 60).has_point(point):
		switch_page()
	elif Rect2(778, 836, 230, 60).has_point(point):
		toggle(_point)


func switch_page(direction: int = 1) -> void:
	if visible:
		_page = posmod(_page + direction, Page.size()) as Page
		AtlasMotion.on(self).play(AtlasMotion.Cue.FOCUS, direction < 0, Vector2(120, 71))
		queue_redraw()


func _draw() -> void:
	if _room.is_empty():
		return
	draw_rect(get_rect(), Color("22150ebf"))
	draw_style_box(get_theme_stylebox("panel", "PanelContainer"), Rect2(41, 31, 998, 900))
	var font: Font = get_theme_font("font", "Label")
	var gold: Color = Color("f5d697")
	var titles: PackedStringArray = ["镇内导览", "居民行踪", "街坊人家"]
	var title: String = titles[_page]
	draw_string(font, Vector2(126, 125), _room.name + "   /   " + title, HORIZONTAL_ALIGNMENT_LEFT, -1, 33, gold)
	var minute: int = GameState.day_minute()
	draw_string(font, Vector2(818, 121), "%s  %s" % [DataManager.town.sky(minute).label, TownSchedule.clock(minute)], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, gold)
	draw_string(font, Vector2(120, 875), "←  " + titles[_page - 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, gold)
	draw_string(font, Vector2(310, 875), titles[(_page + 1) % Page.size()] + "  →", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, gold)
	draw_string(font, Vector2(779, 875), "[M] / [X]  返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, gold)
	if roster:
		_draw_roster(font, minute)
		return
	var origin: Vector2 = Vector2(127, 168)
	var scale_px: int = floori(minf(506.0 / _room.width_tiles, 606.0 / _room.height_tiles))
	var extent: Vector2 = Vector2(_room.width_tiles, _room.height_tiles) * scale_px
	origin.x += floorf((460.0 - extent.x) * 0.5)
	draw_style_box(get_theme_stylebox("panel", "Folio"), Rect2(origin, extent).grow(17))
	draw_rect(Rect2(origin, extent), Color("839052aa"))
	for y: int in range(_room.height_tiles):
		for x: int in range(_room.width_tiles):
			var glyph: String = _room.ground_grid[y][x]
			var ink: Color = Color.TRANSPARENT
			if glyph in _room.guide.roads:
				ink = Color("ffe3a0bc")
			elif glyph in _room.guide.water:
				ink = Color("377566d8")
			elif _room.wall_grid[y][x] != ".":
				ink = Color("424a22c0")
			if ink.a > 0:
				draw_rect(Rect2(origin + Vector2(x, y) * scale_px, Vector2.ONE * scale_px), ink)
	for x: int in range(5, _room.width_tiles, 5):
		var top: Vector2 = origin + Vector2(x * scale_px, 0)
		draw_line(top, top + Vector2(0, extent.y), Color("5a341428"))
	for y: int in range(5, _room.height_tiles, 5):
		var left: Vector2 = origin + Vector2(0, y * scale_px)
		draw_line(left, left + Vector2(extent.x, 0), Color("5a341428"))
	draw_rect(Rect2(origin, extent), Color("654317"), false, 2)
	var factor: float = float(scale_px) / float(_room.tile_size)
	if _page == Page.HOMES:
		_draw_families(font, minute, origin, factor)
		return
	_draw_home(Vector2(493, 113))
	draw_string(font, Vector2(511, 121), "民宅", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, gold)
	for prop: Dictionary in _room.interactables:
		if prop.id.begins_with("home_"):
			_draw_home((origin + Vector2(prop.pos[0], prop.pos[1] - 54) * factor).round())
	for i: int in range(_pins.size()):
		var point: Vector2 = origin + _pins[i].pos * factor
		var row: Vector2 = Vector2(671, 191 + 43 * i)
		if _pins[i].id == destination:
			draw_texture_rect(BRUSH, Rect2(row - Vector2(21, 21), Vector2(332, 42)), false)
			draw_texture_rect(PIN, Rect2(point - Vector2(20, 60), Vector2(40, 48)), false)
		for center: Vector2 in [point, row]:
			draw_circle(center, 16, Color("462d32"))
			draw_circle(center, 16, gold, false, 2)
			draw_string(font, center + Vector2(-15, 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 30, 18, gold)
		var shop: String = _pins[i].shop
		var color: Color = Color("fff2d7")
		if not shop.is_empty():
			var opened: bool = GameState.shop_open(shop)
			var status: String = DataManager.town.hours(shop)
			if not opened:
				color = Color("d2b294")
			draw_string(font, row + Vector2(189, 7), status, HORIZONTAL_ALIGNMENT_RIGHT, 127, 18, Color("c2e592") if opened else Color("f19982"))
		draw_string(font, row + Vector2(29, 7), _pins[i].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, color)
	if not destination.is_empty():
		draw_texture_rect(PIN, Rect2(106, 786, 32, 38), false)
		draw_string(font, Vector2(146, 814), GameState.room_hint(), HORIZONTAL_ALIGNMENT_LEFT, 475, 20, gold)
	var here: Vector2 = origin + _point * factor
	for dot: Vector2 in [here, Vector2(662, 113)]:
		draw_circle(dot, 10, Color("382314"))
		draw_circle(dot, 7, Color("bfff70"))
	draw_string(font, Vector2(684, 122), "我的位置", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("c2e592"))
	draw_string(font, Vector2(653, 842), "绿色营业中   ·   橙色已打烊", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ded7c6"))


func _draw_home(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2(7, 2), Vector2(14, 10)), Color("482b27"))
	draw_rect(Rect2(at - Vector2(5, 1), Vector2(10, 7)), Color("ffe2a2"))
	draw_rect(Rect2(at + Vector2(-2, 2), Vector2(4, 5)), Color("68422a"))
	var roof: PackedVector2Array = PackedVector2Array([at + Vector2(-9, 0), at + Vector2(0, -8), at + Vector2(9, 0)])
	draw_colored_polygon(roof, Color("e58247"))
	roof.append(roof[0])
	draw_polyline(roof, Color("482b27"), 2)


func _draw_families(font: Font, minute: int, origin: Vector2, factor: float) -> void:
	var gold: Color = Color("f5d697")
	var mint: Color = Color("c2e592")
	var families: Dictionary = DataManager.town.households()
	var entries: Array = _room.interactables.duplicate()
	entries.append_array(_room.portals)
	var index: int = 0
	for entry: Dictionary in entries:
		if not families.has(entry.id):
			continue
		var family: Dictionary = families[entry.id]
		var visit: Dictionary = DataManager.town.visit(entry.id, minute)
		var available: bool = not visit.is_empty() and not visit.hosts.is_empty()
		var mark: Color = mint if available else gold
		var label: String = entry.get("label", DataManager.get_interactable(entry.id).get("display_name", ""))
		var status: String = family.area
		if available:
			status = "可拜访"
		elif not visit.is_empty():
			status = ("明日 " if visit.tomorrow else "") + TownSchedule.clock(visit.next) + " 开门"
		var names: PackedStringArray = []
		for id: String in family.members:
			var who: String = String(DataManager.get_npc(id).name).split("·")[-1]
			names.append(who + "·" + family.members[id])
		var point: Vector2 = origin + Vector2(entry.pos[0], entry.pos[1] - 35) * factor
		var row: Vector2 = Vector2(608, 181 + index * 60)
		draw_rect(Rect2(row - Vector2(22, 25), Vector2(390, 56)), Color("46301fcc"))
		index += 1
		for dot: Vector2 in [point, row]:
			draw_circle(dot, 15, Color("28442e") if available else Color("462d32"))
			draw_circle(dot, 15, mark, false, 2)
			draw_string(font, dot + Vector2(-15, 6), str(index), HORIZONTAL_ALIGNMENT_CENTER, 30, 17, mark)
		draw_string(font, row + Vector2(25, -2), label, HORIZONTAL_ALIGNMENT_LEFT, 180, 20, gold)
		draw_string(font, row + Vector2(176, -2), status, HORIZONTAL_ALIGNMENT_RIGHT, 180, 17, mark)
		draw_string(font, row + Vector2(25, 22), "　".join(names), HORIZONTAL_ALIGNMENT_LEFT, 338, 17, Color("fff0d6"))
	draw_string(font, Vector2(154, 810), "绿色可进屋　·　走到门前按 ↑ 拜访", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, mint)
	draw_circle(origin + _point * factor, 6, Color("bfff70"))


func _draw_roster(font: Font, minute: int) -> void:
	var residents: Array = DataManager.town.residents()
	for i: int in range(residents.size()):
		var id: String = residents[i]
		var npc: Dictionary = DataManager.get_npc(id)
		var cfg: Dictionary = DataManager.town.placement(id)
		var shift: Dictionary = DataManager.town.period(id, minute)
		var point: Vector2 = Vector2(90 + (i / 10) * 463, 158 + (i % 10) * 68)
		var name_text: String = String(npc.name).get_slice("·", 1) if "·" in npc.name else npc.name
		var task: String = "休息中"
		var door: String = DataManager.town.address(id)
		var place: String = DataManager.get_interactable(door).get("display_name", "休息中") + "　" + DataManager.town.hours(id).left(5) + " 出门"
		if cfg.has("absent_after") and GameState.has_flag(cfg.absent_after) and not GameState.has_flag(cfg.return_after):
			task = "外出执勤"
			place = "暂时离镇"
		elif not shift.is_empty():
			task = shift.task
			if shift.has("area"):
				place = shift.area
			else:
				place = String(DataManager.get_room(shift.room).name).trim_prefix(_room.name + " · ")
		draw_rect(Rect2(point, Vector2(438, 61)), Color("4a3020"))
		draw_texture_rect(DataManager.load_texture(npc.portrait), Rect2(point + Vector2(5, 4), Vector2(53, 53)), false)
		draw_string(font, point + Vector2(71, 26), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("f5d697"))
		draw_string(font, point + Vector2(71, 51), place, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("f3dbbb"))
		draw_string(font, point + Vector2(285, 36), task, HORIZONTAL_ALIGNMENT_RIGHT, 136, 20, Color("c2e592") if not shift.is_empty() else Color("c2b5a3"))
