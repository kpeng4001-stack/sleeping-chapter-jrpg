class_name PartyPanel
extends HBoxContainer

const SIGILS: Texture2D = preload("res://assets/sprites/ui/atlas_gear.svg")
const SLOTS: Array[String] = [GameConstants.SLOT_WEAPON, GameConstants.SLOT_ACCESSORY, GameConstants.SLOT_ACCESSORY, GameConstants.SLOT_RESONANCE]
const STATS := {"atk": "攻", "def": "防", "spd": "速"}
const LABELS: Array[String] = ["主武器", "饰品 Ⅰ", "饰品 Ⅱ", "共鸣印"]

@onready var _tree: StudyTree = $Build/Column/Tree
@onready var _profile: VBoxContainer = $Profile/Column
@onready var _column: VBoxContainer = $Build/Column
@onready var _rows: VBoxContainer = $Build/Column/Scroll/Rows
@onready var _accept: Button = $Build/Column/Actions/Accept
@onready var _other: Button = $Build/Column/Actions/Other
@onready var _wear: Button = $Build/Column/Actions/Wear
@onready var _reset: Button = $Build/Column/Actions/Reset

var _study: bool = false
var _page: int = 0
var _turn: Button = Button.new()
var _member: int = 0
var _cursor: int = 0
var _ids: Array = []
var _picking: int = -1
var _confirm: bool = false


func _ready() -> void:
	$Profile/Column/Level/Book.texture = get_theme_icon(&"exp", &"Reward")
	_turn.text = "翻页 M"
	_turn.focus_mode = Control.FOCUS_NONE
	_turn.pressed.connect(_turn_page)
	_reset.get_parent().add_child(_turn)
	visibility_changed.connect(_cancel_refund)
	_tree.picked.connect(func(id: String) -> void: _select(_ids.find(id)))
	_accept.pressed.connect(_act.bind(1))
	_other.pressed.connect(_act.bind(-1))
	_wear.pressed.connect(_act.bind(0))
	_reset.pressed.connect(_refund)


func _turn_page() -> void:
	_page = (_page + 1) % 3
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
	if _study and event.is_action_pressed(GameConstants.ACTION_TOWN_GUIDE):
		_turn_page()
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
	if _study or _picking < 0:
		return false
	_cursor = _picking
	_picking = -1
	render(false)
	return true


func _choose(index: int) -> void:
	_picking = -1
	var previous: int = _member
	_member = wrapi(index, 0, GameState.party_ids.size())
	_cursor = 0
	render(_study)
	if previous != _member:
		AtlasMotion.on(_profile.get_node("Members").get_child(_member)).play(AtlasMotion.Cue.FOCUS, _member < previous)


func _select(index: int) -> void:
	if _ids.is_empty():
		return
	var next: int = wrapi(index, 0, _ids.size())
	if _cursor == next:
		return
	var previous: int = _cursor
	_cursor = next
	var actor: String = GameState.party_ids[_member]
	if _study:
		_cancel_refund()
		_show_study(DataManager.get_character(actor), GameState.progression(actor), GameState.study_plan(actor))
		_tree.accent(AtlasMotion.Cue.POINT)
		return
	var old: Button = _rows.get_child(previous) as Button
	var current: Button = _rows.get_child(_cursor) as Button
	old.theme_type_variation = &"GearEntry"
	current.theme_type_variation = &"IconChosen"
	AtlasMotion.focus(old, current)
	_scroll_to()
	if _picking < 0:
		_describe_slot(actor)
	else:
		_describe_pick(actor)


func _hover_row(event: InputEvent, index: int) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_select(index)


func _button(parent: Control, label: String, selected: bool, action: Callable, gear: String = "") -> void:
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text = label
	if parent == _rows:
		button.gui_input.connect(_hover_row.bind(_rows.get_child_count()))
		button.custom_minimum_size.y = 72 if _picking < 0 else 60
		button.expand_icon = true
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("icon_max_width", 60 if _picking < 0 else 50)
		button.add_theme_constant_override("h_separation", 42)
		button.add_theme_font_size_override("font_size", 21)
		if gear and has_theme_icon(gear, &"Item"):
			button.icon = get_theme_icon(gear, &"Item")
		elif _picking < 0 or gear:
			var icon: AtlasTexture = AtlasTexture.new()
			icon.atlas = SIGILS
			icon.region = Rect2((_rows.get_child_count() if _picking < 0 else _picking) * 44, 0, 44, 44)
			button.icon = icon
		button.theme_type_variation = &"IconChosen" if selected else &"GearEntry"
	else:
		button.theme_type_variation = &"OrderChosen" if selected else &"Order"
	button.pressed.connect(action)
	parent.add_child(button)
	if gear:
		frame_item(button, gear)
	if selected and parent == _rows:
		_scroll_to.call_deferred()


