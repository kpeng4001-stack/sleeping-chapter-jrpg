class_name ShopMenu
extends Control

var keeper: String
var goods: Array[String] = []
var selected: int
var action: GameConstants.ShopAction
var _rows: Array[Button] = []
var _offset: int = 0
var _pending: bool = false
var _preview: Dictionary = {}
var _pairs: Array[Dictionary] = []


func _ready() -> void:
	$Board/Wallet/Coin.texture = get_theme_icon(&"gold", &"Reward")
	$Board/Tabs/Buy.pressed.connect(_set_action.bind(GameConstants.ShopAction.BUY))
	$Board/Tabs/Sell.pressed.connect(_set_action.bind(GameConstants.ShopAction.SELL))
	$Board/Tabs/Alchemy.pressed.connect(_set_action.bind(GameConstants.ShopAction.ALCHEMY))
	$Board/Tabs/Reforge.pressed.connect(_set_action.bind(GameConstants.ShopAction.REFORGE))
	$Board/Tabs/Transfer.pressed.connect(_set_action.bind(GameConstants.ShopAction.TRANSFER))
	$Board/Tabs/Service.pressed.connect(_set_action.bind(GameConstants.ShopAction.SERVICE))
	$Board/Close.pressed.connect(_cancel)
	$Board/Trade.pressed.connect(_activate)
	for node: Node in $Board/Rows.get_children():
		var button: Button = node as Button
		button.expand_icon = true
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.add_theme_constant_override("icon_max_width", 39)
		button.pressed.connect(_row_pressed.bind(_rows.size()))
		_rows.append(button)


func open(id: String) -> void:
	var shop: Dictionary = DataManager.get_shop(id)
	if not GameState.can_player_move() or not GameState.shop_open(id) or DataManager.get_interactable(id).get("room") != GameState.current_room_id:
		return
	keeper = id
	selected = 0
	var npc: Dictionary = DataManager.get_npc(shop.get("host", id))
	$Board/Title.text = shop.name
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
	goods = entries
	$Board/Tabs/Reforge.theme_type_variation = &"SelectedButton" if action == GameConstants.ShopAction.REFORGE else &""
	$Board/Tabs/Transfer.theme_type_variation = &"SelectedButton" if action == GameConstants.ShopAction.TRANSFER else &""
	$Board/Tabs/Alchemy.theme_type_variation = &"SelectedButton" if action == GameConstants.ShopAction.ALCHEMY else &""
	$Board/Tabs/Service.theme_type_variation = &"SelectedButton" if action == GameConstants.ShopAction.SERVICE else &""
	$Board/Tabs/Buy.theme_type_variation = &"SelectedButton" if action == GameConstants.ShopAction.BUY else &""
	$Board/Tabs/Sell.theme_type_variation = &"SelectedButton" if action == GameConstants.ShopAction.SELL else &""
	_pick(selected)


func _row_pressed(row: int) -> void:
	_pick(_offset + row)


func _pick(index: int) -> void:
	var previous: int = clampi(selected - _offset, 0, _rows.size() - 1)
	selected = wrapi(index, 0, goods.size())
	_offset = selected - selected % _rows.size()
	AtlasMotion.focus(_rows[previous], _rows[selected - _offset])
	_pending = false
	_preview = {}
	_refresh()


