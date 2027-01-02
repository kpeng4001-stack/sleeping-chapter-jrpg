class_name PartyPanel
extends HBoxContainer

const SIGILS: Texture2D = preload("res://assets/sprites/ui/atlas_gear.svg")
const SLOTS: Array[String] = [GameConstants.SLOT_WEAPON, GameConstants.SLOT_ACCESSORY, GameConstants.SLOT_ACCESSORY, GameConstants.SLOT_ACCESSORY, GameConstants.SLOT_RESONANCE, GameConstants.SLOT_KEEPSAKE]
const DUAL_SLOTS: Array[String] = [GameConstants.SLOT_WEAPON, GameConstants.SLOT_ACCESSORY, GameConstants.SLOT_ACCESSORY, GameConstants.SLOT_ACCESSORY, GameConstants.SLOT_RESONANCE, GameConstants.SLOT_RESONANCE, GameConstants.SLOT_KEEPSAKE]
const STATS := {"atk": "攻", "def": "防", "spd": "速"}
const LABELS: Array[String] = ["主武器", "饰品 Ⅰ", "饰品 Ⅱ", "饰品 Ⅲ", "共鸣印", "信物"]
const DUAL_LABELS: Array[String] = ["主武器", "饰品 Ⅰ", "饰品 Ⅱ", "饰品 Ⅲ", "共鸣印 Ⅰ", "共鸣印 Ⅱ", "信物"]

@onready var _tree: StudyTree = $Build/Column/Tree
@onready var _profile: VBoxContainer = $Profile/Column
@onready var _column: VBoxContainer = $Build/Column
@onready var _rows: VBoxContainer = $Build/Column/Scroll/Rows
@onready var _empty: RichTextLabel = $Build/Column/Empty
@onready var _accept: Button = $Build/Column/Actions/Accept
@onready var _other: Button = $Build/Column/Actions/Other
@onready var _wear: Button = $Build/Column/Actions/Wear
@onready var _reset: Button = $Build/Column/Actions/Reset

@onready var _combat_rule := ColorRect.new()
@onready var _combat_grid := GridContainer.new()
var _study: bool = false
var _page: int = 0
@onready var _turn: Button = Button.new()
var _roster_btn: Button
var _member: int = 0
var _cursor: int = 0
var _ids: Array = []
var _picking: int = -1
var _confirm: bool = false
var _commands := MenuCommands.new(GameConstants.UIMode.JOURNAL)


func _ready() -> void:
	$Profile/Column/Level/Book.texture = get_theme_icon(&"exp", &"Reward")
	_combat_rule.custom_minimum_size = Vector2(0, 2)
	_combat_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_rule.color = Color(0.55, 0.28, 0.12, 0.32)
	_profile.add_child(_combat_rule)
	_combat_grid.columns = 3
	_combat_grid.add_theme_constant_override("v_separation", 2)
	_profile.add_child(_combat_grid)
	for key: String in GameConstants.COMBAT_STATS:
		var label := Label.new()
		label.name = key
		label.theme_type_variation = &"InkNote"
		label.add_theme_font_size_override("font_size", 16)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_combat_grid.add_child(label)
	_turn.focus_mode = Control.FOCUS_NONE
	_commands.bind_button(_turn, _turn_page)
	_reset.get_parent().add_child(_turn)
	_turn.text = "翻页 M"
	_roster_btn = Button.new()
	_roster_btn.focus_mode = Control.FOCUS_NONE
	_roster_btn.visible = false
	_commands.bind_button(_roster_btn, _toggle_roster)
	_reset.get_parent().add_child(_roster_btn)
	_reset.get_parent().move_child(_reset, -1)
	_commands.bind_button($Build/Column/Actions/Cancel, _cancel_refund)
	visibility_changed.connect(_cancel_refund)
	_rows.sort_children.connect(_scroll_to)
	_column.get_node("Scroll").resized.connect(_scroll_to, CONNECT_DEFERRED)
	_tree.picked.connect(func(id: String) -> void: _select(_ids.find(id)))
	_commands.bind_button(_accept, _act.bind(1))
	_commands.bind_button(_other, _act.bind(-1))
	_commands.bind_button(_wear, _act.bind(0))
	_commands.bind_button(_reset, _refund)


func cancel_press() -> void:
	_commands.invalidate()


func _roster() -> Array[String]:
	return GameState.recruited_ids if not GameState.recruited_ids.is_empty() else GameState.party_ids


func _toggle_roster() -> void:
	if _roster_btn == null or not _roster_btn.visible or _roster_btn.disabled:
		return
	var roster: Array[String] = _roster()
	if _member < 0 or _member >= roster.size():
		return
	if GameState.toggle_active_member(roster[_member]):
		render(_study)


func _study_pages(hero: Dictionary) -> int:
	if hero.has("advanced"):
		return 3
	return 2 if hero.has("ex_skills") else 1


func _turn_page(step: int = 1) -> void:
	if not _turn.visible:
		return
	var hero: Dictionary = DataManager.get_character(_roster()[_member])
	_page = posmod(_page + step, _study_pages(hero))
	_cursor = 0
	render(true)


