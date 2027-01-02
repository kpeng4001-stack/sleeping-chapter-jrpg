class_name TownGuide
extends Control

const PIN: Texture2D = preload("res://assets/sprites/ui/atlas_pin.svg")
const BRUSH: Texture2D = preload("res://assets/sprites/ui/atlas_brush.svg")

const WORLD: Texture2D = preload("res://assets/sprites/ui/chart_world.png")
const REGION: Texture2D = preload("res://assets/sprites/ui/chart_valley.png")
const TOWN: Texture2D = preload("res://assets/sprites/ui/chart_town.png")
const INK := Color("402619")
const RUST := Color("972d1b")
const GOLD := Color("ffdf93")
const CREAM := Color("fff2cd")
const TEAL := Color("125749")
const TOWN_FRAME := Rect2(83, 121, 436, 702)
const REGION_FRAME := Rect2(79, 122, 700, 700)
const FOOTER_PREV := Rect2(96, 846, 178, 44)
const FOOTER_NEXT := Rect2(288, 846, 178, 44)
const FOOTER_TRAVEL := Rect2(486, 846, 306, 44)
const FOOTER_CLOSE := Rect2(812, 846, 166, 44)
const ZOOM_NAMES := ["世界", "区域", "镇内"]
const LANDS := {
	"greenfield": ["风车绿野", Vector2(0.158, 0.698)],
	"red_canyon": ["赤铜峡谷", Vector2(0.165, 0.367)],
	"frost_mirror": ["霜镜高地", Vector2(0.52, 0.176)],
	"emerald_forest": ["翠影古林", Vector2(0.835, 0.438)],
	"coral_port": ["珊瑚商都", Vector2(0.797, 0.768)],
	"white_sand": ["白沙古国", Vector2(0.476, 0.878)],
	"star_island": ["中央星岛", Vector2(0.50, 0.578)]
}
const REGION_HUBS := {
	"greenfield": "room_wheat_town",
	"red_canyon": "room_copper_forge",
	"frost_mirror": "room_frost_springs",
	"coral_port": "room_coral_harbor",
	"emerald_forest": "room_canopy_village",
	"white_sand": "room_sundial_oasis",
	"star_island": "room_star_pier",
}
const SITES := {
	"room_wheat_town": ["麦穗镇", Vector2(0.163, 0.638)],
	"room_windbell_road": ["风铃驿道", Vector2(0.527, 0.634)],
	"room_bell_meadow": ["响铃牧场", Vector2(0.552, 0.902)],
	"room_old_windmill_ruin": ["旧风车岭", Vector2(0.844, 0.582)],
	"room_wind_cellar": ["回风地窖", Vector2(0.807, 0.704)],
	"room_west_border_gate": ["西境关口", Vector2(0.494, 0.354)],
	"room_copper_forge": ["山口工坊", Vector2(0.828, 0.294)],
	"room_red_shift": ["换班房", Vector2(0.586, 0.166)],
	"room_iron_pot": ["铁砧酒馆", Vector2(0.362, 0.088)],
	"room_ember_hall": ["锻炉大厅", Vector2(0.165, 0.188)],
	"room_frost_springs": ["白雾温泉乡", Vector2(0.858, 0.078)],
	"room_cold_bell_abbey": ["寒钟修道院", Vector2(0.858, 0.168)],
	"room_ice_corridor": ["冰晶回廊", Vector2(0.620, 0.078)],
	"room_frost_sanctum": ["霜镜祭坛", Vector2(0.362, 0.246)],
	"room_coral_harbor": ["佩尔拉港", Vector2(0.163, 0.782)],
	"room_halfmoon_shop": ["半月堂", Vector2(0.163, 0.878)],
	"room_tide_auction": ["潮汐拍卖阁", Vector2(0.844, 0.818)],
	"room_coral_lighthouse": ["佩尔拉灯塔", Vector2(0.844, 0.912)],
	"room_canopy_village": ["树冠村", Vector2(0.163, 0.340)],
	"room_glow_herbs": ["荧光草坡", Vector2(0.163, 0.425)],
	"room_marsh_boardwalk": ["湿气栈道", Vector2(0.163, 0.510)],
	"room_root_sanctum": ["巨树主根殿", Vector2(0.844, 0.425)],
	"room_sundial_oasis": ["日晷绿洲", Vector2(0.494, 0.460)],
	"room_sandship_port": ["沙舟港", Vector2(0.494, 0.545)],
	"room_sunken_library": ["沉沙图书馆", Vector2(0.494, 0.740)],
	"room_dry_riverbed": ["干河床", Vector2(0.494, 0.822)],
	"room_star_pier": ["天枢靠泊台", Vector2(0.165, 0.088)],
	"room_wind_eye_tower": ["逆转风眼塔", Vector2(0.362, 0.166)],
	"room_nightwatch_hall": ["观星值夜室", Vector2(0.844, 0.505)],
	"room_astrolabe_summit": ["塔顶星盘", Vector2(0.586, 0.252)]
}