func _scroll_to() -> void:
	if _rows.is_visible_in_tree() and _cursor >= 0 and _cursor < _rows.get_child_count():
		_column.get_node("Scroll").ensure_control_visible(_rows.get_child(_cursor))


func render(study: bool) -> void:
	_confirm = false
	_member = mini(_member, GameState.party_ids.size() - 1)
	if study != _study:
		_picking = -1
		_cursor = 0
		_page = 0
	_turn.visible = study
	_tree.visible = study
	_column.get_node("Scroll").visible = not study
	_study = study
	for group: Node in [_profile.get_node("Members"), _rows]:
		for child: Node in group.get_children():
			group.remove_child(child)
			child.queue_free()
	for i: int in GameState.party_ids.size():
		_button(_profile.get_node("Members"), DataManager.get_character(GameState.party_ids[i]).name, i == _member, _choose.bind(i))
	var actor: String = GameState.party_ids[_member]
	var hero: Dictionary = DataManager.get_character(actor)
	var growth: Dictionary = GameState.progression(actor)
	var build: Dictionary = GameState.study_plan(actor)
	_show_profile(hero, growth, build)
	_column.get_node("Help").text = "Z 研习    Q 退点    H 装卸    E 换人" if study else "← → 换人    Z 确认"
	_wear.visible = false
	_reset.visible = study and not build.ranks.is_empty()
	_reset.text = "重置"
	_other.visible = true
	_accept.visible = true
	if study:
		_show_study(hero, growth, build)
	else:
		_show_gear(hero, growth)


func _slot(actor: String, slot: String, second: bool = false) -> String:
	var id: String = GameState.equipped_item(actor, slot, second)
	if id:
		return GameState.item_info(id).name
	return "随身武器" if slot == GameConstants.SLOT_WEAPON else "空"


func _show_profile(hero: Dictionary, growth: Dictionary, build: Dictionary) -> void:
	var stats: Dictionary = GameState.equipped_stats(hero.id)
	var vitals: Dictionary = GameState.vitals.get(hero.id, {})
	_profile.get_node("Portrait").texture = load(hero.portrait)
	var progress: String = "%d / %d" % [growth.current, growth.need] if growth.need else "已满级"
	_profile.get_node("Level/Rank").text = "Lv.%d" % stats.level
	_profile.get_node("Level/Progress").text = "EXP  %s" % progress
	_profile.get_node("Meter").ratio = float(growth.current) / growth.need if growth.need else 1.0
	_profile.get_node("Info").text = "累计经验  %d   技艺点  %d/%d\nHP  %d/%d     SP  %d/%d\n攻 %d    防 %d    速 %d" % [
		growth.exp, build.left, growth.points, vitals.get("hp", stats.max_hp), stats.max_hp,
		vitals.get("sp", stats.max_sp), stats.max_sp, stats.atk, stats.def, stats.spd]
	if not _study:
		_profile.get_node("Gear").text = "%s\n%s\n\n%s" % [hero.title, hero.role, hero.region_name]
		return
	var equipped: PackedStringArray = []
	for id: String in build.active:
		equipped.append(DataManager.get_skill(id).name)
	equipped.append("EX · " + (DataManager.get_skill(build.ex).name if build.ex else "待习得"))
	_profile.get_node("Gear").text = "\n".join(equipped)


func _equipped_id(actor: String, index: int) -> String:
	return GameState.equipped_item(actor, SLOTS[index], index == 2)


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
	if not hero.has("trait"):
		return trait_text
	if level >= 25:
		trait_text = "红记  ·  首次击中未知弱点也能标记。" if hero.trait == GameConstants.TRAIT_MARK else "留火  ·  防御或受击积火，最多三层。"
	if level >= 40:
		trait_text += " 五阶返 1 SP。"
	if level >= 50:
		trait_text += " 接力返 1 BP。" if hero.trait == GameConstants.TRAIT_MARK else " 用火留一层。"
	return trait_text


static func gear_label(id: String) -> String:
	var item: Dictionary = GameState.item_info(id)
	return "%s·%s" % [item.quality, item.name] if item.has("quality") else item.get("name", id)


static func gear_description(id: String) -> String:
	var item: Dictionary = GameState.item_info(id)
	var prefix: String = ""
	if item.has("quality"):
		var level: String = " +%d" % item.enhancement if item.enhancement else ""
		prefix = "%s%s   %s +%d　" % [item.quality, level, STATS[item.passive.stat], item.passive.value]
	if item.get("craft", ""):
		prefix = item.craft + " · " + prefix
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


