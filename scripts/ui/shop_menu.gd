class_name ShopMenu
extends Control

@onready var _tabs: Dictionary[GameConstants.ShopAction, Button] = {
	GameConstants.ShopAction.BUY: $Board/Tabs/Buy,
	GameConstants.ShopAction.SELL: $Board/Tabs/Sell,
	GameConstants.ShopAction.ALCHEMY: $Board/Tabs/Alchemy,
	GameConstants.ShopAction.TRANSFER: $Board/Tabs/Transfer,
	GameConstants.ShopAction.SERVICE: $Board/Tabs/Service,
	GameConstants.ShopAction.REFORGE: $Board/Tabs/Reforge,
}

var keeper: String
var goods: Array[String] = []
var selected: int
var action: GameConstants.ShopAction
var _rows: Array[Button] = []
var _offset: int = 0
var _pending: bool = false
var _waiting: bool = false
var _wake_offset: int = 0
var _forge_target: int = 0
var _preview: Dictionary = {}
var _pairs: Array[Dictionary] = []
var _commands := MenuCommands.new(GameConstants.UIMode.SHOP)


func _ready() -> void:
	$Board/Wallet/Coin.texture = get_theme_icon(&"gold", &"Reward")
	for mode: GameConstants.ShopAction in _tabs:
		_commands.bind_button(_tabs[mode], _set_action.bind(mode))
		_tabs[mode].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_commands.bind_button($Board/Ledger/Previous, _turn.bind(-1))
	_commands.bind_button($Board/Ledger/Next, _turn.bind(1))
	_commands.bind_button($Board/Close, _cancel)
	_commands.bind_button($Board/Trade, _activate)
	_commands.bind_button($Board/Lower, _change_target.bind(-1))
	_commands.bind_button($Board/Higher, _change_target.bind(1))
	for node: Node in $Board/Rows.get_children():
		var button: Button = node as Button
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.expand_icon = true
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.add_theme_constant_override("icon_max_width", 39)
		button.add_theme_constant_override("h_separation", 12)
		_column(button, "Quantity", 229, 344)
		_column(button, "Price", 349, 435)
		_commands.bind_button(button, _row_pressed.bind(_rows.size()))
		_rows.append(button)
	EventBus.input_device_changed.connect(_on_device_changed.unbind(1))


func _on_device_changed() -> void:
	if visible and not goods.is_empty():
		_refresh()


func _column(button: Button, key: String, left: float, right: float) -> void:
	var label := Label.new()
	label.name = key
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 20)
	button.add_child(label)
	label.anchor_bottom = 1
	label.offset_left = left
	label.offset_right = right


func _columns(button: Button, quantity: String, price: String, chosen: bool) -> void:
	var stock: Label = button.get_node("Quantity")
	var cost: Label = button.get_node("Price")
	stock.text = quantity
	cost.text = price
	stock.theme_type_variation = &"ItemTag" if not chosen else &"AccentLabel"
	cost.theme_type_variation = &"InkTitle" if not chosen else &"TurnLabel"
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER if price.is_empty() else HORIZONTAL_ALIGNMENT_LEFT


func open(id: String) -> void:
	var shop: Dictionary = DataManager.get_shop(id)
	if not GameState.can_player_move() or not GameState.shop_open(id) or DataManager.get_interactable(id).get("room") != GameState.current_room_id:
		return
	keeper = id
	selected = 0
	_waiting = shop.get("wait_only", false)
	_wake_offset = 0
	$Board/Title.text = shop.name
	if _waiting:
		$Board/Portrait.texture = DataManager.get_portrait_texture(GameState.get_leader_id())
		$Board/Keeper.text = "旅团小憩"
	else:
		var npc: Dictionary = DataManager.get_npc(shop.get("host", id))
		$Board/Portrait.texture = DataManager.load_texture(npc.portrait)
		$Board/Keeper.text = npc.name
	$Board/Tabs.visible = not shop.rest
	$Board/Tabs/Alchemy.visible = shop.has("alchemy")
	$Board/Tabs/Reforge.visible = not GameState.shop_entries(keeper, GameConstants.ShopAction.REFORGE).is_empty()
	$Board/Tabs/Transfer.visible = shop.get("forge", false)
	$Board/Tabs/Service.visible = shop.get("forge", false) or shop.has("service")
	$Board/Tabs/Service.text = shop.service.name if shop.has("service") else "强化"
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	show()
	_set_action(GameConstants.ShopAction.REST if shop.rest else GameConstants.ShopAction.BUY)