func _refresh(message: String = "") -> void:
	$Board/Wallet/Gold.text = "%d G" % GameState.gold
	if action == GameConstants.ShopAction.TRANSFER:
		_show_transfer(message)
		return
	var resting: bool = action == GameConstants.ShopAction.REST
	$Board/Ledger/Columns.text = "起 床 时 辰" if resting else ("进 货 单" if action == GameConstants.ShopAction.SELL else "货 物 清 单")
	var verb: String = "免费休整" if resting else ("买入" if action == GameConstants.ShopAction.BUY else "卖出")
	var service: bool = action == GameConstants.ShopAction.SERVICE
	var reforge: bool = action == GameConstants.ShopAction.REFORGE
	if reforge:
		verb = "重铸"
		$Board/Ledger/Columns.text = "武 器 重 铸"
	elif service:
		verb = $Board/Tabs/Service.text
		$Board/Ledger/Columns.text = verb
	elif action == GameConstants.ShopAction.ALCHEMY:
		verb = "炼成"
		$Board/Ledger/Columns.text = "炼金配方"
	if goods.size() > _rows.size():
		$Board/Ledger/Columns.text += "    %d / %d" % [selected + 1, goods.size()]
	for row: int in range(_rows.size()):
		var i: int = row + _offset
		var button: Button = _rows[row]
		button.visible = i < goods.size()
		if not button.visible:
			continue
		var id: String = goods[i]
		var quote: Dictionary = GameState.shop_quote(keeper, id, action)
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
		if resting:
			button.text = GameState.wake_label(i)
		elif reforge:
			var outcome: String = quote.craft if quote.after > quote.before else "无需重铸"
			button.text = "%s　　%s" % [PartyPanel.gear_label(id), outcome]
		elif quote.has("product"):
			button.text = "Lv.%d　%s　%d G" % [quote.required_level, quote.name, quote.price]
		elif quote.has("name"):
			button.text = "%s　　%d G" % [quote.name, quote.price]
		elif service:
			button.text = "%s　　%s" % [PartyPanel.gear_label(id), "已满级" if quote.level == quote.max else "%d G" % quote.price]
		else:
			button.text = "%s　　持有 %d　　%d G" % [GameState.item_info(id).name, GameState.get_item_count(id), quote.price]
	var item: Dictionary = DataManager.get_item(goods[selected])
	var current: Dictionary = GameState.shop_quote(keeper, goods[selected], action)
	$Board/Caption.text = DataManager.get_shop(keeper).caption
	if resting:
		$Board/Detail.text = "全体同行伙伴恢复全部 HP 与 SP。\n休整后自动保存进度。"
	elif reforge:
		_show_reforge(current)
	elif current.has("product"):
		_show_recipe(current)
	elif current.has("name"):
		_show_offer(current)
	elif service:
		_show_forge(GameState.item_info(item.id), current)
	else:
		$Board/Detail.text = item.description
	if item.has("passive") and not service and not reforge:
		$Board/Detail.text = PartyPanel.gear_description(item.id)
		if action == GameConstants.ShopAction.BUY:
			_preview_gear(item)
	$Board/Message.text = message if not message.is_empty() else current.reason
	$Board/Message.theme_type_variation = &"WarningLabel" if not String(current.reason).is_empty() else &"AccentLabel"
	$Board/Trade.theme_type_variation = &"BattleSelected" if _pending else &""
	$Board/Trade.disabled = not String(current.reason).is_empty()
	$Board/Trade.text = ("确认" if _pending else "") + verb + ("　[Z]" if resting else "　%d G　[Z]" % current.price)
	if reforge:
		var cost: String = "免费" if current.free else "%d G" % current.price
		$Board/Trade.text = "无需重铸" if current.before == current.after else ("确认重铸" if _pending else verb) + "　" + cost + "　[Z]"
	$Board/Close.text = "取消 [X]" if _pending else "离开 [X]"
	$Board/Help.text = "↑ ↓ 选择起床时间　　 Z 确认　　 X 取消或离开" if resting else "↑ ↓ 选货　　 ← → 切换服务　　 Z 预览 / 确认　　 X 返回"


func _show_reforge(quote: Dictionary) -> void:
	var costs: PackedStringArray = []
	for id: String in quote.costs:
		costs.append("%s %d/%d" % [DataManager.get_item(id).name, GameState.get_item_count(id), quote.costs[id]])
	var item: Dictionary = GameState.item_info(goods[selected])
	var origin: String = item.craft if item.craft else "原制"
	if quote.before == quote.after:
		$Board/Caption.text = item.description
		$Board/Detail.text = "%s · %s　　%s +%d" % [origin, item.name, PartyPanel.STATS[quote.stat], quote.before]
		return
	var materials: String = "首炉免费，工坊备料" if quote.free else "　".join(costs)
	$Board/Caption.text = "保留品质和强化等级。\n锻法与觉醒也会保留。"
	$Board/Detail.text = "%s → %s　　%s +%d → +%d\n%s" % [
		origin, quote.craft, "攻击" if quote.stat == "atk" else "防御", quote.before, quote.after, materials]