enum Zoom { WORLD, REGION, TOWN }

var _zoom: Zoom
var _current: Dictionary
var _site: String
var _travel_sites: Array[String] = []
var _selected_site: String = ""
var _site_rows: Dictionary = {}


var destination: String = ""
enum Page { MAP, ROSTER, HOMES }

var _page: Page = Page.MAP
var roster: bool:
	get:
		return _page == Page.ROSTER
var _room: Dictionary = {}
var _point: Vector2
var _pins: Array[Dictionary] = []


func _ready() -> void:
	EventBus.input_device_changed.connect(queue_redraw.unbind(1))


func toggle(player: Vector2) -> void:
	if visible:
		hide()
		GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
		return
	if not GameState.can_player_move():
		return
	_current = DataManager.get_room(GameState.current_room_id)
	_room = DataManager.get_room(GameConstants.TOWN_ROOM_ID)
	_zoom = Zoom.TOWN if _current.has("guide") else Zoom.REGION
	_site = _current.id if SITES.has(_current.id) else GameConstants.TOWN_ROOM_ID
	_page = Page.MAP
	_refresh_travel_sites()
	destination = GameState.room_guidance().get("pin", "") if _current.has("guide") else ""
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
	var person: Dictionary = GameState.waiting_friend()
	for key: String in _room.guide.pins:
		var id: String = key
		var label: String = _room.guide.pins[key]
		var pos: Array = locations[key]
		if destination == "town_mailbox" and key == "portal_to_raine_house":
			id = destination
			pos = locations[id]
			label = DataManager.interactables[id].display_name
		elif not person.is_empty() and key == "town_well":
			id = person.id
			pos = person.pos
			label = "石井 · " + String(DataManager.characters[person.actor].name)
		var id_shop: String = stores.get(id, id if DataManager.shops.has(id) else "")
		_pins.append({"id": id, "name": label, "pos": Vector2(pos[0], pos[1]), "shop": id_shop})
	_point = player if _current.has("guide") else Vector2.INF
	if _site == GameConstants.TOWN_ROOM_ID and not _current.has("guide"):
		for entry: Dictionary in _room.portals:
			if entry.target_room == _current.id or _current.portals.any(func(exit: Dictionary) -> bool: return exit.target_room == entry.target_room):
				_point = Vector2(entry.pos[0], entry.pos[1])
				break
	GameState.set_ui_mode(GameConstants.UIMode.TOWN_GUIDE)
	show()
	queue_redraw()


func _refresh_travel_sites() -> void:
	_travel_sites = GameState.fast_travel_sites()
	_selected_site = ""
	for id: String in _travel_sites:
		if id != _site and GameState.can_fast_travel(id):
			_selected_site = id
			break


func _travel_targets() -> Array[String]:
	var targets: Array[String] = []
	for id: String in _travel_sites:
		if GameState.can_fast_travel(id):
			targets.append(id)
	return targets


func select_site(direction: int) -> void:
	if not visible or _zoom != Zoom.REGION:
		return
	var targets: Array[String] = _travel_targets()
	if targets.is_empty():
		return
	var idx: int = targets.find(_selected_site)
	var next: String = targets[0] if idx < 0 else targets[posmod(idx + direction, targets.size())]
	if next != _selected_site:
		_selected_site = next
		EventBus.sfx_requested.emit("cursor", -10.0)
		queue_redraw()


func confirm_travel() -> bool:
	if not visible or _zoom not in [Zoom.REGION, Zoom.WORLD] or not GameState.can_fast_travel(_selected_site):
		return false
	var target: String = _selected_site
	hide()
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	EventBus.sfx_requested.emit("page_turn", -7.0)
	EventBus.room_transition_requested.emit(target, GameConstants.DEFAULT_SPAWN_KEY)
	return true