func _set_action(mode: GameConstants.ShopAction) -> void:
	var entries: Array[String] = GameState.shop_entries(keeper, mode)
	if mode == GameConstants.ShopAction.TRANSFER:
		_pairs = GameState.forge_pairs(keeper)
		for pair: Dictionary in _pairs:
			entries.append(pair.left)
		if entries.is_empty():
			entries.append("")
	if entries.is_empty():
		return
	if mode not in [GameConstants.ShopAction.BUY, GameConstants.ShopAction.SELL] or action not in [GameConstants.ShopAction.BUY, GameConstants.ShopAction.SELL]:
		selected = 0
		_offset = 0
	action = mode
	GameState.visit_shop_page(keeper, action)
	goods = entries
	for key: GameConstants.ShopAction in _tabs:
		_tabs[key].theme_type_variation = &"SelectedButton" if key == action else &""
	_pick(selected)


func _row_pressed(row: int) -> void:
	_pick(_offset + row)


func _pick(index: int) -> void:
	var previous: int = clampi(selected - _offset, 0, _rows.size() - 1)
	if selected != index:
		_wake_offset = 0
	selected = wrapi(index, 0, goods.size())
	_offset = selected - selected % _rows.size()
	AtlasMotion.focus(_rows[previous], _rows[selected - _offset])
	_pending = false
	_preview = {}
	_forge_target = 0
	_refresh()


func _change_target(delta: int) -> void:
	if not $Board/Higher.visible:
		return
	if action == GameConstants.ShopAction.REST:
		_wake_offset = posmod(_wake_offset + delta * GameConstants.WAIT_STEP, GameConstants.DAY_MINUTES)
		_pending = false
		_refresh()
		return
	var quote: Dictionary = GameState.shop_quote(keeper, goods[selected], action, _forge_target)
	if not quote.has("target"):
		_pick(selected)
		return
	var target: int = clampi(quote.target + delta, quote.level + 1, quote.max)
	if target == quote.target:
		return
	_pending = false
	_preview = {}
	_forge_target = target
	_refresh()


func _turn(step: int) -> void:
	var pages: int = ceili(float(goods.size()) / _rows.size())
	var page: int = wrapi(floori(float(_offset) / _rows.size()) + step, 0, pages)
	_pick(page * _rows.size())


func _heading(title: String) -> void:
	var multiple: bool = goods.size() > _rows.size()
	$Board/Ledger/Previous.visible = multiple
	$Board/Ledger/Next.visible = multiple
	if multiple:
		title += "    %d / %d" % [floori(float(_offset) / _rows.size()) + 1, ceili(float(goods.size()) / _rows.size())]
	$Board/Ledger/Columns.text = title