func _show_transfer(message: String) -> void:
	$Board/Ledger/Columns.text = "强化对调"
	if _pairs.size() > _rows.size():
		$Board/Ledger/Columns.text += "    %d / %d" % [selected + 1, _pairs.size()]
	for row: int in _rows.size():
		var button: Button = _rows[row]
		var index: int = _offset + row
		button.visible = index < _pairs.size()
		if not button.visible:
			continue
		var pair: Dictionary = _pairs[index]
		button.icon = get_theme_icon(pair.left, &"Item")
		button.theme_type_variation = &"IconChosen" if index == selected else &"IconOrder"
		PartyPanel.frame_item(button, pair.left)
		button.text = "%s +%d  ↔  %s +%d" % [DataManager.get_item(pair.left).name, pair.a, DataManager.get_item(pair.right).name, pair.b]
	$Board/Caption.text = "锻法随强化免费对调。\n品质、佩戴者、觉醒不变。\nEX 仅在 +3 生效。"
	$Board/Detail.text = "需要两把强化等级不同的弓或两面强化等级不同的盾。"
	if not _pairs.is_empty():
		var pair: Dictionary = _pairs[selected]
		$Board/Detail.text = "%s    +%d → +%d\n%s    +%d → +%d" % [
			DataManager.get_item(pair.left).name, pair.a, pair.b, DataManager.get_item(pair.right).name, pair.b, pair.a]
	$Board/Message.text = message
	$Board/Message.theme_type_variation = &"AccentLabel"
	$Board/Trade.disabled = _pairs.is_empty()
	$Board/Trade.text = "确认对调  [Z]" if _pending else "免费转移  [Z]"
	$Board/Trade.theme_type_variation = &"BattleSelected" if _pending else &""
	$Board/Close.text = "取消 [X]" if _pending else "离开 [X]"
	$Board/Help.text = "↑ ↓ 选择武器组　　 ← → 切换服务　　 X 返回"


func _transfer() -> void:
	if not _pending:
		_pending = true
		_refresh("确认交换这两件武器的强化等级？")
		return
	var success: bool = GameState.transfer_forge(keeper, _pairs[selected])
	var index: int = selected
	_set_action(GameConstants.ShopAction.TRANSFER)
	_pick(mini(index, goods.size() - 1))
	_refresh("强化已对调" if success else "武器状态已改变，请重新选择。")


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
		lines.append(item.description)
	lines.append("材料　" + "  ".join(costs))
	if quote.has("catalyst"):
		var catalyst: Dictionary = DataManager.get_item(quote.catalyst)
		var state: String = "生效" if GameState.get_item_count(quote.catalyst) else "未持有"
		lines.append("%s（%s）　工费 −%d%%" % [catalyst.name, state, roundi(100 * (1.0 - catalyst.catalyst_rate))])
	$Board/Detail.text = "\n".join(lines)


func _show_offer(quote: Dictionary) -> void:
	var lines: Array[String] = []
	if quote.has("restore"):
		lines.append("全队回复 HP %d、SP %d，不推进时间。" % [quote.restore.hp, quote.restore.sp])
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
			lines.append("查阅后永久揭示一项新弱点。")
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
				lines.append(item.description)
	if quote.costs:
		var costs: Array[String] = []
		for id: String in quote.costs:
			costs.append("%s %d/%d" % [DataManager.get_item(id).name, GameState.get_item_count(id), quote.costs[id]])
		lines.append("材料　" + "  ".join(costs))
	$Board/Detail.text = "\n".join(lines)


func _show_forge(item: Dictionary, quote: Dictionary) -> void:
	$Board/Caption.text = "铁砂来自游荡怪。"
	if item.has("affix"):
		var upcoming: int = int(quote.level >= 1)
		var effect: String = item.affix.text % item.affix["values"][upcoming]
		if quote.level == quote.max:
			$Board/Caption.text = "装备页按 H 换锻法\n" + item.description
		elif quote.level == 2:
			$Board/Caption.text = "锻出两种方向\n装备页按 H 切换"
		else:
			$Board/Caption.text += "\n强化后\n" + effect
	var value: int = item.passive.value
	var level: int = quote.level
	var stat: String = PartyPanel.STATS[item.passive.stat]
	if level == quote.max:
		$Board/Detail.text = "%s　强化 +%d　%s +%d" % [item.name, level, stat, value]
		return
	$Board/Detail.text = "强化 +%d → +%d　　 %s +%d → +%d" % [level, level + 1, stat, value, value + 1]
	for id: String in quote.costs:
		$Board/Detail.text += "\n%s　持有 %d / 需要 %d" % [DataManager.get_item(id).name, GameState.get_item_count(id), quote.costs[id]]