func handle_input(event: InputEvent) -> void:
	var axis: Vector2 = Vector2.ZERO
	if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
		axis = Vector2.LEFT
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
		axis = Vector2.RIGHT
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		axis = Vector2.DOWN
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		axis = Vector2.UP
	if _study and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_turn_page(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif _study and _reset.visible and event.is_action_pressed(GameConstants.ACTION_RESET_STUDY):
		_refund()
	elif _study and event.is_action_pressed(GameConstants.ACTION_TOWN_GUIDE):
		_turn_page()
	elif not _study and event.is_action_pressed(GameConstants.ACTION_TOWN_GUIDE):
		_toggle_roster()
	elif axis != Vector2.ZERO:
		if _study:
			_select(_ids.find(_tree.neighbor(axis)))
		elif axis.x:
			_choose(_member + int(axis.x))
		else:
			_select(_cursor + int(axis.y))
	elif _study and event.is_action_pressed(GameConstants.ACTION_BOOST_INC):
		_choose(_member + 1)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_act(1)
	elif event.is_action_pressed(GameConstants.ACTION_BOOST_DEC):
		_act(-1)
	elif event.is_action_pressed(GameConstants.ACTION_OPEN_SKIT):
		_act(0)


func back() -> bool:
	if _confirm:
		_cancel_refund()
		return true
	if _study or _picking < 0:
		return false
	_cursor = _picking
	_picking = -1
	render(false)
	return true


func _choose(index: int) -> void:
	var roster: Array[String] = _roster()
	var next: int = wrapi(index, 0, roster.size())
	if next == _member:
		return
	_picking = -1
	var previous: int = _member
	_member = next
	_cursor = 0
	render(_study)
	AtlasMotion.on(_profile.get_node("Members").get_child(_member)).play(AtlasMotion.Cue.FOCUS, _member < previous)


func _select(index: int) -> void:
	if _ids.is_empty():
		return
	var next: int = wrapi(index, 0, _ids.size())
	if _cursor == next:
		return
	var previous: int = _cursor
	_cursor = next
	var actor: String = _roster()[_member]
	if _study:
		_cancel_refund()
		_show_study(DataManager.get_character(actor), GameState.progression(actor), GameState.study_plan(actor))
		_show_actions()
		_tree.accent(AtlasMotion.Cue.POINT)
		return
	var old: Button = _rows.get_child(previous) as Button
	var current: Button = _rows.get_child(_cursor) as Button
	old.theme_type_variation = &"InventoryRow"
	current.theme_type_variation = &"IconChosen"
	AtlasMotion.focus(old, current)
	_scroll_to()
	if _picking < 0:
		_describe_slot(actor)
	else:
		_describe_pick(actor)
	_show_actions()


func _hover_row(event: InputEvent, index: int) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_select(index)


func _slot_icon(row: int) -> Texture2D:
	var slots: Array[String] = active_slots()
	var slot: String = slots[row]
	if slot == GameConstants.SLOT_WEAPON:
		var weapon: String = DataManager.get_character(_roster()[_member]).weapon_type
		if has_theme_icon(weapon, &"Combat"):
			return get_theme_icon(weapon, &"Combat")
	var sigil: int = 3 if slot == GameConstants.SLOT_RESONANCE else (2 if slot_index(row) == 1 else 1)
	var icon := AtlasTexture.new()
	icon.atlas = SIGILS
	icon.region = Rect2(sigil * 44, 0, 44, 44)
	return icon


func _button(parent: Control, label: String, selected: bool, action: Callable, gear: String = "", note: String = "") -> void:
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slots: Array[String] = active_slots()
	if parent == _rows:
		button.gui_input.connect(_hover_row.bind(_rows.get_child_count()))
		button.custom_minimum_size.y = 44 if _picking >= 0 and slots[_picking] == GameConstants.SLOT_KEEPSAKE else (44 if slots.size() > 6 else 50)
		button.expand_icon = true
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("icon_max_width", 42 if _picking < 0 else 44)
		button.add_theme_constant_override("h_separation", 22)
		button.add_theme_font_size_override("font_size", 21)
		if gear and has_theme_icon(gear, &"Item"):
			button.icon = get_theme_icon(gear, &"Item")
		elif slots[_rows.get_child_count() if _picking < 0 else _picking] == GameConstants.SLOT_KEEPSAKE:
			var id: String = _ids[_rows.get_child_count()] if _picking >= 0 else gear
			var token: Dictionary = DataManager.characters[_roster()[_member]].keepsakes.get(id, {})
			button.icon = get_theme_icon(token.get("element", "empty"), &"Element")
		elif _picking < 0 or gear:
			button.icon = _slot_icon(_rows.get_child_count() if _picking < 0 else _picking)
		button.theme_type_variation = &"IconChosen" if selected else &"InventoryRow"
	else:
		button.theme_type_variation = &"OrderChosen" if selected else &"ParchmentAction"
		if selected:
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not selected and _study:
			button.tooltip_text = "切换角色  [E]"
	button.pressed.connect(action)
	parent.add_child(button)
	button.text = label
	if note:
		var tag := Label.new()
		button.accessibility_name = label + "　" + note
		tag.name = "Note"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.theme_type_variation = &"TurnLabel"
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 18)
		button.add_child(tag)
		tag.text = note
		tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tag.offset_right = -button.get_theme_stylebox("normal").get_margin(SIDE_RIGHT)
	if gear:
		frame_item(button, gear)