func _refresh(message: String = "", failed: bool = false) -> void:
	_commands.invalidate()
	$Board/Wallet/Gold.text = "%d G" % GameState.gold
	var resting: bool = action == GameConstants.ShopAction.REST
	$Board/Lower.visible = resting
	$Board/Higher.visible = resting
	var gp: bool = GameState.gamepad_mode
	var ok_key: String = InputPrompts.key(GameConstants.ACTION_INTERACT, gp)
	var cancel_key: String = InputPrompts.key(GameConstants.ACTION_CANCEL, gp)
	var dec_key: String = InputPrompts.key(GameConstants.ACTION_BOOST_DEC, gp)
	var inc_key: String = InputPrompts.key(GameConstants.ACTION_BOOST_INC, gp)
	$Board/Lower.text = "←  提前半小时" if resting else "目标 −1 [%s]" % dec_key
	$Board/Higher.text = "推迟半小时  →" if resting else "目标 +1 [%s]" % inc_key
	$Board/Controls.text = "↑↓ 选时刻 · ←→ 调半小时\n%s 确认 · %s 离开" % [ok_key, cancel_key] if resting else "↑↓ 选货 · ←→ 切页签\n%s 确认 · %s/%s 调强化 · %s 离开" % [ok_key, dec_key, inc_key, cancel_key]
	if action == GameConstants.ShopAction.TRANSFER:
		_show_transfer(message, failed)
		return
	var title: String = "几点起床" if resting else ("卖给店主" if action == GameConstants.ShopAction.SELL else "店里有售")
	var verb: String = "休整" if resting else ("买入" if action == GameConstants.ShopAction.BUY else "卖出")
	if _waiting:
		title = "几点出发"
		verb = "等候"
	var service: bool = action == GameConstants.ShopAction.SERVICE
	var reforge: bool = action == GameConstants.ShopAction.REFORGE
	if reforge:
		verb = "重铸"
		title = "武器重铸"
	elif service:
		verb = $Board/Tabs/Service.text
		title = verb
	elif action == GameConstants.ShopAction.ALCHEMY:
		verb = "炼成"
		title = "炼金配方"
	_heading(title)
	for row: int in range(_rows.size()):
		var i: int = row + _offset
		var button: Button = _rows[row]
		button.visible = i < goods.size()
		if not button.visible:
			continue
		var id: String = goods[i]
		var quote: Dictionary = GameState.shop_quote(keeper, id, action, _forge_target if i == selected else 0)
		var product: String = quote.get("product", id)
		if service and quote.has("name"):
			var outputs: Array = quote.get("items", {}).keys()
			product = outputs.front() if outputs.size() == 1 else ""
		button.icon = get_theme_icon(product, &"Item") if has_theme_icon(product, &"Item") else null
		if button.icon:
			button.theme_type_variation = &"IconChosen" if i == selected else &"IconOrder"
		else:
			button.theme_type_variation = &"OrderChosen" if i == selected else &"Order"
		var tier: int = quote.get("tier", 0 if action == GameConstants.ShopAction.BUY else -1)
		PartyPanel.frame_item(button, product, tier)
		var quantity: String = ""
		var price: String = ""
		if resting:
			button.text = GameState.wake_label(i, _wake_offset if i == selected else 0)
		elif reforge:
			var outcome: String = quote.craft if quote.after > quote.before else "无需重铸"
			button.text = "%s　　%s" % [PartyPanel.gear_label(id), outcome]
		else:
			price = "%d G" % quote.price
			if quote.has("product"):
				button.text = quote.name
				quantity = "Lv.%d" % quote.required_level
			elif quote.has("name"):
				button.text = quote.name
			elif service:
				button.text = PartyPanel.gear_label(id)
				if quote.level == quote.max:
					price = "已满级"
			else:
				button.text = GameState.item_info(id).name
				quantity = "持有 %d" % GameState.get_item_count(id)
		_columns(button, quantity, price, i == selected)
	var item: Dictionary = DataManager.get_item(goods[selected])
	var current: Dictionary = GameState.shop_quote(keeper, goods[selected], action, _forge_target)
	$Board/Caption.text = DataManager.get_shop(keeper).caption
	if resting:
		_show_time()
	elif reforge:
		_show_reforge(current)
	elif current.has("product"):
		_show_recipe(current)
	elif current.has("name"):
		_show_offer(current)
	elif service:
		_show_forge(GameState.item_info(item.id), current)
	elif item.has("passive"):
		var summary: String = PartyPanel.gear_description(item.id)
		_details(_preview_gear(item, summary) if action == GameConstants.ShopAction.BUY else summary)
	else:
		_details(_product_text(item))
	if current.has("target"):
		verb = "强化至 +%d" % current.target
		if not _pending:
			verb += "　%d G" % current.price
	_feedback(verb, current.price, current.reason, message, failed)


func _feedback(verb: String, price: int, reason: String, message: String, failed: bool) -> void:
	var note: Label = $Board/Message
	note.text = message
	note.visible = not message.is_empty()
	note.position = Vector2(42, 592) if $Board/Lower.visible else Vector2(379, 528)
	note.size = Vector2(308, 68) if $Board/Lower.visible else Vector2(482, 52)
	note.theme_type_variation = &"WarningLabel" if failed else &"AccentLabel"
	var trade: Button = $Board/Trade
	trade.disabled = not reason.is_empty()
	trade.mouse_default_cursor_shape = Control.CURSOR_ARROW if trade.disabled else Control.CURSOR_POINTING_HAND
	trade.theme_type_variation = &"PrimaryAction" if _pending else &"OrderChosen"
	var gp: bool = GameState.gamepad_mode
	$Board/Close.text = ("取消 " if _pending else "离开 ") + InputPrompts.bracket(GameConstants.ACTION_CANCEL, gp)
	if trade.disabled:
		trade.text = reason
		return
	if _pending:
		verb = "确认" + verb
		if price > 0:
			var balance: int = GameState.gold + (price if action == GameConstants.ShopAction.SELL else -price)
			verb += "　%d → %d G" % [GameState.gold, balance]
	else:
		verb = "预览" + verb
		if price == 0:
			verb += " · 免费"
	trade.text = "%s  %s" % [verb, InputPrompts.bracket(GameConstants.ACTION_INTERACT, gp)]


