class_name HeroStatus
extends Control

signal closed

const INK := Color("3d281e")
const MUTED := Color("785037")
const RED := Color("942f1c")
const TEAL := Color("23654e")
const GOLD := Color("bc852c")
const LINE := Color("9853217a")
const PAGE_SIZE := 6
const FIRST_ROW := Rect2(380, 185, 625, 74)
const ROW_STEP := 91

var _index: int
var _page: int
var _first_page: int
var _target: int
var _forecast: Dictionary
var _remaining: Array[int] = []
var _hero: Dictionary
var _growth: Dictionary
var _build: Dictionary
var _combat: Dictionary
var _stats: Dictionary
var _vitals: Dictionary
var _portrait: Texture2D
var _bio_title: String
var _bio: String
var _gear: Array[String] = []


func _ready() -> void:
	$Back.pressed.connect(closed.emit)
	$Prev.pressed.connect(_turn.bind(-1))
	$Next.pressed.connect(_turn.bind(1))
	$Flip.pressed.connect(_flip)
	visibility_changed.connect(_reset)


func _reset() -> void:
	if not is_visible_in_tree():
		_page = 0
		_index = 0


func _roster() -> Array[String]:
	return GameState.recruited_ids if not GameState.recruited_ids.is_empty() else GameState.party_ids


func _turn(step: int) -> void:
	var roster: Array[String] = _roster()
	if roster.size() < 2:
		return
	_index = wrapi(_index + step, 0, roster.size())
	refresh()


func _page_for(index: int) -> int:
	return floori(float(index) / PAGE_SIZE) + 1


func _next_page() -> int:
	var last: int = _page_for(DataManager.battle_rules.growth.milestones.size() - 1)
	var next: int = 1 if _page == last else _page + 1
	return 0 if next == _first_page else next


func _flip() -> void:
	if _page == 0:
		var entries: Array = DataManager.battle_rules.growth.milestones
		var index: int = entries.find(_growth.next_milestone)
		_target = index if index >= 0 else entries.size() - 1
		_first_page = _page_for(_target)
		_page = _first_page
	else:
		_page = _next_page()
		_target = maxi(0, (_page - 1) * PAGE_SIZE)
	_preview()


func _select(index: int) -> void:
	_target = wrapi(index, 0, DataManager.battle_rules.growth.milestones.size())
	_page = _page_for(_target)
	_preview()


func _preview() -> void:
	_forecast = {}
	if _page == 0:
		$Flip.text = "查看里程碑  [Z]"
	else:
		var left: int = _remaining[_target]
		if left > 0:
			_forecast = GameState.progression(_hero.id, left)
		$Flip.text = "返回属性  [Z]" if _next_page() == 0 else "下一页  [Z]"
	queue_redraw()


func _row(i: int) -> Rect2:
	return Rect2(FIRST_ROW.position + Vector2.DOWN * ROW_STEP * i, FIRST_ROW.size)


func scroll(step: int) -> void:
	if _page == 0:
		_turn(step)
	else:
		_select(_target + step)


func _gui_input(event: InputEvent) -> void:
	var hover: bool = event is InputEventMouseMotion and not event.relative.is_zero_approx()
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if _page == 0 or not (hover or click):
		return
	for i: int in PAGE_SIZE:
		var index: int = (_page - 1) * PAGE_SIZE + i
		if index != _target and _row(i).has_point((event as InputEventMouse).position) and index < DataManager.battle_rules.growth.milestones.size():
			_select(index)
			accept_event()
			return


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
		_turn(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
		_turn(1)
	elif _page > 0 and event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_select(_target - 1)
	elif _page > 0 and event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_select(_target + 1)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_flip()


func refresh() -> void:
	var roster: Array[String] = _roster()
	$Prev.visible = roster.size() > 1
	$Next.visible = $Prev.visible
	_index = mini(_index, roster.size() - 1)
	var actor: String = roster[_index]
	_hero = DataManager.get_character(actor)
	_growth = GameState.progression(actor)
	_remaining.clear()
	var rules: Dictionary = DataManager.battle_rules.growth
	for entry: Dictionary in rules.milestones:
		_remaining.append(HeroGrowth.exp_to_level(rules, _growth, entry.level))
	_build = GameState.study_plan(actor)
	_stats = GameState.equipped_stats(actor)
	_combat = GameState.combat_stats(actor)
	_vitals = GameState.vitals.get(actor, {})
	_refresh_profile()
	_gear.clear()
	var slots: Array[String] = PartyPanel.active_slots()
	for i: int in slots.size():
		_gear.append(GameState.equipped_item(actor, slots[i], PartyPanel.slot_index(i)))
	_preview()


func _text(value: String, x: int, y: int, width: int, font_size: int = 22, color: Color = INK, bold: bool = false, centered: bool = false) -> void:
	var font: Font = get_theme_font(&"font", &"InkTitle" if bold else &"InkNote")
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, Vector2(x, y), value, align, width, font_size, color)


