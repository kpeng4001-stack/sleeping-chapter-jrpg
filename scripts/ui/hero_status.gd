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

var _index: int
var _page: int
var _hero: Dictionary
var _growth: Dictionary
var _build: Dictionary
var _stats: Dictionary
var _vitals: Dictionary
var _portrait: Texture2D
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


func _turn(step: int) -> void:
	_index = wrapi(_index + step, 0, GameState.party_ids.size())
	refresh()


func _flip() -> void:
	var count: int = DataManager.battle_rules.growth.milestones.size()
	_page = (_page + 1) % (ceili(float(count) / PAGE_SIZE) + 1)
	refresh()


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
		_turn(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
		_turn(1)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_flip()


func refresh() -> void:
	_index = mini(_index, GameState.party_ids.size() - 1)
	var actor: String = GameState.party_ids[_index]
	_hero = DataManager.get_character(actor)
	_growth = GameState.progression(actor)
	_build = GameState.study_plan(actor)
	_stats = GameState.equipped_stats(actor)
	_vitals = GameState.vitals.get(actor, {})
	_portrait = DataManager.get_portrait_texture(_hero.portrait)
	_gear.clear()
	for i: int in PartyPanel.SLOTS.size():
		_gear.append(GameState.equipped_item(actor, PartyPanel.SLOTS[i], i == 2))
	var count: int = DataManager.battle_rules.growth.milestones.size()
	$Flip.text = "查看里程碑  [Z]" if _page == 0 else ("下一页  [Z]" if _page * PAGE_SIZE < count else "返回属性  [Z]")
	queue_redraw()


func _text(value: String, x: int, y: int, width: int, font_size: int = 22, color: Color = INK, bold: bool = false, centered: bool = false) -> void:
	var font: Font = get_theme_font(&"font", &"InkTitle" if bold else &"InkNote")
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, Vector2(x, y), value, align, width, font_size, color)


func _rule(y: int) -> void:
	draw_line(Vector2(390, y), Vector2(1008, y), LINE, 1.5)
	draw_rect(Rect2(381, y - 3, 6, 6), RED)


func _meter(y: int, key: String, current: int, total: int, color: Color) -> void:
	_text(key, 48, y, 56, 19, color, true)
	var value: String = "%d / %d" % [current, total] if total else "已满级"
	_text(value, 100, y, 190, 20, INK, true, true)
	draw_rect(Rect2(48, y + 11, 240, 11), Color("73432d"))
	draw_rect(Rect2(50, y + 13, 236, 7), Color("c7a478"))
	var ratio: float = float(current) / total if total else 1.0
	draw_rect(Rect2(50, y + 13, 236 * ratio, 7), color)
	draw_rect(Rect2(50, y + 13, 236 * ratio, 2), Color("ffffff5c"))


func _draw() -> void:
	if _hero.is_empty():
		return
	_text("角色状态", 35, 90, 266, 40, INK, true, true)
	_text("Lv.%d" % _stats.level, 35, 137, 266, 27, RED, true, true)
	draw_circle(Vector2(168, 276), 117, Color("ab6b291f"))
	draw_arc(Vector2(168, 276), 118, 0, TAU, 96, GOLD, 2, true)
	draw_texture_rect(_portrait, Rect2(53, 158, 230, 230), false)
	_text(_hero.name, 71, 441, 194, 33, INK, true, true)
	_text(_hero.title, 31, 486, 274, 20, RED, true, true)
	_text(_hero.role, 31, 524, 274, 19, MUTED, false, true)
	_meter(580, "HP", _vitals.get("hp", _stats.max_hp), _stats.max_hp, Color("a53b2b"))
	_meter(644, "SP", _vitals.get("sp", _stats.max_sp), _stats.max_sp, Color("285f7d"))
	_meter(708, "EXP", _growth.current, _growth.need, TEAL)
	_text("技艺点   %d / %d" % [_build.left, _growth.points], 35, 786, 266, 22, RED, true, true)
	_text("←  换人   %d / %d  →" % [_index + 1, GameState.party_ids.size()], 35, 830, 266, 19, MUTED, false, true)
	for y: int in range(174, 414, 4):
		var alpha: float = 0.68 * smoothstep(174, 233, y) * (1.0 - smoothstep(338, 414, y))
		draw_rect(Rect2(363, y, 670, 4), Color(1.0, 0.92, 0.77, alpha))
	if _page == 0:
		_attributes()
	else:
		_milestones()
	_next_reward()