func _scroll_to() -> void:
	if _rows.is_visible_in_tree() and _cursor >= 0 and _cursor < _rows.get_child_count():
		_column.get_node("Scroll").ensure_control_visible(_rows.get_child(_cursor))


func render(study: bool) -> void:
	_cancel_refund()
	var roster: Array[String] = _roster()
	_member = mini(_member, roster.size() - 1)
	if study != _study:
		_picking = -1
		_cursor = 0
		_page = 0
	_turn.visible = study
	_tree.visible = study
	$Build/Column/Title/Selected.visible = study
	_column.get_node("Scroll").visible = not study
	_empty.hide()
	_study = study
	var members_box: Control = _profile.get_node("Members")
	if members_box is GridContainer:
		(members_box as GridContainer).columns = 2 if roster.size() <= 4 else (3 if roster.size() <= 9 else 4)
	for group: Node in [members_box, _rows]:
		for child: Node in group.get_children():
			group.remove_child(child)
			child.queue_free()
	var show_badge: bool = roster.size() > GameConstants.MAX_ACTIVE_PARTY
	for i: int in roster.size():
		var member_id: String = roster[i]
		var member_name: String = DataManager.get_character(member_id).name
		if show_badge and member_id in GameState.party_ids:
			member_name = "★" + member_name
		_button(members_box, member_name, i == _member, _choose.bind(i))
		if roster.size() > 6:
			(members_box.get_child(i) as Button).add_theme_font_size_override("font_size", 14)
	var actor: String = roster[_member]
	var hero: Dictionary = DataManager.get_character(actor)
	var growth: Dictionary = GameState.progression(actor)
	var build: Dictionary = GameState.study_plan(actor)
	_show_profile(hero, growth, build)
	_wear.visible = false
	_reset.visible = study and growth.unlocked and not build.ranks.is_empty()
	_other.visible = true
	_accept.visible = true
	if study:
		_show_study(hero, growth, build)
	else:
		_show_gear(hero)
	if _roster_btn != null:
		_roster_btn.visible = not study and _picking < 0 and not _confirm and roster.size() > 2 and actor != GameState.get_leader_id()
		if _roster_btn.visible:
			_roster_btn.text = "移出编队 M" if actor in GameState.party_ids else "编入出战 M"
			_roster_btn.disabled = false
	_show_actions()


func _show_actions() -> void:
	_commands.invalidate()
	if _accept.visible and not _accept.disabled:
		_accept.text += "  Z"
	if _study:
		if _other.visible and not _other.disabled:
			_other.text += " Q"
		if _wear.visible and not _wear.disabled:
			_wear.text += " H"
	var buttons: Array[Button] = [_accept, _other, _wear, _turn, _reset]
	if _roster_btn != null:
		buttons.append(_roster_btn)
	for button: Button in buttons:
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND


static func active_slots() -> Array[String]:
	return DUAL_SLOTS if GameState.dual_resonance_unlocked() else SLOTS


static func active_labels() -> Array[String]:
	return DUAL_LABELS if GameState.dual_resonance_unlocked() else LABELS


static func slot_index(row: int) -> int:
	var slots: Array[String] = active_slots()
	if slots[row] == GameConstants.SLOT_ACCESSORY:
		return row - 1
	if slots[row] == GameConstants.SLOT_RESONANCE:
		return row - 4
	return 0


static func missing_wearer(weapon: String) -> String:
	return "队里还没有能用%s的人" % GameConstants.BATTLE_TAGS[weapon]


func _slot(actor: String, row: int) -> String:
	var slot: String = active_slots()[row]
	var id: String = _equipped_id(actor, row)
	if slot == GameConstants.SLOT_KEEPSAKE:
		return keepsake_label(actor, id) if id else "选择专属信物"
	if id:
		return GameState.item_info(id).name
	return "随身武器" if slot == GameConstants.SLOT_WEAPON else "空"