func _diamond(center: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2.UP * radius,
		center + Vector2.RIGHT * radius,
		center + Vector2.DOWN * radius,
		center + Vector2.LEFT * radius,
	]), color)


func _sheet(area: Rect2) -> void:
	draw_rect(Rect2(area.position + Vector2(3, 4), area.size), Color("58301424"))
	draw_rect(area, Color("faf0d5f0"))
	draw_rect(area, Color("a971369e"), false, 1.5)
	draw_rect(area.grow(-4), Color("d4a8625e"), false, 1.0)
	for corner: Vector2 in [
		area.position + Vector2(6, 6),
		Vector2(area.end.x - 6, area.position.y + 6),
		Vector2(area.position.x + 6, area.end.y - 6),
		area.end - Vector2(6, 6),
	]:
		_diamond(corner, 2.8, GOLD)


func _rule(y: int) -> void:
	draw_line(Vector2(394, y), Vector2(1008, y), LINE, 1.5)
	_diamond(Vector2(384, y), 4.5, GOLD)
	_diamond(Vector2(384, y), 2.5, RED)


func _meter(y: int, key: String, current: int, total: int, color: Color, bar_type: StringName) -> void:
	_text(key, 48, y, 56, 18, color, true)
	var value: String = "%d / %d" % [current, total] if total else "已满级"
	_text(value, 100, y, 188, 19, INK, true, true)
	draw_style_box(get_theme_stylebox(&"background", bar_type), Rect2(48, y + 10, 240, 14))
	var ratio: float = clampf(float(current) / total if total else 1.0, 0.0, 1.0)
	if ratio > 0.0:
		draw_style_box(get_theme_stylebox(&"fill", bar_type), Rect2(50, y + 12, maxf(6.0, 236.0 * ratio), 10))


func _refresh_profile() -> void:
	_bio_title = "人物档案"
	_bio = _hero.bio
	var mood: String = GameConstants.MOOD_NEUTRAL
	for update: Dictionary in _hero.get("bio_updates", []):
		if GameState.has_flag(update.flag):
			_bio_title = "人物档案 · " + update.label
			_bio = update.text
			mood = update.mood
	var face: String = _hero.portrait if mood == GameConstants.MOOD_NEUTRAL else _hero.id
	_portrait = DataManager.get_portrait_texture(face, mood)
	$Portrait.texture = _portrait


func _bio_card() -> void:
	if _bio.is_empty():
		return
	var card := Rect2(36, 691, 264, 149)
	draw_rect(Rect2(card.position + Vector2(2, 3), card.size), Color("5830141e"))
	draw_rect(card, Color("faf0d5f2"))
	draw_rect(card, Color("a971369e"), false, 1.3)
	draw_rect(card.grow(-3), Color("d4a8625e"), false, 1.0)
	_diamond(Vector2(50, 706), 3.0, GOLD)
	_diamond(Vector2(50, 706), 1.6, RED)
	_text(_bio_title, 60, 712, 222, 15, RED, true)
	draw_line(Vector2(46, 719), Vector2(290, 719), LINE, 1.0)
	draw_multiline_string(get_theme_font(&"font", &"InkNote"), Vector2(46, 738), _bio, HORIZONTAL_ALIGNMENT_LEFT, 244, 14, 5, INK)