func _show_gear(hero: Dictionary, growth: Dictionary) -> void:
	var summary: Label = _column.get_node("Trait")
	summary.show()
	summary.text = "战斗 %d EXP    任务 %d EXP" % [growth.battle_exp, growth.quest_exp]
	if growth.need > 0:
		var gains: Dictionary = growth.next_gains
		summary.text += "    距升级 %d EXP" % (growth.need - growth.current)
		summary.text += "\n下一级    HP +%d   SP +%d   攻 +%d   防 +%d   速 +%d" % [
			gains.max_hp, gains.max_sp, gains.atk, gains.def, gains.spd]
	else:
		summary.text += "    已满级"
	_other.disabled = false
	_accept.disabled = false
	if _picking >= 0:
		_show_candidates(hero)
		return
	_column.get_node("Title").text = "随身装备"
	_ids = LABELS.duplicate()
	_cursor = clampi(_cursor, 0, SLOTS.size() - 1)
	for i: int in SLOTS.size():
		var item: String = _slot(hero.id, SLOTS[i], i == 2)
		_button(_rows, "%s          %s" % [LABELS[i], item], i == _cursor, _select.bind(i), _equipped_id(hero.id, i))
	_describe_slot(hero.id)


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
	if not current:
		text.text = ""
		return
	text.text = gear_description(current)
	if item.has("awakening") and item.weapon_ex:
		text.text += "\nEX · " + (item.awakening.description if item.has("temper") else item.trial_hint)
	if item.has("temper") and GameState.progression(actor).stats.level >= 20:
		text.text += "\n精锻 · " + ("开场获得无名小径" if item.passive.weapon_type == "bow" else "开场获得 1 层留火")
	var hint: String = pair_hint(current, GameState.equipment_preview(actor, current, _cursor == 2).pair)
	if hint:
		text.text += "\n" + hint


func _show_candidates(hero: Dictionary) -> void:
	var current: String = _equipped_id(hero.id, _picking)
	_column.get_node("Title").text = "%s    /    现用  %s" % [LABELS[_picking], _slot(hero.id, SLOTS[_picking], _picking == 2)]
	_ids = []
	for id: String in GameState.inventory:
		var item: Dictionary = DataManager.get_item(id)
		var passive: Dictionary = item.get("passive", {})
		if passive.get("slot") != SLOTS[_picking] or id == current:
			continue
		if passive.slot == GameConstants.SLOT_WEAPON and passive.weapon_type != hero.weapon_type:
			continue
		var wearer_id: String = GameState.equipped.get(id, "")
		var status: String = "行囊" if wearer_id.is_empty() else DataManager.get_character(wearer_id).name
		if wearer_id and passive.slot == GameConstants.SLOT_ACCESSORY:
			status += " Ⅱ" if id in GameState.secondary else " Ⅰ"
		_button(_rows, "%s     ·     %s" % [gear_label(id), status], _ids.size() == _cursor, _select.bind(_ids.size()), id)
		_ids.append(id)
	_other.text = "返回  X"
	_accept.visible = not _ids.is_empty()
	if _ids.is_empty():
		_column.get_node("Text").text = "暂无可替换的装备。可以去麦穗镇逛逛，或在旅途中寻找宝箱。"
		return
	_describe_pick(hero.id)


func _describe_pick(actor: String) -> void:
	var pick: String = _ids[_cursor]
	_accept.text = "移至此栏" if GameState.equipped.has(pick) else "装备"
	var preview: Dictionary = GameState.equipment_preview(actor, pick, _picking == 2)
	var text: Label = _column.get_node("Text")
	text.text = gear_description(pick)
	var hint: String = pair_hint(pick, preview.pair)
	if preview.lost_pair:
		hint = "解除与%s的搭配" % DataManager.get_item(preview.lost_pair).name
	if hint:
		text.text += "\n" + hint
	var changes: Array[String] = []
	for stat: String in STATS:
		changes.append("%s  %d → %d" % [STATS[stat], preview.before[stat], preview.after[stat]])
	text.text += "\n" + "     ".join(changes)


func _gear_action(delta: int) -> void:
	var actor: String = GameState.party_ids[_member]
	if _picking < 0:
		if delta == 0:
			if GameState.switch_temper(_equipped_id(actor, _cursor)):
				AtlasMotion.on(_rows.get_child(_cursor) as Button).play(AtlasMotion.Cue.EQUIP)
		elif delta < 0:
			if GameState.equip(_equipped_id(actor, _cursor), ""):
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
		if GameState.equip(id, actor, _cursor == 2):
			AtlasMotion.on(_rows.get_child(_cursor) as Button).play(AtlasMotion.Cue.EQUIP)
		else:
			render(false)


func _course_name(hero: Dictionary, id: String) -> String:
	return hero.talents[id].name if hero.talents.has(id) else DataManager.get_skill(id).name