func _show_profile(hero: Dictionary, growth: Dictionary, build: Dictionary) -> void:
	var stats: Dictionary = GameState.equipped_stats(hero.id)
	var vitals: Dictionary = GameState.vitals.get(hero.id, {})
	_profile.get_node("Portrait").texture = DataManager.get_portrait_texture(hero.portrait)
	var progress: String = "%d / %d" % [growth.current, growth.need] if growth.need else "已满级"
	_profile.get_node("Level/Rank").text = "Lv.%d" % stats.level
	_profile.get_node("Level/Progress").text = "EXP  %s" % progress
	_profile.get_node("Meter").ratio = float(growth.current) / growth.need if growth.need else 1.0
	_profile.get_node("Info").text = "累计经验  %d   技艺点  %d/%d\nHP  %d/%d     SP  %d/%d\n攻 %d    防 %d    速 %d" % [
		growth.exp, build.left, growth.points, vitals.get("hp", stats.max_hp), stats.max_hp,
		vitals.get("sp", stats.max_sp), stats.max_sp, stats.atk, stats.def, stats.spd]
	_combat_rule.visible = not _study
	_combat_grid.visible = not _study
	if not _study:
		_profile.get_node("Gear").text = "力量  %d      敏捷  %d\n体质  %d      智力  %d" % [stats.strength, stats.agility, stats.vitality, stats.intelligence]
		var combat: Dictionary = GameState.combat_stats(hero.id)
		for label: Label in _combat_grid.get_children():
			var key: String = label.name
			label.text = GameConstants.COMBAT_STATS[key] + " " + combat_value(key, combat[key])
		return
	var equipped: PackedStringArray = []
	for id: String in build.active:
		equipped.append(DataManager.get_skill(id).name)
	if hero.has("ex_skills"):
		equipped.append("EX · " + (DataManager.get_skill(build.ex).name if build.ex else "待习得"))
	_profile.get_node("Gear").text = "\n".join(equipped)


func _equipped_id(actor: String, index: int) -> String:
	return GameState.equipped_item(actor, active_slots()[index], slot_index(index))


static func frame_item(button: Button, id: String, tier: int = -1) -> void:
	var frame: TextureRect = button.get_node_or_null("Quality")
	var item: Dictionary = GameState.item_info(id) if id and button.icon else {}
	var key: String = "tier_%d" % (tier if tier >= 0 else item.get("tier", -1))
	if not item.has("tier") or not button.has_theme_icon(key, &"Quality"):
		if frame:
			frame.hide()
		return
	if not frame:
		frame = TextureRect.new()
		frame.name = "Quality"
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.add_child(frame)
		frame.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		var width: float = button.get_theme_constant("icon_max_width")
		var left: float = button.get_theme_stylebox("normal").get_margin(SIDE_LEFT)
		frame.offset_left = left - 2
		frame.offset_right = left + width + 2
		frame.offset_top = -width * 0.5 - 2
		frame.offset_bottom = width * 0.5 + 2
	frame.texture = button.get_theme_icon(key, &"Quality")
	frame.show()


static func trait_summary(hero: Dictionary, level: int) -> String:
	var trait_text: String = hero.get("trait_text", "暂无特性")
	if hero.get("trait") not in [GameConstants.TRAIT_MARK, GameConstants.TRAIT_EMBERS]:
		return trait_text
	if level >= 25:
		trait_text = "红记  ·  首次击中未知弱点也能标记。" if hero.trait == GameConstants.TRAIT_MARK else "留火  ·  防御或受击积火，最多三层。"
	if level >= 40:
		trait_text += " 五阶时返还 1 SP。"
	if level >= 50:
		trait_text += " 接力返 1 BP。" if hero.trait == GameConstants.TRAIT_MARK else " 用火留一层。"
	return trait_text


static func duration_text(minutes: int) -> String:
	var days: int = minutes / GameConstants.DAY_MINUTES
	var hours: int = minutes % GameConstants.DAY_MINUTES / 60
	var text: String = "%d天" % days if days > 0 else ""
	if hours > 0:
		text += "%d小时" % hours
	if minutes % 60 > 0 or text.is_empty():
		text += "%d分" % (minutes % 60)
	return text


static func bonus_text(stat: String, value: int) -> String:
	var unit: String = "%" if stat in ["crit", "haste"] else ""
	return "%s +%d%s" % [GameConstants.MEAL_STATS[stat], value, unit]


static func meal_text(effect: Dictionary) -> String:
	var bonuses: PackedStringArray = []
	for stat: String in effect.bonuses:
		bonuses.append(bonus_text(stat, effect.bonuses[stat]))
	return "　".join(bonuses) + " · " + duration_text(effect.duration_minutes)


static func recovery_text(item: Dictionary) -> String:
	var meal: bool = item.has("meal_effect")
	var effect: Dictionary = item.meal_effect if meal else item.battle_effect
	var resource: String = "HP" if effect.type == GameConstants.HEAL_HP else "SP"
	if meal:
		return "%s +%d　%s" % [resource, effect.value, meal_text(effect)]
	return "战斗中  ·  一人回复 %d %s" % [effect.value, resource]


static func gear_label(id: String) -> String:
	var item: Dictionary = GameState.item_info(id)
	return "%s·%s" % [item.quality, item.name] if item.has("quality") else item.get("name", id)


static func combat_value(key: String, value: int) -> String:
	return str(value) + ("%" if key in GameConstants.COMBAT_PERCENT else "")


static func specialty(id: String) -> String:
	var extra: Dictionary = DataManager.battle_rules.gear_specialties.get(id, {})
	if extra.is_empty():
		return ""
	return "%s +%s　" % [GameConstants.COMBAT_STATS[extra.stat], combat_value(extra.stat, extra.value)]