func _attributes() -> void:
	_text("战斗属性", 381, 86, 290, 36, INK, true)
	_text("%s  /  %s属性" % [GameConstants.BATTLE_TAGS[_hero.weapon_type], GameConstants.BATTLE_TAGS[_hero.element]], 731, 82, 210, 22, RED)
	_rule(113)
	var headers := ["能力", "基础", "里程碑", "装备", "合计", "下一级"]
	for i: int in headers.size():
		_text(headers[i], 377 + 106 * i, 151, 95, 19, MUTED, true, true)
	var row: int = 0
	for key: String in GameConstants.GROWTH_STATS:
		var y: int = 193 + 41 * row
		var bonus: int = _growth.bonuses.get(key, 0)
		var gear: int = _stats[key] - _growth.stats[key]
		var gain: int = _growth.next_gains.get(key, 0)
		var values := [GameConstants.GROWTH_STATS[key], str(_growth.stats[key] - bonus), _gain(bonus), _gain(gear), str(_stats[key]), _gain(gain)]
		if row % 2 == 0:
			draw_rect(Rect2(380, y - 29, 626, 38), Color("b4682217"))
		for i: int in values.size():
			var color: Color = RED if i == 4 else (TEAL if i == 5 else INK)
			_text(values[i], 377 + i * 106, y, 95, 22, color, i == 4, true)
		row += 1
	_rule(379)
	_loadout()


func _gain(value: int) -> String:
	return "%+d" % value if value else "—"


func _loadout() -> void:
	_text("随身装备", 380, 425, 320, 27, INK, true)
	for i: int in _gear.size():
		var x: int = 383 + 318 * (i % 2)
		var y: int = 472 + 52 * (i >> 1)
		_text(PartyPanel.LABELS[i], x, y, 90, 19, MUTED)
		var id: String = _gear[i]
		if id and has_theme_icon(id, &"Item"):
			draw_texture_rect(get_theme_icon(id, &"Item"), Rect2(x + 74, y - 29, 36, 36), false)
		_text(PartyPanel.gear_label(id) if id else "空", x + 115, y, 193, 20, INK if id else MUTED)
	_rule(550)
	_text("特性与被动", 380, 595, 300, 27, INK, true)
	var text: String = PartyPanel.trait_summary(_hero, _stats.level)
	if not _growth.unlocked:
		text = "交印后生效   " + text
	draw_multiline_string(get_theme_font(&"font", &"InkNote"), Vector2(383, 635), text, HORIZONTAL_ALIGNMENT_LEFT, 612, 21, 2, INK)
	var passive: PackedStringArray = []
	for key: String in _build.worn:
		passive.append(_hero.talents[key].name + "  〔%d〕" % _build.ranks[key])
	_text("已装备    " + ("   /   ".join(passive) if not passive.is_empty() else "暂无被动"), 383, 705, 613, 20, TEAL)


func _milestones() -> void:
	var entries: Array = DataManager.battle_rules.growth.milestones
	_text("等级里程碑", 381, 86, 310, 36, INK, true)
	_text("第 %d / %d 页" % [_page, ceili(float(entries.size()) / PAGE_SIZE)], 777, 82, 160, 21, RED)
	_rule(113)
	_text("到达等级自动生效，奖励可以累积。", 383, 157, 620, 21, MUTED)
	for i: int in PAGE_SIZE:
		var index: int = (_page - 1) * PAGE_SIZE + i
		if index >= entries.size():
			break
		var entry: Dictionary = entries[index]
		var reached: bool = entry.level <= _stats.level
		var next: bool = entry == _growth.next_milestone
		var y: int = 219 + 91 * i
		var ink: Color = TEAL if reached else (RED if next else MUTED)
		if next:
			draw_rect(Rect2(380, y - 34, 625, 74), Color("c8781d26"))
		draw_circle(Vector2(404, y - 7), 9, ink, reached, -1 if reached else 2, true)
		_text("Lv.%d" % entry.level, 430, y, 85, 22, ink, true)
		_text(entry.name, 536, y, 185, 24, INK, true)
		_text(_reward(entry), 718, y, 177, 22, ink)
		_text("已获得" if reached else ("下一站" if next else "未到达"), 911, y, 102, 20, ink)
		_text(_learning(entry.level), 431, y + 32, 568, 18, MUTED)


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
		_text("下一站    Lv.%d    %s     %s" % [entry.level, entry.name, _reward(entry)], 382, 784, 624, 24, RED, true)
		var left: int = _growth.need - _growth.current
		var detail: String = "再获 %d EXP 即可升级并达成里程碑" % left
		if _growth.milestone_exp != left:
			detail = "距里程碑 %d EXP    ·    距升级 %d EXP" % [_growth.milestone_exp, left]
		_text(detail, 383, 822, 620, 20, MUTED)