func _show_time() -> void:
	for button: Button in [$Board/Lower, $Board/Higher]:
		button.disabled = false
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var target: int = DataManager.town.wake_minute(selected, _wake_offset)
	var period: String = DataManager.town.time_of_day(target)
	var rules: Dictionary = DataManager.battle_rules.roaming
	var change: int = roundi((rules[period] - 1.0) * 100.0)
	var forecast: String = "白天" if period == "day" else "夜间"
	forecast += "游荡怪 HP、攻击 %+d%%" % change
	if period == "night":
		forecast += "，经验 +%d%%" % roundi((rules.night_exp - 1.0) * 100.0)
	var effect: String = "不恢复 HP、SP" if _waiting else "全队 HP、SP 回满"
	var minute: int = GameState.day_minute()
	var delay: int = posmod(target - minute - 1, GameConstants.DAY_MINUTES) + 1
	_details("现在 %s　距出发 %d 小时 %d 分\n%s\n%s，自动保存。" % [
		TownSchedule.clock(minute), delay / 60, delay % 60, forecast, effect])


func _product_text(item: Dictionary) -> String:
	if item.has("meal_effect") or item.get("battle_effect") is Dictionary:
		return PartyPanel.recovery_text(item) + "\n" + item.description
	return item.description


func _details(summary: String) -> void:
	var detail: RichTextLabel = $Board/Detail
	var split: PackedStringArray = summary.split("\n", true, 1)
	detail.clear()
	detail.push_color(Color("#922e14"))
	detail.push_font_size(22)
	detail.add_text(split[0])
	detail.pop()
	detail.pop()
	if split.size() > 1:
		detail.add_text("\n" + split[1])


func _show_reforge(quote: Dictionary) -> void:
	var costs: PackedStringArray = []
	for id: String in quote.costs:
		costs.append("%s %d/%d" % [DataManager.get_item(id).name, GameState.get_item_count(id), quote.costs[id]])
	var item: Dictionary = GameState.item_info(goods[selected])
	var origin: String = item.craft if item.craft else "原制"
	if quote.before == quote.after:
		$Board/Caption.text = item.description
		_details("%s · %s　　%s +%d" % [origin, item.name, PartyPanel.STATS[quote.stat], quote.before])
		return
	var materials: String = "头一炉免费，材料由工坊出" if quote.free else "　".join(costs)
	$Board/Caption.text = "只换工艺。品质、强化等级、锻法和觉醒都给你留着。"
	_details("%s → %s　　%s +%d → +%d\n%s" % [
		origin, quote.craft, "攻击" if quote.stat == "atk" else "防御", quote.before, quote.after, materials])


func _transfer_line(id: String, level: int, target: int) -> String:
	var item: Dictionary = GameState.item_info(id)
	var value: int = item.passive.value
	return "%s　+%d → +%d　%s +%d → +%d" % [
		DataManager.items[id].name, level, target, PartyPanel.STATS[item.passive.stat], value, value + target - level]


func _show_transfer(message: String, failed: bool) -> void:
	_heading("强化对调")
	for row: int in _rows.size():
		var button: Button = _rows[row]
		var index: int = _offset + row
		button.visible = index < _pairs.size()
		if not button.visible:
			continue
		var pair: Dictionary = _pairs[index]
		button.icon = get_theme_icon(pair.left, &"Item")
		button.theme_type_variation = &"IconChosen" if index == selected else &"IconOrder"
		_columns(button, "", "", index == selected)
		PartyPanel.frame_item(button, pair.left)
		button.text = "%s +%d  ↔  %s +%d" % [DataManager.get_item(pair.left).name, pair.a, DataManager.get_item(pair.right).name, pair.b]
	$Board/Caption.text = "强化等级和锻法一起换。\n品质、佩戴者和觉醒不变。\n强化到 +3 才能用 EX。"
	var summary: String = "选两把弓，或两面盾。\n两件武器的强化等级要不同。"
	if not _pairs.is_empty():
		var pair: Dictionary = _pairs[selected]
		summary = _transfer_line(pair.left, pair.a, pair.b) + "\n" + _transfer_line(pair.right, pair.b, pair.a)
	_details(summary)
	_feedback("对调", 0, "暂无可对调的武器" if _pairs.is_empty() else "", message, failed)