func click_at(point: Vector2) -> void:
	for i: int in Zoom.size():
		if _map_tab(i).has_point(point):
			change_zoom(i - _zoom)
			return
	if _zoom == Zoom.WORLD:
		var world_area := Rect2(102, 122, 876, 701)
		for land_id: String in LANDS:
			var center: Vector2 = world_area.position + world_area.size * Vector2(LANDS[land_id][1])
			if Rect2(center - Vector2(67, 21), Vector2(134, 42)).has_point(point):
				var hub: String = String(REGION_HUBS.get(land_id, ""))
				if not hub.is_empty() and GameState.can_fast_travel(hub):
					_selected_site = hub
					confirm_travel()
					return
	if _zoom == Zoom.REGION:
		if FOOTER_TRAVEL.has_point(point) and GameState.can_fast_travel(_selected_site):
			confirm_travel()
			return
		var clicked: String = _hit_region_site(point)
		if not clicked.is_empty():
			if clicked == _selected_site:
				confirm_travel()
			else:
				_selected_site = clicked
				EventBus.sfx_requested.emit("cursor", -10.0)
				queue_redraw()
			return
	if FOOTER_PREV.has_point(point):
		switch_page(-1)
	elif FOOTER_NEXT.has_point(point):
		switch_page()
	elif FOOTER_CLOSE.has_point(point):
		toggle(_point)


func _hit_region_site(point: Vector2) -> String:
	for id: String in _travel_targets():
		var center: Vector2 = REGION_FRAME.position + REGION_FRAME.size * Vector2(SITES[id][1])
		if Rect2(center - Vector2(67, 21), Vector2(134, 42)).has_point(point):
			return id
		if _site_rows.has(id) and (_site_rows[id] as Rect2).has_point(point):
			return id
	return ""


func switch_page(direction: int = 1) -> void:
	if visible and _zoom != Zoom.TOWN:
		change_zoom(direction)
	elif visible:
		_page = posmod(_page + direction, Page.size()) as Page
		AtlasMotion.on(self).play(AtlasMotion.Cue.FOCUS, direction < 0, Vector2(120, 71))
		queue_redraw()


func _map_tab(index: int) -> Rect2:
	return Rect2(557 + index * 137, 56, 127, 47)


func change_zoom(direction: int) -> void:
	_zoom = posmod(_zoom + direction, Zoom.size()) as Zoom
	_page = Page.MAP
	if _zoom == Zoom.REGION:
		_refresh_travel_sites()
	queue_redraw()