func _draw() -> void:
	if _hero.is_empty():
		return
	_text("角色状态", 35, 68, 266, 36, INK, true, true)
	_text("Lv.%d" % _stats.level, 35, 106, 266, 24, RED, true, true)
	draw_circle(Vector2(168, 220), 96, Color("5a341824"))
	_text(_hero.name, 80, 365, 176, 30, INK, true, true)
	_text(_hero.title, 31, 400, 274, 18, RED, true, true)
	var role_text: String = _hero.role
	if _roster().size() > GameConstants.MAX_ACTIVE_PARTY:
		role_text += " · " + ("出战中" if _hero.id in GameState.party_ids else "候补中")
	_text(role_text, 31, 425, 274, 17, MUTED, false, true)
	_text("%d 岁  ·  %s" % [_hero.age, _hero.region_name], 31, 448, 274, 16, MUTED, false, true)
	draw_line(Vector2(54, 461), Vector2(282, 461), LINE, 1.2)
	var hp: int = _vitals.get("hp", _stats.max_hp)
	var low_hp: bool = hp * 4 <= _stats.max_hp
	_meter(489, "HP", hp, _stats.max_hp, RED if low_hp else TEAL, &"CriticalBar" if low_hp else &"HealthBar")
	_meter(539, "SP", _vitals.get("sp", _stats.max_sp), _stats.max_sp, Color("285f7d"), &"SpiritBar")
	_meter(589, "EXP", _growth.current, _growth.need, Color("925710"), &"ExperienceBar")
	_text("战斗 %d   ·   任务 %d" % [_growth.battle_exp, _growth.quest_exp], 35, 639, 266, 17, MUTED, false, true)
	var points_box := Rect2(54, 653, 228, 32)
	draw_rect(points_box, Color("faf0d5ea"))
	draw_rect(points_box, Color("a971369e"), false, 1.2)
	_text("技艺点   %d / %d" % [_build.left, _growth.points], 54, 676, 228, 19, RED, true, true)
	_bio_card()
	if _page == 0:
		_attributes()
		_next_reward()
	else:
		_milestones()
		_draw_forecast()
	var guide: String = "←→ 换人  ·  Z 里程碑  ·  Q/E / Tab 切栏  ·  C 关闭"
	if _page > 0:
		guide = "↑↓ 选等级  ·  ←→ 换人  ·  Z 翻页  ·  Tab 切栏"
	elif _roster().size() <= 1:
		guide = "←→ / Q E / Tab 切栏  ·  Z 里程碑  ·  C 关闭"
	_text(guide, 360, 936, 456, 15, MUTED, false, true)


func _attributes() -> void:
	_text("属性成长", 381, 86, 220, 36, INK, true)
	_text("%s  /  %s属性" % [GameConstants.BATTLE_TAGS[_hero.weapon_type], GameConstants.BATTLE_TAGS[_hero.element]], 716, 82, 210, 22, RED)
	_rule(101)
	var x: int = 384
	for key: String in GameConstants.ATTRIBUTES:
		var main: bool = key == _hero.attack_attribute
		_text(GameConstants.ATTRIBUTES[key], x, 136, 54, 22, RED if main else INK, true)
		_text(str(_stats[key]), x + 55, 136, 53, 23, INK, true)
		_text(_gain(_growth.next_gains.get(key, 0)), x + 104, 136, 48, 19, TEAL)
		x += 160
	_text("%s提升攻击    ·    力量与体质提升 HP    ·    智力提升 SP 与治疗" % GameConstants.ATTRIBUTES[_hero.attack_attribute], 383, 166, 625, 18, MUTED)
	_sheet(Rect2(368, 178, 648, 282))
	var headers := ["能力", "基础", "里程碑", "装备", "料理", "合计", "下一级"]
	for i: int in headers.size():
		_text(headers[i], 378 + 90 * i, 204, 90, 18, MUTED, true, true)
	var row: int = 0
	for key: String in GameConstants.GROWTH_STATS:
		var y: int = 234 + 28 * row
		var bonus: int = _growth.bonuses.get(key, 0)
		var meal: int = GameState.meal_bonus(key)
		var gear: int = _stats[key] - _growth.stats[key] - meal
		var gain: int = _growth.next_gains.get(key, 0)
		var values := [GameConstants.GROWTH_STATS[key], str(_growth.stats[key] - bonus), _gain(bonus), _gain(gear), _gain(meal), str(_stats[key]), _gain(gain)]
		if row % 2 == 0:
			draw_rect(Rect2(380, y - 22, 624, 28), Color("b4682217"))
		for i: int in values.size():
			var color: Color = RED if i == 5 else (TEAL if i in [4, 6] else INK)
			_text(values[i], 378 + i * 90, y, 90, 20, color, i == 5, true)
		row += 1
	draw_line(Vector2(384, 359), Vector2(1000, 359), LINE, 1.2)
	var names := ["元素术攻", "元素术防", "防御穿透", "暴击几率", "暴击伤害", "破防追伤", "防御格挡", "防御回气", "治疗加成"]
	var index: int = 0
	for key: String in GameConstants.COMBAT_STATS:
		var left: int = 386 + 215 * (index % 3)
		var top: int = 389 + 29 * floori(index / 3.0)
		_text(names[index], left, top, 100, 19, INK)
		_text(PartyPanel.combat_value(key, _combat[key]), left + 96, top, 84, 20, TEAL, true)
		index += 1
	_loadout()