func _show_study(hero: Dictionary, growth: Dictionary, build: Dictionary) -> void:
	var rules: Dictionary = DataManager.battle_rules.growth
	_ids = []
	if _page == 0:
		for branch: Array in hero.get("study_paths", []):
			for key: String in branch:
				if key not in _ids:
					_ids.append(key)
	elif _page == 1:
		_ids = hero.advanced.duplicate()
	else:
		_ids = hero.ex_skills.duplicate()
		for key: String in hero.talents:
			if hero.talents[key].has("learn_level"):
				_ids.append(key)
	if _ids.is_empty():
		return
	_cursor = clampi(_cursor, 0, _ids.size() - 1)
	var tab: String = ["基础", "进阶", "EX 与被动"][_page]
	_column.get_node("Title").text = "%s  %d/3    余 %d 点    主动 %d/3    被动 %d/2" % [tab, _page + 1, build.left, build.active.size(), build.worn.size()]
	_tree.present(hero, build, _ids[_cursor], growth, _ids if _page else [])
	var id: String = _ids[_cursor]
	var skill: Dictionary = DataManager.get_skill(id)
	var trait_label: Label = _column.get_node("Trait")
	trait_label.show()
	var hint: String = hero.quest_title + " · " + growth.objective.get("goal", "已完成")
	var trait_text: String = trait_summary(hero, growth.stats.level)
	trait_label.text = (hint if _page else trait_text) if growth.unlocked else "取得青风之印后开放研习和 EX 任务"
	_other.visible = true
	_wear.visible = true
	if id in hero.ex_skills:
		_other.hide()
		_wear.hide()
		_accept.disabled = id not in build.available or id == build.ex
		_accept.text = "已装备" if id == build.ex else ("装备 EX" if id in build.available else "待完成任务")
		var awaken: String = "识别三种弱点，额外削盾" if hero.trait == GameConstants.TRAIT_MARK else "代挡两次，全队获得护盾"
		_column.get_node("Text").text = "%s  ·  3 BP  %d SP  ·  每战一次\n觉醒    %s" % [skill.description, skill.sp_cost, awaken]
		return
	var rank: int = build.ranks.get(id, int(id in hero.skills))
	var talent: Dictionary = hero.talents.get(id, {})
	var next: int = mini(rank + 1, rules.rank_levels.size() if talent.is_empty() else talent["values"].size())
	var cost: int = HeroGrowth.cost(hero, skill, next, rules) - HeroGrowth.cost(hero, skill, rank, rules)
	var level: int = maxi(int(skill.get("learn_level", talent.get("learn_level", 1))), int(rules.rank_levels[next - 1]))
	_accept.disabled = not growth.unlocked or rank == next or cost > build.left or level > growth.stats.level
	_accept.text = "已满阶" if rank == next else ("学习" if rank == 0 else "升阶") + " · %d 点" % cost
	if level > growth.stats.level:
		_accept.text = "需 Lv.%d" % level
	elif cost > build.left:
		_accept.text = "还差 %d 点" % (cost - build.left)
	if skill.has("unlock_flag") and skill.unlock_flag not in growth.completed:
		_accept.disabled = true
		_accept.text = "待完成任务"
	_other.text = "退一阶"
	_other.disabled = rank <= int(id in hero.skills)
	_wear.visible = true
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
			power = "回复 %d HP" % floori(effect.heal_hp)
		if next >= 3:
			power += " · 末击克制 +10%" if effect.hits else " · 附疗 8"
		if rank == 5:
			_accept.disabled = false
			_accept.text = "换专精"
			var names: Array = ["破甲", "追猎"] if effect.hits else ["护盾", "回神"]
			power = names[int(id in build.alternate)] + " · " + (("破防追加一段" if effect.hits else "回复 2 SP") if id in build.alternate else ("弱点多削一盾" if effect.hits else "获得 15 护盾"))
		_column.get_node("Text").text = "%s\n%s    %d SP    %s" % [skill.description, preview, effect.sp_cost, power]


func _act(delta: int) -> void:
	var button: Button = _accept if delta > 0 else (_other if delta < 0 else _wear)
	if not button.visible or button.disabled:
		return
	if not _study:
		_gear_action(delta)
		return
	var id: String = _ids[_cursor]
	var actor: String = GameState.party_ids[_member]
	var hero: Dictionary = DataManager.get_character(actor)
	var build: Dictionary = GameState.study_plan(actor)
	if id in hero.ex_skills:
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
	_confirm = false
	_reset.text = "重置"


func _refund() -> void:
	if _confirm:
		if GameState.set_study(GameState.party_ids[_member], {}, [], {"active": DataManager.get_character(GameState.party_ids[_member]).skills}):
			_tree.accent(AtlasMotion.Cue.REFUND)
	else:
		_confirm = true
		_reset.text = "确认重置"