static func gear_description(id: String, split_temper: bool = false) -> String:
	var item: Dictionary = GameState.item_info(id)
	var prefix: String = ""
	if item.has("quality"):
		var level: String = " +%d" % item.enhancement if item.enhancement else ""
		prefix = "%s%s   %s +%d　" % [item.quality, level, STATS[item.passive.stat], item.passive.value]
	prefix += specialty(id)
	if item.get("craft", ""):
		prefix = item.craft + " · " + prefix
	if split_temper and item.has("temper"):
		return prefix + item.description.replace(" · ", "\n")
	return prefix + item.description


static func pair_hint(id: String, active: String = "") -> String:
	for weapon: String in DataManager.battle_rules.gear_pairs:
		var bonus: Dictionary = DataManager.battle_rules.gear_pairs[weapon]
		if id != weapon and id != bonus.accessory:
			continue
		var other: String = bonus.accessory if id == weapon else weapon
		var prefix: String = "已搭配" if active == weapon else "搭配"
		return "%s%s，额外%s +%d" % [prefix, DataManager.get_item(other).name, STATS[bonus.stat], bonus.value]
	return ""


static func stat_changes(change: Dictionary) -> String:
	var changes: Array[String] = []
	for stat: String in STATS:
		if change.before[stat] != change.after[stat]:
			changes.append("%s %d→%d" % [STATS[stat], change.before[stat], change.after[stat]])
	return "  ".join(changes) if changes else "攻防速不变"


static func transfer_summary(preview: Dictionary, item_id: String) -> String:
	var lines: Array[String] = []
	for change: Dictionary in [preview, preview.source]:
		var line: String = DataManager.get_character(change.actor).name + "　" + stat_changes(change)
		if change.lost_pair:
			line += "　解除%s搭配" % DataManager.get_item(change.lost_pair).name
		elif change.pair and DataManager.battle_rules.gear_pairs[change.pair].accessory == item_id:
			line += "　搭配" + DataManager.get_item(change.pair).name
		lines.append(line)
	return "\n".join(lines)


func _show_gear(hero: Dictionary) -> void:
	_column.get_node("Trait").hide()
	_other.disabled = false
	_accept.disabled = false
	if _picking >= 0:
		_show_candidates(hero)
		return
	_column.get_node("Title").text = "随身装备"
	var labels: Array[String] = active_labels()
	var slots: Array[String] = active_slots()
	_ids = labels.duplicate()
	_cursor = clampi(_cursor, 0, slots.size() - 1)
	for i: int in slots.size():
		var item: String = _slot(hero.id, i)
		_button(_rows, item, i == _cursor, _select.bind(i), _equipped_id(hero.id, i), labels[i])
	_describe_slot(hero.id)


static func keepsake_label(actor: String, id: String) -> String:
	var token: Dictionary = DataManager.characters[actor].keepsakes[id]
	return "%s · %s" % [GameConstants.BATTLE_TAGS[token.element], token.name]


func _describe_keepsake(actor: String, id: String) -> String:
	if not id:
		return "每件信物都有一项战斗特性。\n普攻附加对应元素，招式保留原属性。"
	var token: Dictionary = DataManager.characters[actor].keepsakes[id]
	var effect: Dictionary = DataManager.battle_rules.keepsake_traits[token.trait]
	var element: String = GameConstants.BATTLE_TAGS[token.element]
	var resistance: int = roundi(DataManager.battle_rules.keepsake_resistance * 100)
	return "%s  ·  %s\n普攻附加%s属性，受到的%s属性伤害降低 %d%%。" % [effect.name, effect.description, element, element, resistance]


func _slot_hint(actor: String, row: int) -> String:
	var slot: String = active_slots()[row]
	if slot == GameConstants.SLOT_WEAPON:
		var hero: Dictionary = DataManager.get_character(actor)
		return "%s惯用%s。红砧铁匠铺能预览换装后的属性。" % [hero.name, GameConstants.BATTLE_TAGS[hero.weapon_type]]
	if slot == GameConstants.SLOT_ACCESSORY:
		return "每人能戴三件饰品。红砧铁匠铺有腕扣，蓝线裁缝铺有护带。"
	return "拿到风信印后，选一人佩戴，就能在战斗中触发共鸣。"


func _describe_slot(actor: String) -> void:
	var current: String = _equipped_id(actor, _cursor)
	var item: Dictionary = GameState.item_info(current)
	_wear.visible = item.has("temper")
	_wear.disabled = false
	if _wear.visible:
		_wear.text = "换" + item.other_path + " H"
	_accept.text = "更换" if current else "选择装备"
	_other.visible = not current.is_empty()
	_other.text = "卸下  Q"
	var text: Label = _column.get_node("Text")
	if active_slots()[_cursor] == GameConstants.SLOT_KEEPSAKE:
		text.text = _describe_keepsake(actor, current)
		return
	if not current:
		text.text = _slot_hint(actor, _cursor)
		return
	text.text = gear_description(current)
	if item.has("awakening") and item.weapon_ex:
		text.text += "\nEX · " + (item.awakening.description if item.has("temper") else item.trial_hint)
	if item.has("temper") and GameState.progression(actor).stats.level >= 20:
		text.text += "\n精锻 · " + ("开场获得无名小径" if item.passive.weapon_type == "bow" else "开场获得 1 层留火")
	var hint: String = pair_hint(current, GameState.equipment_preview(actor, current, slot_index(_cursor)).pair)
	if hint:
		text.text += "\n" + hint