func _gain(value: int) -> String:
	return "%+d" % value if value else "—"


func _loadout() -> void:
	var slots: Array[String] = PartyPanel.active_slots()
	var labels: Array[String] = PartyPanel.active_labels()
	var compact: bool = slots.size() > 6
	var start_y: int = 486 if compact else 495
	var step_y: int = 26 if compact else 36
	var icon_sz: int = 26 if compact else 36
	var icon_dy: int = 22 if compact else 29
	var font_sz: int = 17 if compact else 20
	for i: int in _gear.size():
		var x: int = 383 + 318 * (i % 2)
		var y: int = start_y + step_y * (i >> 1)
		_text(labels[i], x, y, 90, 17 if compact else 19, MUTED)
		var id: String = _gear[i]
		if slots[i] == GameConstants.SLOT_KEEPSAKE:
			var element: String = _hero.keepsakes.get(id, {}).get("element", "empty")
			draw_texture_rect(get_theme_icon(element, &"Element"), Rect2(x + 74, y - icon_dy, icon_sz, icon_sz), false)
			_text(PartyPanel.keepsake_label(_hero.id, id) if id else "空", x + 115, y, 193, font_sz, TEAL if id else MUTED)
			continue
		if id and has_theme_icon(id, &"Item"):
			draw_texture_rect(get_theme_icon(id, &"Item"), Rect2(x + 74, y - icon_dy, icon_sz, icon_sz), false)
		_text(PartyPanel.gear_label(id) if id else "空", x + 115, y, 193, font_sz, INK if id else MUTED)
	_rule(584)
	_text("特性与被动", 380, 611, 300, 25, INK, true)
	var text: String = PartyPanel.trait_summary(_hero, _stats.level)
	if not _growth.unlocked:
		text = "交印后生效   " + text
	draw_multiline_string(get_theme_font(&"font", &"InkNote"), Vector2(383, 638), text, HORIZONTAL_ALIGNMENT_LEFT, 619, 18, 2, INK)
	var token_id: String = GameState.equipped_item(_hero.id, GameConstants.SLOT_KEEPSAKE)
	if token_id:
		var effect: Dictionary = DataManager.battle_rules.keepsake_traits[_hero.keepsakes[token_id].trait]
		_text("信物 · %s    %s" % [effect.name, effect.description], 383, 687, 619, 18, TEAL)
	var passive: PackedStringArray = []
	for key: String in _build.worn:
		passive.append(_hero.talents[key].name + "  〔%d〕" % _build.ranks[key])
	_text("已装备    " + ("   /   ".join(passive) if not passive.is_empty() else "暂无被动"), 383, 717, 613, 20, TEAL)