func _preview_gear(item: Dictionary) -> void:
	var hint: String = PartyPanel.pair_hint(item.id)
	if hint:
		$Board/Caption.text = hint + "。\n离店后按 B 换装。"
	if item.has("affix"):
		var gear: Dictionary = GameState.item_info(item.id)
		$Board/Caption.text = (hint + "\n" if hint else "") + gear.description
		$Board/Detail.text = "%s · %s  %s +%d" % [gear.quality, gear.name, PartyPanel.STATS[gear.passive.stat], gear.passive.value]
	if GameState.equipped.has(item.id):
		$Board/Detail.text += "\n%s正在使用" % DataManager.get_character(GameState.equipped[item.id]).name
		return
	var accessory: bool = item.passive.slot == GameConstants.SLOT_ACCESSORY
	for actor: String in GameState.party_ids:
		var second: bool = accessory and not GameState.equipped_item(actor, item.passive.slot).is_empty() \
			and GameState.equipped_item(actor, item.passive.slot, true).is_empty()
		var preview: Dictionary = GameState.equipment_preview(actor, item.id, second)
		if preview.is_empty():
			continue
		var changes: Array[String] = []
		for stat: String in PartyPanel.STATS:
			if preview.before[stat] != preview.after[stat]:
				changes.append("%s %d→%d" % [PartyPanel.STATS[stat], preview.before[stat], preview.after[stat]])
		var slot: String = ("Ⅱ" if second else "Ⅰ") if accessory else ""
		var result: String = "  ".join(changes) if changes else "攻防速不变"
		$Board/Detail.text += "\n%s试穿%s　%s" % [DataManager.get_character(actor).name, slot, result]


func _activate() -> void:
	if not visible or $Board/Trade.disabled:
		return
	if action == GameConstants.ShopAction.TRANSFER:
		_transfer()
		return
	var id: String = goods[selected]
	var quote: Dictionary = GameState.shop_quote(keeper, id, action)
	var name_text: String = quote.get("name", DataManager.get_item(id).get("name", ""))
	if not _pending:
		_pending = true
		if action == GameConstants.ShopAction.REFORGE:
			_preview = quote
			_refresh("将「%s」重铸为%s工艺？" % [name_text, quote.craft])
		elif action == GameConstants.ShopAction.ALCHEMY:
			_refresh("确定炼成「%s」？" % quote.name)
		elif action == GameConstants.ShopAction.SERVICE:
			_refresh("确定%s「%s」？" % [$Board/Tabs/Service.text, name_text])
		elif id.is_empty():
			_refresh("休息到%s？" % GameState.wake_label(selected))
		elif action == GameConstants.ShopAction.SELL and GameState.item_info(id).get("enhancement", 0) > 0:
			_refresh("卖出会失去强化等级。确定卖出？")
		else:
			_refresh("确定%s一件「%s」？" % ["买入" if action == GameConstants.ShopAction.BUY else "卖出", name_text])
		return
	_pending = false
	if action == GameConstants.ShopAction.REFORGE and (_preview != quote or quote.is_empty()):
		_set_action(GameConstants.ShopAction.BUY)
		_refresh("工艺或材料已变化，请重新选择。")
		return
	if not GameState.trade(keeper, id, action, selected):
		_refresh()
		return
	if id.is_empty():
		_cancel()
		EventBus.toast_requested.emit("全队已恢复，当前时间 " + TownSchedule.clock(GameState.day_minute()), GameConstants.TOAST_INFO)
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
			_refresh("全队用餐完毕。")
		elif quote.has("items"):
			_refresh("已领取「%s」。" % name_text)
		else:
			_refresh("强化成功　%s" % GameState.item_info(id).name)
		return
	_refresh("已%s「%s」，现有 %d 件。" % ["买入" if action == GameConstants.ShopAction.BUY else "卖出", name_text, GameState.get_item_count(id)])


func _cancel() -> void:
	if _pending:
		_pick(selected)
		return
	hide()
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)


func handle_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_pick(selected + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
	elif event.is_action_pressed(GameConstants.ACTION_CANCEL):
		_cancel()
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_activate()
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_pick(selected - 1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_pick(selected + 1)
	elif action != GameConstants.ShopAction.REST:
		var tabs: Array[GameConstants.ShopAction] = [GameConstants.ShopAction.BUY, GameConstants.ShopAction.SELL]
		if $Board/Tabs/Alchemy.visible:
			tabs.append(GameConstants.ShopAction.ALCHEMY)
		if $Board/Tabs/Transfer.visible:
			tabs.append(GameConstants.ShopAction.TRANSFER)
		if $Board/Tabs/Service.visible:
			tabs.append(GameConstants.ShopAction.SERVICE)
		if $Board/Tabs/Reforge.visible:
			tabs.append(GameConstants.ShopAction.REFORGE)
		if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
			_set_action(tabs[posmod(tabs.find(action) - 1, tabs.size())])
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
			_set_action(tabs[(tabs.find(action) + 1) % tabs.size()])