func _transfer() -> void:
	if not _pending:
		_pending = true
		_refresh("交换强化等级和锻法？")
		return
	var success: bool = GameState.transfer_forge(keeper, _pairs[selected])
	var index: int = selected
	_set_action(GameConstants.ShopAction.TRANSFER)
	_pick(mini(index, goods.size() - 1))
	_refresh("强化已对调" if success else "武器状态已改变，请重新选择。", not success)


func _show_recipe(quote: Dictionary) -> void:
	var item: Dictionary = GameState.item_info(quote.product)
	var costs: Array[String] = []
	var sources: Array[String] = []
	for id: String in quote.costs:
		var ingredient: Dictionary = DataManager.get_item(id)
		costs.append("%s %d/%d" % [ingredient.name, GameState.get_item_count(id), quote.costs[id]])
		sources.append("%s · %s" % [ingredient.name, ingredient.source])
	$Board/Caption.text = "\n".join(sources)
	var lines: Array[String] = []
	if quote.has("tier"):
		var bonus: String = "%s +%d" % [PartyPanel.STATS[item.passive.stat], quote.value]
		if quote.tier > 0:
			var prior: String = DataManager.battle_rules.field_loot.grades[int(quote.tier) - 1].name
			lines.append("需%s·%s　成品%s" % [prior, item.name, bonus])
		else:
			lines.append("主武器　%s　%s" % [quote.name, bonus])
	else:
		lines.append(PartyPanel.recovery_text(item) if item.has("meal_effect") or item.get("battle_effect") is Dictionary else item.description)
	lines.append("材料　" + "  ".join(costs))
	if quote.has("catalyst"):
		var catalyst: Dictionary = DataManager.get_item(quote.catalyst)
		var state: String = "生效" if GameState.get_item_count(quote.catalyst) else "未持有"
		lines.append("%s（%s）　工费 −%d%%" % [catalyst.name, state, roundi(100 * (1.0 - catalyst.catalyst_rate))])
	_details("\n".join(lines))


func _show_offer(quote: Dictionary) -> void:
	var lines: Array[String] = []
	if quote.has("restore"):
		lines.append("全队回复 %d HP、%d SP　不耗时" % [quote.restore.hp, quote.restore.sp])
		for actor: String in quote.recovery:
			var after: Dictionary = quote.recovery[actor]
			lines.append("%s　HP %d→%d　SP %d→%d" % [DataManager.get_character(actor).name,
				GameState.vitals[actor].hp, after.hp, GameState.vitals[actor].sp, after.sp])
	elif quote.has("survey"):
		var foe: Dictionary = DataManager.get_enemy(quote.survey)
		var known: Array = GameState.known_weaknesses.get(quote.survey, [])
		var tags: Array[String] = []
		for tag: String in known:
			tags.append(GameConstants.BATTLE_TAGS[tag])
		lines.append("%s　已知弱点 %d / %d" % [foe.name, known.size(), foe.weaknesses.size()])
		if tags:
			lines.append("已记录　" + "、".join(tags))
		if quote.has("reveal"):
			lines.append("读完这页，就能记住一个新弱点。")
	else:
		var outputs: Array[String] = []
		for id: String in quote.items:
			outputs.append("%s×%d" % [DataManager.get_item(id).name, quote.items[id]])
		lines.append("获得　" + "  ".join(outputs))
		if outputs.size() == 1:
			var id: String = quote.items.keys()[0]
			var item: Dictionary = DataManager.get_item(id)
			if item.has("passive"):
				lines.append("饰品　%s +%d" % [PartyPanel.STATS[item.passive.stat], item.passive.value])
			else:
				lines.append(PartyPanel.recovery_text(item) if item.has("meal_effect") or item.get("battle_effect") is Dictionary else item.description)
	if quote.costs:
		var costs: Array[String] = []
		for id: String in quote.costs:
			costs.append("%s %d/%d" % [DataManager.get_item(id).name, GameState.get_item_count(id), quote.costs[id]])
		lines.append("材料　" + "  ".join(costs))
	_details("\n".join(lines))