func _matches_worn(actor: String, id: String) -> bool:
	var pairs: Dictionary = DataManager.battle_rules.gear_pairs
	if pairs.has(id):
		return GameState.equipped.get(pairs[id].accessory) == actor
	var weapon: String = GameState.equipped_item(actor, GameConstants.SLOT_WEAPON)
	return pairs.get(weapon, {}).get("accessory") == id


func _show_candidates(hero: Dictionary) -> void:
	var current: String = _equipped_id(hero.id, _picking)
	var slots: Array[String] = active_slots()
	var labels: Array[String] = active_labels()
	_column.get_node("Title").text = "%s    /    现用  %s" % [labels[_picking], _slot(hero.id, _picking)]
	_ids = []
	if slots[_picking] == GameConstants.SLOT_KEEPSAKE:
		if not current:
			_column.get_node("Title").text = hero.name + "的专属信物"
		for id: String in hero.keepsakes:
			if id == current:
				continue
			var token: Dictionary = hero.keepsakes[id]
			var trait_name: String = DataManager.battle_rules.keepsake_traits[token.trait].name
			var index: int = _ids.size()
			_ids.append(id)
			_button(_rows, keepsake_label(hero.id, id), index == _cursor, _select.bind(index), "", trait_name)
		_other.text = "返回  X"
		_describe_pick(hero.id)
		return
	var remaining: Array[String] = []
	for id: String in GameState.inventory:
		var item: Dictionary = DataManager.items[id]
		var passive: Dictionary = item.get("passive", {})
		if passive.get("slot") != slots[_picking] or id == current:
			continue
		if passive.slot == GameConstants.SLOT_WEAPON and passive.weapon_type != hero.weapon_type:
			continue
		if not GameState.equipped.has(id) and _matches_worn(hero.id, id):
			_ids.append(id)
		else:
			remaining.append(id)
	var matched: int = _ids.size()
	_ids.append_array(remaining)
	for i: int in _ids.size():
		var id: String = _ids[i]
		var wearer_id: String = GameState.equipped.get(id, "")
		var status: String = "行囊" if wearer_id.is_empty() else DataManager.get_character(wearer_id).name
		if i < matched:
			status = "可搭配"
		if wearer_id and slots[_picking] in [GameConstants.SLOT_ACCESSORY, GameConstants.SLOT_RESONANCE]:
			status += " " + GameConstants.ACCESSORY_NUMERALS[GameState.accessory_index(id)]
		_button(_rows, gear_label(id), i == _cursor, _select.bind(i), id, status)
	_other.text = "返回  X"
	_accept.visible = not _ids.is_empty()
	if _ids.is_empty():
		_column.get_node("Scroll").hide()
		_empty.show()
		_empty.clear()
		_empty.add_image(_slot_icon(_picking), 64, 64)
		var message: String = "没有其他装备可换" if current else "行囊里还没有合适的装备"
		_empty.append_text("\n\n[color=#ffce80][font_size=26]%s[/font_size][/color]" % message)
		_column.get_node("Text").text = _slot_hint(hero.id, _picking)
		return
	_describe_pick(hero.id)


func _combat_changes(change: Dictionary) -> String:
	var changes: PackedStringArray = []
	for key: String in GameConstants.COMBAT_STATS:
		var before: int = change.combat_before[key]
		var after: int = change.combat_after[key]
		if before != after:
			changes.append("%s %s→%s" % [GameConstants.COMBAT_STATS[key], combat_value(key, before), combat_value(key, after)])
	return DataManager.get_character(change.actor).name + "　" + ("　".join(changes) if changes else "战斗特长不变")


func _describe_pick(actor: String) -> void:
	var pick: String = _ids[_cursor]
	if active_slots()[_picking] == GameConstants.SLOT_KEEPSAKE:
		_accept.text = "装备信物"
		_column.get_node("Text").text = _describe_keepsake(actor, pick)
		return
	_accept.text = "移至此栏" if GameState.equipped.has(pick) else "装备"
	var preview: Dictionary = GameState.equipment_preview(actor, pick, slot_index(_picking))
	var text: Label = _column.get_node("Text")
	var summary: Label = _column.get_node("Trait")
	summary.show()
	summary.text = _combat_changes(preview)
	if not preview.source.is_empty():
		summary.text += "\n" + _combat_changes(preview.source)
	text.text = gear_description(pick, true)
	if not preview.source.is_empty():
		text.text += "\n" + transfer_summary(preview, pick)
		return
	var hint: String = pair_hint(pick)
	if preview.lost_pair:
		var lost: String = "解除%s搭配" % DataManager.get_item(preview.lost_pair).name
		hint = lost + "　" + hint if preview.pair else lost
	if hint:
		text.text += "\n" + hint
	text.text += "\n" + stat_changes(preview)


