class_name TownGuide
extends Control

var roster: bool = false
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
	roster = false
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
		_pins.append({"name": _room.guide.pins[id], "pos": Vector2(pos[0], pos[1]), "shop": id_shop})
	_point = player
	GameState.set_ui_mode(GameConstants.UIMode.TOWN_GUIDE)
	show()
	queue_redraw()


func switch_page() -> void:
	if visible:
		roster = not roster
		queue_redraw()


func _draw() -> void:
	if _room.is_empty():
		return
	draw_rect(get_rect(), Color("091022bf"))
	var box: Rect2 = Rect2(56, 58, 968, 844)
	draw_rect(box, Color("161e31"))
	draw_rect(box, Color("cc9b55"), false, 3.0)
	var font: Font = get_theme_font("font", "Label")
	var gold: Color = Color("f5d697")
	var title: String = "居民行踪" if roster else "镇内导览"
	draw_string(font, Vector2(96, 125), _room.name + "   /   " + title, HORIZONTAL_ALIGNMENT_LEFT, -1, 33, gold)
	var minute: int = GameState.day_minute()
	draw_string(font, Vector2(818, 121), "%s  %s" % [DataManager.town.sky(minute).label, TownSchedule.clock(minute)], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, gold)
	draw_string(font, Vector2(98, 875), "← →   " + ("镇内导览" if roster else "居民行踪"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, gold)
	draw_string(font, Vector2(803, 875), "[M] / [X]  返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, gold)
	if roster:
		_draw_roster(font, minute)
		return
	var origin: Vector2 = Vector2(100, 178)
	var scale_px: int = floori(minf(534.0 / _room.width_tiles, 660.0 / _room.height_tiles))
	var extent: Vector2 = Vector2(_room.width_tiles, _room.height_tiles) * scale_px
	draw_rect(Rect2(origin, extent), Color("82946a"))
	for y: int in range(_room.height_tiles):
		for x: int in range(_room.width_tiles):
			var glyph: String = _room.ground_grid[y][x]
			var ink: Color = Color.TRANSPARENT
			if glyph in _room.guide.roads:
				ink = Color("ddc38a")
			elif glyph in _room.guide.water:
				ink = Color("488794")
			elif _room.wall_grid[y][x] != ".":
				ink = Color("445d50")
			if ink.a > 0:
				draw_rect(Rect2(origin + Vector2(x, y) * scale_px, Vector2.ONE * scale_px), ink)
	draw_rect(Rect2(origin, extent), gold, false, 2)
	var factor: float = float(scale_px) / float(_room.tile_size)
	for i: int in range(_pins.size()):
		var point: Vector2 = origin + _pins[i].pos * factor
		var row: Vector2 = Vector2(671, 191 + 43 * i)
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
				color = Color("b3afbe")
			draw_string(font, row + Vector2(189, 7), status, HORIZONTAL_ALIGNMENT_RIGHT, 127, 18, Color("86eede") if opened else Color("f19982"))
		draw_string(font, row + Vector2(29, 7), _pins[i].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, color)
	var here: Vector2 = origin + _point * factor
	for dot: Vector2 in [here, Vector2(662, 113)]:
		draw_circle(dot, 10, Color("142837"))
		draw_circle(dot, 7, Color("58fff0"))
	draw_string(font, Vector2(684, 122), "我的位置", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("86eede"))
	draw_string(font, Vector2(653, 842), "青色营业中   ·   橙色已打烊", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ded7c6"))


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
		var place: String = "出门时间   " + DataManager.town.hours(id)
		if cfg.has("absent_after") and GameState.has_flag(cfg.absent_after) and not GameState.has_flag(cfg.return_after):
			task = "外出执勤"
			place = "暂时离镇"
		elif not shift.is_empty():
			task = shift.task
			if shift.has("area"):
				place = shift.area
			else:
				place = String(DataManager.get_room(shift.room).name).trim_prefix(_room.name + " · ")
		draw_rect(Rect2(point, Vector2(438, 61)), Color("222c43"))
		draw_texture_rect(DataManager.load_texture(npc.portrait), Rect2(point + Vector2(5, 4), Vector2(53, 53)), false)
		draw_string(font, point + Vector2(71, 26), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("f5d697"))
		draw_string(font, point + Vector2(71, 51), place, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("d2d6e1"))
		draw_string(font, point + Vector2(285, 36), task, HORIZONTAL_ALIGNMENT_RIGHT, 136, 20, Color("86eede") if not shift.is_empty() else Color("c2b5a3"))