func _write(at: Vector2, label: String, width: int, pixels: int, ink: Color, heading: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = get_theme_font("font", "InkTitle" if heading else "Label")
	draw_string(font, at, label, align, width, pixels, ink)


func _frame(area: Rect2, picture: Texture2D) -> void:
	draw_rect(area.grow(6), INK)
	draw_rect(area.grow(4), Color("ad7836"), false, 2)
	draw_texture_rect(picture, area, false)


func _card(area: Rect2, accent: Color = Color("b07a3c9e")) -> void:
	draw_rect(Rect2(area.position + Vector2(2, 3), area.size), Color("1e0d0438"))
	draw_rect(area, Color("382114f0"))
	draw_rect(area, accent, false, 1.4)
	draw_line(area.position + Vector2(2, 2), Vector2(area.end.x - 2, area.position.y + 2), Color("ffdf9322"), 1.0)


func _footer_button(area: Rect2, caption: String, color: Color) -> void:
	draw_style_box(get_theme_stylebox(&"normal", &"ParchmentAction"), area)
	_write(area.position + Vector2(0, 29), caption, int(area.size.x), 20, color, true, HORIZONTAL_ALIGNMENT_CENTER)


func _draw() -> void:
	if _room.is_empty():
		return
	draw_rect(get_rect(), Color("20170dcc"))
	draw_style_box(get_theme_stylebox("panel", "Folio"), Rect2(25, 18, 1030, 924))
	var titles: PackedStringArray = ["镇内导览", "居民行踪", "街坊人家"]
	var title: String = ["苍环大陆", "苍环各地", "麦穗镇 · " + titles[_page]][_zoom]
	_write(Vector2(88, 92), title, 440, 34, INK, true)
	for i: int in Zoom.size():
		var tab: Rect2 = _map_tab(i)
		if i == _zoom:
			draw_texture_rect(BRUSH, tab.grow(4), false)
		_write(tab.position + Vector2(0, 32), ZOOM_NAMES[i], int(tab.size.x), 23, CREAM if i == _zoom else INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	var minute: int = GameState.day_minute()
	var font: Font = get_theme_font("font", "Label")
	if _zoom == Zoom.WORLD:
		_draw_world()
	elif _zoom == Zoom.REGION:
		_draw_region()
	elif roster:
		_draw_roster(font, minute)
	else:
		_frame(TOWN_FRAME, TOWN)
		var factor: float = TOWN_FRAME.size.x / float(_room.width_tiles * _room.tile_size)
		if _page == Page.HOMES:
			_draw_families(font, minute, TOWN_FRAME.position, factor)
		else:
			_draw_street(minute, factor)
		if _point.is_finite():
			_compass(TOWN_FRAME.position + _point * factor)
	var local: bool = _zoom == Zoom.TOWN
	_footer_button(FOOTER_PREV, "←  " + (titles[_page - 1] if local else ZOOM_NAMES[_zoom - 1]), INK)
	_footer_button(FOOTER_NEXT, (titles[(_page + 1) % Page.size()] if local else ZOOM_NAMES[(_zoom + 1) % Zoom.size()]) + "  →", INK)
	var gp: bool = GameState.gamepad_mode
	if _zoom == Zoom.REGION and GameState.can_fast_travel(_selected_site):
		draw_style_box(get_theme_stylebox(&"normal", &"PrimaryAction"), FOOTER_TRAVEL)
		var label: String = "快速前往 · %s  %s" % [String(SITES[_selected_site][0]), InputPrompts.bracket(GameConstants.ACTION_INTERACT, gp)]
		_write(FOOTER_TRAVEL.position + Vector2(0, 29), label, int(FOOTER_TRAVEL.size.x), 19, Color("2e170a"), true, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_write(Vector2(474, 875), "↑↓ 切层级   ·   ←→ 翻页", 330, 17, INK, false, HORIZONTAL_ALIGNMENT_CENTER)
	_footer_button(FOOTER_CLOSE, "收图  " + InputPrompts.bracket(GameConstants.ACTION_CANCEL, gp), RUST)


func _stamp(at: Vector2, label: String, current: bool, faded: bool = false, fill: Color = Color("273c37"), selected: bool = false) -> void:
	var area := Rect2(at - Vector2(65, 19), Vector2(130, 38))
	if selected:
		draw_rect(area.grow(5), Color("ffd87a", 0.92), false, 2.5)
	draw_rect(area.grow(2), Color("321e19"))
	draw_rect(area, RUST if current else (Color("594635") if faded else fill))
	draw_rect(area.grow(-3), GOLD if selected else Color("d8ab68"), false, 1.5 if selected else 1.0)
	_write(at + Vector2(-65, 8), label, 130, 22, GOLD if selected else (Color("d2bea2") if faded else CREAM), true, HORIZONTAL_ALIGNMENT_CENTER)
	if current:
		draw_texture_rect(PIN, Rect2(at - Vector2(17, 58), Vector2(34, 41)), false)


func _draw_world() -> void:
	var area := Rect2(102, 122, 876, 701)
	_frame(area, WORLD)
	for id: String in LANDS:
		var land: Array = LANDS[id]
		_stamp(area.position + area.size * Vector2(land[1]), land[0], id == _current.region, not DataManager.REGION_DIRS.has(id))
	_write(Vector2(422, 343), "星　镜　海", 236, 26, CREAM, true, HORIZONTAL_ALIGNMENT_CENTER)
	var legend := Rect2(122, 760, 428, 44)
	_card(legend, Color("d8ab68b8"))
	var items: Array = [
		[RUST, "当前位置", 138],
		[Color("273c37"), "已开放", 272],
		[Color("594635"), "尚未开放", 392],
	]
	for entry: Array in items:
		var swatch := Rect2(float(entry[2]), 775, 16, 14)
		draw_rect(swatch, entry[0])
		draw_rect(swatch, GOLD, false, 1.0)
		_write(Vector2(float(entry[2]) + 24, 789), String(entry[1]), 108, 18, CREAM, true)


func _draw_region() -> void:
	var area := REGION_FRAME
	_frame(area, REGION)
	for id: String in SITES:
		var start: Vector2 = area.position + area.size * Vector2(SITES[id][1])
		var site_room: Dictionary = DataManager.get_room(id)
		for door: Dictionary in site_room.portals:
			var next: String = door.target_room
			if not SITES.has(next) or id >= next:
				continue
			if site_room.region == "red_canyon" or next == "room_wind_cellar":
				var end: Vector2 = area.position + area.size * Vector2(SITES[next][1])
				draw_line(start, end, INK, 5, true)
				draw_dashed_line(start, end, GOLD, 3, 7)
	_site_rows.clear()
	var last_land: String = ""
	var visible_sites: Array[String] = []
	for id: String in SITES:
		if id == _site or id in _travel_sites or _travel_sites.is_empty():
			visible_sites.append(id)
	var groups: int = 0
	var prev_group: String = ""
	for id: String in visible_sites:
		var g: String = DataManager.rooms[id].region
		if g != prev_group:
			groups += 1
			prev_group = g
	var avail_h: int = 620 - groups * 32 - maxi(0, groups - 1) * 5
	var row_step: int = clampi(floori(float(avail_h) / float(maxi(1, visible_sites.size()))), 18, 38)
	var row_font: int = 14 if row_step < 24 else (16 if row_step < 30 else 20)
	var y: int = 148
	for id: String in SITES:
		var site: Array = SITES[id]
		var current: bool = id == _site
		var unlocked: bool = id in _travel_sites
		var chosen: bool = not current and id == _selected_site and GameState.can_fast_travel(id)
		var point: Vector2 = area.position + area.size * Vector2(site[1])
		var land: String = DataManager.rooms[id].region
		var fill: Color = Color("28485e") if land == "frost_mirror" else (Color("4e2e24") if land == "red_canyon" else (Color("1e545c") if land == "coral_port" else (Color("235234") if land == "emerald_forest" else (Color("6b4b22") if land == "white_sand" else (Color("282f5c") if land == "star_island" else Color("273c37"))))))
		if current or unlocked or _travel_sites.is_empty():
			_stamp(point, site[0], current, not current and not unlocked and not _travel_sites.is_empty(), fill, chosen)
		if id not in visible_sites:
			continue
		if land != last_land:
			if not last_land.is_empty():
				y += 6
			last_land = land
			_write(Vector2(806, y), LANDS[land][0], 126, 22 if row_step < 30 else 24, INK, true)
			_write(Vector2(918, y), "%d%%" % GameState.get_region_progress(land), 77, 19, TEAL, true, HORIZONTAL_ALIGNMENT_RIGHT)
			draw_line(Vector2(806, y + 8), Vector2(996, y + 8), Color("ac7648"), 2)
			y += 34 if row_step < 30 else 41
		_site_rows[id] = Rect2(796, y - row_step + 10, 204, row_step - 2)
		if current:
			draw_texture_rect(BRUSH, Rect2(792, y - row_step + 8, 209, row_step + 2), false)
			_write(Vector2(822, y), String(site[0]), 149, row_font, CREAM, true, HORIZONTAL_ALIGNMENT_CENTER)
		elif chosen:
			draw_rect(Rect2(798, y - row_step + 10, 200, row_step - 3), Color("7f2b18"))
			draw_rect(Rect2(798, y - row_step + 10, 200, row_step - 3), GOLD, false, 1.5)
			_write(Vector2(811, y), "✦  " + String(site[0]), 182, row_font, GOLD, true)
		elif unlocked:
			_write(Vector2(811, y), "✦  " + String(site[0]), 182, row_font, TEAL, false)
		else:
			_write(Vector2(811, y), "·   " + String(site[0]), 182, row_font, Color("7d6552") if not _travel_sites.is_empty() else INK, false)
		y += row_step
	_write(Vector2(798, 780), "◆  当前所在地", 205, 19, RUST, true, HORIZONTAL_ALIGNMENT_CENTER)
	if not _travel_targets().is_empty():
		var gp: bool = GameState.gamepad_mode
		var hint: String = "LB/RB 选驿站 · A 快传" if gp else "Q/E 选驿站 · Z 快传"
		_write(Vector2(796, 808), hint, 204, 16, TEAL, true, HORIZONTAL_ALIGNMENT_CENTER)


func _compass(at: Vector2) -> void:
	draw_circle(at, 13, Color("3d241b"))
	draw_circle(at, 11, CREAM)
	draw_circle(at, 9, Color("007375"))
	draw_circle(at, 4, Color("aaffee"))


func _number(at: Vector2, number: int, color: Color) -> void:
	draw_circle(at, 17, INK)
	draw_circle(at, 16, GOLD)
	draw_circle(at, 14, color)
	_write(at + Vector2(-15, 6), str(number), 30, 18, CREAM, true, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_street(minute: int, factor: float) -> void:
	if _point.is_finite():
		_compass(Vector2(573, 142))
	_write(Vector2(599, 149), "我的位置" if _point.is_finite() else "镇内地标", 156, 20, TEAL, true)
	_write(Vector2(768, 149), DataManager.town.sky(minute).label + "  " + TownSchedule.clock(minute), 218, 21, INK, true, HORIZONTAL_ALIGNMENT_RIGHT)
	for i: int in _pins.size():
		var pin: Dictionary = _pins[i]
		var point: Vector2 = TOWN_FRAME.position + pin.pos * factor - Vector2(0, 22)
		var row := Vector2(574, 191 + 40 * i)
		var active: bool = pin.id == destination
		if active:
			draw_texture_rect(BRUSH, Rect2(row - Vector2(28, 20), Vector2(455, 40)), false)
			draw_texture_rect(PIN, Rect2(point - Vector2(15, 50), Vector2(30, 36)), false)
		elif i % 2 == 0:
			draw_rect(Rect2(row - Vector2(24, 19), Vector2(440, 38)), Color("85452013"))
		for center: Vector2 in [point, row]:
			_number(center, i + 1, RUST if active else Color("3e2b21"))
		var shop: String = pin.shop
		if not shop.is_empty():
			var color: Color = TEAL if GameState.shop_open(shop) else RUST
			_write(row + Vector2(263, 7), DataManager.town.hours(shop), 145, 19, CREAM if active else color, true, HORIZONTAL_ALIGNMENT_RIGHT)
		_write(row + Vector2(28, 7), pin.name, 235, 21, CREAM if active else INK, true)
	_write(Vector2(560, 796), "青字营业　朱字打烊", 428, 18, INK)
	if not destination.is_empty():
		_write(Vector2(560, 824), GameState.room_hint(), 432, 19, RUST, true)


func _draw_families(font: Font, minute: int, origin: Vector2, factor: float) -> void:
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
		var mark: Color = mint if available else GOLD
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
		var row: Vector2 = Vector2(573, 151 + index * 60)
		_card(Rect2(row - Vector2(22, 25), Vector2(441, 56)), Color("94cf8690") if available else Color("b07a3c96"))
		index += 1
		for dot: Vector2 in [point, row]:
			draw_circle(dot, 15, Color("28442e") if available else Color("462d32"))
			draw_circle(dot, 15, mark, false, 2)
			draw_string(font, dot + Vector2(-15, 6), str(index), HORIZONTAL_ALIGNMENT_CENTER, 30, 17, mark)
		draw_string(font, row + Vector2(25, -2), label, HORIZONTAL_ALIGNMENT_LEFT, 180, 20, GOLD)
		draw_string(font, row + Vector2(228, -2), status, HORIZONTAL_ALIGNMENT_RIGHT, 180, 19, mark)
		draw_string(font, row + Vector2(25, 22), "　".join(names), HORIZONTAL_ALIGNMENT_LEFT, 375, 18, Color("fff0d6"))
	draw_string(font, Vector2(562, 818), "绿签处有人在家", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TEAL)


func _draw_roster(font: Font, minute: int) -> void:
	var residents: Array = DataManager.town.residents()
	for i: int in range(residents.size()):
		var id: String = residents[i]
		var npc: Dictionary = DataManager.get_npc(id)
		var cfg: Dictionary = DataManager.town.placement(id)
		var shift: Dictionary = DataManager.town.period(id, minute)
		var point: Vector2 = Vector2(85 + (i / 10) * 464, 125 + (i % 10) * 70)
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
		_card(Rect2(point, Vector2(449, 64)), Color("94cf8680") if not shift.is_empty() else Color("9e6b3a7a"))
		var portrait_box := Rect2(point + Vector2(6, 5), Vector2(54, 54))
		draw_rect(portrait_box, Color("1f110a"))
		draw_texture_rect(DataManager.load_texture(npc.portrait), portrait_box.grow(-2), false)
		draw_rect(portrait_box, GOLD, false, 1.3)
		draw_string(font, point + Vector2(72, 26), name_text, HORIZONTAL_ALIGNMENT_LEFT, 216, 21, Color("f5d697"))
		draw_string(font, point + Vector2(72, 51), place, HORIZONTAL_ALIGNMENT_LEFT, 218, 18, Color("f3dbbb"))
		draw_string(font, point + Vector2(294, 38), task, HORIZONTAL_ALIGNMENT_RIGHT, 140, 20, Color("c2e592") if not shift.is_empty() else Color("c2b5a3"))