func _gear_action(delta: int) -> void:
	var actor: String = _roster()[_member]
	var slots: Array[String] = active_slots()
	if _picking < 0:
		if delta == 0:
			if GameState.switch_temper(_equipped_id(actor, _cursor)):
				AtlasMotion.on(_rows.get_child(_cursor) as Button).play(AtlasMotion.Cue.EQUIP)
		elif delta < 0:
			var removed: bool = GameState.set_keepsake(actor, "") if slots[_cursor] == GameConstants.SLOT_KEEPSAKE else GameState.equip(_equipped_id(actor, _cursor), "")
			if removed:
				AtlasMotion.on(_rows.get_child(_cursor) as Button).play(AtlasMotion.Cue.REMOVE)
		else:
			_picking = _cursor
			_cursor = 0
			render(false)
	elif delta < 0:
		back()
	else:
		var id: String = _ids[_cursor]
		_cursor = _picking
		_picking = -1
		var applied: bool = GameState.set_keepsake(actor, id) if slots[_cursor] == GameConstants.SLOT_KEEPSAKE else GameState.equip(id, actor, slot_index(_cursor))
		if applied:
			AtlasMotion.on(_rows.get_child(_cursor) as Button).play(AtlasMotion.Cue.EQUIP)
		else:
			render(false)


func _course_name(hero: Dictionary, id: String) -> String:
	return hero.talents[id].name if hero.talents.has(id) else DataManager.get_skill(id).name


func _show_study(hero: Dictionary, growth: Dictionary, build: Dictionary) -> void:
	var rules: Dictionary = DataManager.battle_rules.growth
	_ids = []
	var pages: int = _study_pages(hero)
	_turn.visible = pages > 1
	if _page >= pages:
		_page = 0
	if _page == 0:
		for branch: Array in hero.get("study_paths", []):
			for key: String in branch:
				if key not in _ids:
					_ids.append(key)
	elif _page == 1 and hero.has("advanced"):
		_ids = hero.advanced.duplicate()
	else:
		_ids = hero.ex_skills.duplicate()
		for key: String in hero.talents:
			if hero.talents[key].has("learn_level"):
				_ids.append(key)
	if _ids.is_empty():
		return
	_cursor = clampi(_cursor, 0, _ids.size() - 1)
	var tab: String = "基础" if _page == 0 else ("进阶" if _page == 1 and hero.has("advanced") else ("EX 与被动" if hero.has("advanced") else "EX 绝技"))
	_column.get_node("Title").text = tab
	$Build/Column/Title/Selected.text = _course_name(hero, _ids[_cursor])
	_tree.present(hero, build, _ids[_cursor], growth, _ids if _page else [])
	var id: String = _ids[_cursor]
	var skill: Dictionary = DataManager.get_skill(id)
	var trait_label: Label = _column.get_node("Trait")
	trait_label.show()
	var hint: String = ""
	if _page:
		hint = hero.quest_title + " · " + growth.objective.get("goal", "已完成") if hero.has("quest_title") else "旅团绝技 · 随入队章节解锁"
	var trait_text: String = trait_summary(hero, growth.stats.level)
	trait_label.text = (hint if _page else trait_text) if growth.unlocked else "拿到青风之印，就能研习招式、接取 EX 任务。"
	_accept.visible = growth.unlocked
	_other.visible = growth.unlocked
	_wear.visible = growth.unlocked
	if id in hero.get("ex_skills", []):
		_other.hide()
		_wear.hide()
		_accept.disabled = id not in build.available or id == build.ex
		_accept.text = "已装备" if id == build.ex else ("装备 EX" if id in build.available else "先完成章节")
		var awaken: String = "找出三种弱点，额外削盾" if hero.get("trait") == GameConstants.TRAIT_MARK else ("代挡两次，全队获得护盾" if hero.get("trait") == GameConstants.TRAIT_EMBERS else "满 3 BP 即可施展")
		_column.get_node("Text").text = "%s\n3 BP　%d SP　每战一次\n%s" % [skill.description, skill.sp_cost, ("觉醒　" + awaken) if hero.has("ex_quest") else awaken]
		return
	var rank: int = build.ranks.get(id, int(id in hero.skills))
	var talent: Dictionary = hero.talents.get(id, {})
	var next: int = mini(rank + 1, rules.rank_levels.size() if talent.is_empty() else talent["values"].size())
	var cost: int = HeroGrowth.cost(hero, skill, next, rules) - HeroGrowth.cost(hero, skill, rank, rules)
	var level: int = maxi(int(skill.get("learn_level", talent.get("learn_level", 1))), int(rules.rank_levels[next - 1]))
	_accept.disabled = not growth.unlocked or rank == next or cost > build.left or level > growth.stats.level
	_accept.text = "已满阶" if rank == next else ("学习" if rank == 0 else "升阶") + " %d点" % cost
	if level > growth.stats.level:
		_accept.text = "需 Lv.%d" % level
	elif cost > build.left:
		_accept.text = "还差 %d 点" % (cost - build.left)
	if skill.has("unlock_flag") and skill.unlock_flag not in growth.completed:
		_accept.disabled = true
		_accept.text = "先完成任务"
	_other.text = "退一阶"
	_other.disabled = rank <= int(id in hero.skills)
	_wear.text = "卸下" if id in build.worn else "装上"
	_wear.disabled = rank == 0 or (id not in build.worn and build.worn.size() >= int(rules.passive_slots))
	if not skill.is_empty():
		_wear.text = "卸下" if id in build.active else "装上"
		_wear.disabled = rank == 0 or (build.active.size() == 1 if id in build.active else build.active.size() >= rules.active_slots)
	var parent: String = HeroGrowth.prerequisite(hero, id)
	if parent and parent not in hero.skills and not build.ranks.has(parent):
		_accept.disabled = true
		_accept.text = "先学" + _course_name(hero, parent)
	if rank == 1 and id not in hero.skills:
		for child: String in build.ranks:
			if HeroGrowth.prerequisite(hero, child) == id:
				_other.disabled = true
				_other.text = "先退" + _course_name(hero, child)
	var preview: String = "下一阶" if rank > 0 and next > rank else ("习得后" if rank == 0 else "当前")
	if skill.is_empty():
		var passive: Dictionary = hero.talents[id]
		_column.get_node("Text").text = preview + "    " + passive.description % passive["values"][next - 1]
	else:
		var effect: Dictionary = HeroGrowth.upgraded(skill, next, rules)
		var power: String = "威力 ×%.3f" % effect.power if effect.hits else ""
		if effect.has("heal_hp"):
			power = "回复 %d HP" % (floori(effect.heal_hp) + int(GameState.combat_stats(hero.id).healing))
		if next >= 3:
			power += " · 末击克制 +10%" if effect.hits else " · 附疗 8"
		if rank == 5:
			_accept.disabled = false
			_accept.text = "换专精"
			var names: Array = ["破甲", "追猎"] if effect.hits else ["护盾", "回神"]
			power = names[int(id in build.alternate)] + " · " + (("破防追加一段" if effect.hits else "回复 2 SP") if id in build.alternate else ("弱点多削一盾" if effect.hits else "获得 15 护盾"))
		_column.get_node("Text").text = "%s\n%s    %d SP    %s" % [skill.description, preview, effect.sp_cost, power]