func _milestones() -> void:
	var entries: Array = DataManager.battle_rules.growth.milestones
	_text("等级里程碑", 381, 86, 310, 36, INK, true)
	_text("第 %d / %d 页" % [_page, _page_for(entries.size() - 1)], 777, 82, 160, 21, RED)
	_rule(113)
	_text("达到等级后自动获得奖励", 383, 155, 440, 20, MUTED)
	_text("还需经验", 827, 155, 170, 20, MUTED, true, true)
	_sheet(Rect2(368, 172, 648, 554))
	for i: int in PAGE_SIZE:
		var index: int = (_page - 1) * PAGE_SIZE + i
		if index >= entries.size():
			break
		var entry: Dictionary = entries[index]
		var reached: bool = entry.level <= _stats.level
		var row: Rect2 = _row(i)
		var learning: String = _learning(entry.level)
		if entry.has("study_points"):
			learning = ("技艺点 +%d    %s" % [entry.study_points, learning]).strip_edges()
		var y: int = int(row.position.y) + (45 if learning.is_empty() else 34)
		var ink: Color = TEAL if reached else (RED if index == _target else MUTED)
		if index == _target:
			draw_rect(row, Color(ink, 0.11))
			draw_rect(row, Color(ink, 0.36), false, 1.2)
			draw_rect(Rect2(row.position, Vector2(4, row.size.y)), ink)
		elif i % 2 == 0:
			draw_rect(row, Color("b468220d"))
		draw_circle(Vector2(404, y - 7), 9, ink, reached, -1 if reached else 2, true)
		_text("Lv.%d" % entry.level, 430, y, 85, 22, ink, true)
		_text(entry.name, 524, y, 156, 24, INK, true)
		_text(_reward(entry), 690, y, 135, 22, ink)
		_text("已获得" if reached else "%d EXP" % _remaining[index], 827, y, 170, 20, ink, false, true)
		if not learning.is_empty():
			_text(learning, 431, y + 32, 568, 18, MUTED)


func _draw_forecast() -> void:
	_rule(738)
	var entry: Dictionary = DataManager.battle_rules.growth.milestones[_target]
	var title: String
	var gains: PackedStringArray = []
	if _forecast.is_empty():
		title = "Lv.%d    %s已达成    ·    当前里程碑总加成" % [entry.level, entry.name]
		for key: String in GameConstants.GROWTH_STATS:
			if _growth.bonuses.has(key):
				gains.append("%s +%d" % [GameConstants.GROWTH_STATS[key], _growth.bonuses[key]])
	else:
		title = "Lv.%d → Lv.%d    含里程碑奖励    技艺点 +%d" % [_stats.level, entry.level, _forecast.points - _growth.points]
		for key: String in GameConstants.GROWTH_STATS:
			gains.append("%s +%d" % [GameConstants.GROWTH_STATS[key], _forecast.stats[key] - _growth.stats[key]])
	_text(title, 383, 781, 610, 23, TEAL if _forecast.is_empty() else RED, true)
	_text("   ".join(gains), 383, 820, 620, 20, INK)


func _learning(level: int) -> String:
	var options: PackedStringArray = []
	var ranks: Array[int] = []
	ranks.assign(DataManager.battle_rules.growth.rank_levels)
	if level in ranks:
		options.append("招式 %d 阶" % (ranks.find(level) + 1))
	for key: String in _hero.get("advanced", []):
		var skill: Dictionary = DataManager.skills[key]
		if skill.get("learn_level") == level:
			options.append(skill.name)
	for talent: Dictionary in _hero.get("talents", {}).values():
		if talent.get("learn_level") == level:
			options.append(talent.name)
	return ("研习等级条件    " + "  ·  ".join(options)) if not options.is_empty() else ""


func _reward(entry: Dictionary) -> String:
	return "%s +%d" % [GameConstants.GROWTH_STATS[entry.stat], entry.value]


func _next_reward() -> void:
	_rule(738)
	var entry: Dictionary = _growth.next_milestone
	if entry.is_empty():
		_text("全部里程碑已达成", 382, 792, 623, 25, TEAL, true)
	else:
		var reward: String = _reward(entry)
		if entry.has("study_points"):
			reward += "    技艺点 +%d" % entry.study_points
		_text("下一站    Lv.%d    %s     %s" % [entry.level, entry.name, reward], 382, 784, 624, 24, RED, true)
		var left: int = _growth.need - _growth.current
		var detail: String = "再获 %d EXP 即可升级并达成里程碑" % left
		if _growth.milestone_exp != left:
			detail = "距里程碑 %d EXP    ·    距升级 %d EXP" % [_growth.milestone_exp, left]
		_text(detail, 383, 822, 620, 20, MUTED)