func _show_forge(item: Dictionary, quote: Dictionary) -> void:
	var level: int = quote.level
	var target: int = quote.target
	var value: int = item.passive.value
	var stat: String = PartyPanel.STATS[item.passive.stat]
	if level == quote.max:
		$Board/Caption.text = item.description
		_details("%s　%s +%d" % [item.name, stat, value])
		return
	var adjustable: bool = level + 1 < quote.max and GameState.get_item_count(item.id) > 0
	$Board/Lower.visible = adjustable
	$Board/Higher.visible = adjustable
	$Board/Lower.disabled = target == level + 1
	$Board/Higher.disabled = target == quote.max
	for button: Button in [$Board/Higher, $Board/Lower]:
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	var effect: String = item.affix.text % item.affix["values"][int(target >= 2)]
	$Board/Caption.text = "强化后\n" + effect
	if target == quote.max:
		var paths: Array = GameConstants.TEMPER_PATHS[item.passive.weapon_type]
		$Board/Caption.text = effect + "\n%s / %s" % [paths[0][1], paths[1][1]]
	var summary: String = "强化 +%d → +%d　　 %s +%d → +%d" % [level, target, stat, value, value + target - level]
	if _pending:
		summary += "\n" + _material_cost(quote)
	else:
		for id: String in quote.costs:
			var owned: int = GameState.get_item_count(id)
			summary += "\n%s　持有 %d / 需要 %d" % [DataManager.get_item(id).name, owned, quote.costs[id]]
			if owned < quote.costs[id]:
				$Board/Caption.text += "\n击败游荡怪可得铁砂"
	_details(summary)


func _preview_gear(item: Dictionary, summary: String) -> String:
	var hint: String = PartyPanel.pair_hint(item.id)
	if hint:
		$Board/Caption.text = hint
	if item.has("affix"):
		var gear: Dictionary = GameState.item_info(item.id)
		$Board/Caption.text = (hint + "\n" if hint else "") + gear.description
		summary = "%s · %s  %s +%d" % [gear.quality, gear.name, PartyPanel.STATS[gear.passive.stat], gear.passive.value]
		summary += "  " + PartyPanel.specialty(item.id).strip_edges()
	if GameState.equipped.has(item.id):
		summary += "\n%s正在使用" % DataManager.get_character(GameState.equipped[item.id]).name
		return summary
	var accessory: bool = item.passive.slot == GameConstants.SLOT_ACCESSORY
	var compatible: bool = false
	for actor: String in GameState.party_ids:
		var position_index: int = GameState.preferred_accessory_index(actor, item.id)
		var preview: Dictionary = GameState.equipment_preview(actor, item.id, position_index)
		if preview.is_empty():
			continue
		compatible = true
		var slot: String = GameConstants.ACCESSORY_NUMERALS[position_index] if accessory else ""
		var result: String = PartyPanel.stat_changes(preview)
		summary += "\n%s试穿%s　%s" % [DataManager.get_character(actor).name, slot, result]
	if not compatible and item.passive.slot == GameConstants.SLOT_WEAPON:
		summary += "\n" + PartyPanel.missing_wearer(item.passive.weapon_type)
	return summary


func _material_cost(quote: Dictionary) -> String:
	var parts: PackedStringArray = []
	for id: String in quote.costs:
		var owned: int = GameState.get_item_count(id)
		parts.append("%s %d → %d" % [DataManager.get_item(id).name, owned, owned - quote.costs[id]])
	return "　".join(parts)


func _sale_preview(id: String) -> String:
	var item: Dictionary = GameState.item_info(id)
	var lost: PackedStringArray = []
	if item.get("tier", 0) > 0:
		lost.append(item.quality + "品质")
	if item.get("enhancement", 0) > 0:
		lost.append("+%d 强化" % item.enhancement)
	if item.has("temper"):
		lost.append("锻法")
	return "卖出会失去" + "、".join(lost) if lost else "「%s」 × 1" % item.name