func _act(delta: int) -> void:
	if _confirm:
		_cancel_refund()
		return
	var button: Button = _accept if delta > 0 else (_other if delta < 0 else _wear)
	if not button.visible or button.disabled:
		return
	if not _study:
		_gear_action(delta)
		return
	var id: String = _ids[_cursor]
	var actor: String = _roster()[_member]
	var hero: Dictionary = DataManager.get_character(actor)
	var build: Dictionary = GameState.study_plan(actor)
	if id in hero.get("ex_skills", []):
		if GameState.set_study(actor, build.ranks, build.worn, {"ex": id}):
			_tree.accent(AtlasMotion.Cue.EQUIP)
		return
	if (delta == 0 and id not in hero.talents) or (delta > 0 and build.ranks.get(id) == 5):
		var key: String = "active" if delta == 0 else "alternate"
		var picks: Array = build[key]
		if id in picks:
			picks.erase(id)
		else:
			picks.append(id)
		if GameState.set_study(actor, build.ranks, build.worn, {key: picks}):
			_tree.accent(AtlasMotion.Cue.EQUIP)
		return
	var base: int = int(id in hero.skills)
	var rank: int = int(build.ranks.get(id, base)) + delta
	if delta == 0:
		if id in build.worn:
			build.worn.erase(id)
		else:
			build.worn.append(id)
	elif rank == base:
		build.ranks.erase(id)
		build.worn.erase(id)
	else:
		build.ranks[id] = rank
		if rank == 1 and hero.get("talents", {}).has(id) and build.worn.size() < DataManager.battle_rules.growth.passive_slots:
			build.worn.append(id)
	if GameState.set_study(actor, build.ranks, build.worn):
		var added: bool = delta > 0 or (delta == 0 and id in build.worn)
		_tree.accent(AtlasMotion.Cue.LEARN if added else AtlasMotion.Cue.REFUND, delta > 0)


func _cancel_refund() -> void:
	if not is_visible_in_tree() and _picking >= 0:
		_cursor = _picking
		_picking = -1
	if _confirm:
		_confirm = false
		$Build/Column/Actions/Cancel.hide()
		_accept.show()
		_turn.show()
		var actor: String = _roster()[_member]
		_show_study(DataManager.get_character(actor), GameState.progression(actor), GameState.study_plan(actor))
		_show_actions()
	_reset.text = "重置 R"
	_reset.theme_type_variation = &""


func _refund() -> void:
	_commands.invalidate()
	var actor: String = _roster()[_member]
	if _confirm:
		if GameState.set_study(actor, {}, [], {"active": DataManager.get_character(actor).skills}):
			_tree.accent(AtlasMotion.Cue.REFUND)
	else:
		_confirm = true
		for button: Button in [_accept, _other, _wear, _turn]:
			button.hide()
		if _roster_btn != null:
			_roster_btn.hide()
		$Build/Column/Actions/Cancel.show()
		_reset.text = "重置%s的技艺点  R" % DataManager.get_character(actor).name
		_reset.theme_type_variation = &"PrimaryAction"