func _activate() -> void:
	if not visible or $Board/Trade.disabled:
		return
	if action == GameConstants.ShopAction.TRANSFER:
		_transfer()
		return
	var id: String = goods[selected]
	var quote: Dictionary = GameState.shop_quote(keeper, id, action, _forge_target)
	if (_forge_target > 0 and quote.is_empty()) or (_pending and _preview.has("target") and _preview != quote):
		_pick(selected)
		return
	var name_text: String = quote.get("name", DataManager.get_item(id).get("name", ""))
	if not _pending:
		_pending = true
		if action == GameConstants.ShopAction.REFORGE:
			_preview = quote
			_refresh("将「%s」重铸为%s工艺？" % [name_text, quote.craft])
		elif action == GameConstants.ShopAction.ALCHEMY or quote.has("target"):
			_preview = quote
			_refresh("" if quote.has("target") else _material_cost(quote))
		elif action == GameConstants.ShopAction.SERVICE:
			_refresh("「%s」" % name_text if quote.has("name") else _material_cost(quote))
		elif id.is_empty():
			_refresh(("等到%s？" if _waiting else "休息到%s？") % GameState.wake_label(selected, _wake_offset))
		elif action == GameConstants.ShopAction.SELL:
			_refresh(_sale_preview(id))
		else:
			_refresh("「%s」 × 1" % name_text)
		return
	_pending = false
	if action == GameConstants.ShopAction.REFORGE and (_preview != quote or quote.is_empty()):
		_set_action(GameConstants.ShopAction.BUY)
		_refresh("工艺或材料已变化，请重新选择。", true)
		return
	var target: int = _forge_target
	_forge_target = 0
	if not GameState.trade(keeper, id, action, selected, target, _wake_offset):
		_refresh("交易未完成，请重新选择。", true)
		return
	if id.is_empty():
		_cancel()
		var message: String = "起身出发，当前时间 " if _waiting else "睡醒了，全队 HP、SP 回满　"
		EventBus.toast_requested.emit(message + TownSchedule.clock(GameState.day_minute()), GameConstants.TOAST_INFO)
		return
	var host: String = DataManager.get_shop(keeper).get("host", keeper)
	$Board/Portrait.texture = DataManager.get_portrait_texture(host.trim_prefix("npc_"), GameConstants.MOOD_HAPPY)
	if action == GameConstants.ShopAction.ALCHEMY:
		_refresh("炼成「%s」　持有 %d" % [quote.name, GameState.get_item_count(quote.product)])
		return
	if action == GameConstants.ShopAction.REFORGE:
		_refresh("重铸完成　%s · %s" % [quote.craft, name_text])
		return
	if action in [GameConstants.ShopAction.BUY, GameConstants.ShopAction.SELL]:
		$Board/Tabs/Reforge.visible = not GameState.shop_entries(keeper, GameConstants.ShopAction.REFORGE).is_empty()
	if action == GameConstants.ShopAction.SERVICE:
		if quote.has("reveal"):
			_refresh("新弱点　%s · %s" % [DataManager.get_enemy(quote.survey).name, GameConstants.BATTLE_TAGS[quote.reveal]])
		elif quote.has("restore"):
			_refresh("大家都吃好了。")
		elif quote.has("items"):
			_refresh("已领取「%s」。" % name_text)
		else:
			_refresh("强化成功　%s" % GameState.item_info(id).name)
		return
	_refresh("已%s「%s」　持有 %d" % ["买入" if action == GameConstants.ShopAction.BUY else "卖出", name_text, GameState.get_item_count(id)])


func _cancel() -> void:
	if _pending:
		_pick(selected)
		return
	hide()
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_CANCEL):
		_cancel()
	elif event.is_action_pressed(GameConstants.ACTION_BOOST_INC) and action == GameConstants.ShopAction.SERVICE and DataManager.get_shop(keeper).get("forge", false):
		_change_target(1)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_activate()
	elif event.is_action_pressed(GameConstants.ACTION_BOOST_DEC) and action == GameConstants.ShopAction.SERVICE:
		_change_target(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_pick(selected - 1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_pick(selected + 1)
	elif action == GameConstants.ShopAction.REST:
		if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
			_change_target(-1)
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
			_change_target(1)
	else:
		var tabs: Array[GameConstants.ShopAction] = []
		for mode: GameConstants.ShopAction in _tabs:
			if _tabs[mode].visible:
				tabs.append(mode)
		if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
			_set_action(tabs[posmod(tabs.find(action) - 1, tabs.size())])
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
			_set_action(tabs[(tabs.find(action) + 1) % tabs.size()])
