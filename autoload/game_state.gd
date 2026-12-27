extends Node

var current_room_id: String = GameConstants.DEFAULT_ROOM_ID
var ui_mode: GameConstants.UIMode = GameConstants.UIMode.EXPLORE

var party_ids: Array[String] = []
var inspect_counts: Dictionary = {}
var path_action_used: Dictionary = {}
var flags: Dictionary = {}
var inventory: Dictionary = {}
var equipped: Dictionary = {}
var gold: int = GameConstants.DEFAULT_GOLD
var region_progress: Dictionary = {}

var unlocked_books: Array[String] = []
var unlocked_codex: Array[String] = []
var unlocked_skits: Array[String] = []
var watched_skits: Array[String] = []

var world_minutes: float = 0.0
var played_seconds: float = 0.0
var player_position: Array = []
var player_facing: String = GameConstants.DIRECTION_DOWN
var party_exp: int = 0
var vitals: Dictionary = {}
var known_weaknesses: Dictionary = {}
var secondary: Array[String] = []
var training: Dictionary = {}
var _enhancements: Dictionary = {}
var _grades: Dictionary = {}
var _crafts: Array[String] = []
var _reforged: Dictionary = {}
var _weapon_trials: Dictionary = {}
var _tempered: Array[String] = []
var _bestiary: Dictionary = {}
var _respawn_at: Dictionary = {}
var _lure_counts: Dictionary = {}
var _board: CommissionBoard
var _commission_source: String = ""
var _tracked_quest: String = ""
var _active_battle: BattleEngine

var _emitting_state_changed: bool = false


func _ready() -> void:
	reset_new_game()


func _process(delta: float) -> void:
	if ui_mode != GameConstants.UIMode.SAVE_MENU:
		played_seconds += delta
	if can_player_move():
		var before: int = day_minute()
		world_minutes += delta * DataManager.town.rate
		if day_minute() != before:
			EventBus.town_minute_changed.emit(day_minute())


func day_minute() -> int:
	return floori(world_minutes) % GameConstants.DAY_MINUTES


func shop_open(id: String) -> bool:
	if not DataManager.shops.has(id):
		return false
	if DataManager.shops[id].has("lesson"):
		return has_flag(GameConstants.SIGNED_PASS)
	var shift: Dictionary = DataManager.town.period(id, day_minute())
	return DataManager.get_shop(id).rest or (not shift.is_empty() and not shift.get("home", false))


func wake_label(index: int) -> String:
	var target: int = DataManager.town.wake_times[index]
	return ("明日 " if day_minute() >= target else "今日 ") + TownSchedule.clock(target) + " · " + DataManager.town.sky(target).label


func reset_new_game() -> void:
	_reset_state()
	_emit_state_changed()


func _reset_state() -> void:
	world_minutes = DataManager.town.start_minute
	played_seconds = 0.0
	player_position = []
	player_facing = GameConstants.DIRECTION_DOWN
	current_room_id = GameConstants.DEFAULT_ROOM_ID
	ui_mode = GameConstants.UIMode.EXPLORE
	party_ids = DataManager.get_initial_party_ids()
	party_exp = 0
	_enhancements.clear()
	_grades.clear()
	_tempered.clear()
	_weapon_trials.clear()
	_crafts.clear()
	_reforged.clear()
	_bestiary.clear()
	_respawn_at.clear()
	_lure_counts.clear()
	_board = CommissionBoard.new(DataManager.journey.commissions)
	_commission_source = ""
	_tracked_quest = ""
	vitals.clear()
	known_weaknesses.clear()
	_active_battle = null
	inspect_counts.clear()
	path_action_used.clear()
	flags.clear()
	inventory.clear()
	equipped.clear()
	secondary.clear()
	training.clear()
	gold = GameConstants.DEFAULT_GOLD
	region_progress = { GameConstants.DEFAULT_REGION_ID: 10 }
	unlocked_books.clear()
	unlocked_codex.clear()
	unlocked_skits.clear()
	watched_skits.clear()

	for item_id: String in DataManager.items.keys():
		var item_data: Dictionary = DataManager.get_item(item_id)
		var init_qty: int = int(item_data.get("initial_qty", 0))
		if init_qty > 0:
			inventory[String(item_id)] = init_qty


func can_player_move() -> bool:
	return ui_mode == GameConstants.UIMode.EXPLORE


func set_ui_mode(mode: GameConstants.UIMode) -> void:
	ui_mode = mode
	if mode == GameConstants.UIMode.EXPLORE:
		_commission_source = ""


func set_current_room(room_id: String) -> void:
	if current_room_id != room_id:
		player_position = []
	current_room_id = room_id
	var puzzle: Dictionary = DataManager.get_room(room_id).get("wind_puzzle", {})
	if not puzzle.is_empty() and has_flag(puzzle.bridge.legacy_flag):
		flags[puzzle.bridge.flag] = true
	_emit_state_changed()


func get_leader_id() -> String:
	return party_ids[0] if not party_ids.is_empty() else "raine"


func get_follower_id() -> String:
	return party_ids[1] if party_ids.size() > 1 else ""


func get_inspect_count(interactable_id: String) -> int:
	return int(inspect_counts.get(interactable_id, 0))


func has_explored(interactable_id: String) -> bool:
	return get_inspect_count(interactable_id) > 0


func has_flag(flag_name: String) -> bool:
	return bool(flags.get(flag_name, false))


func set_flag(flag_name: String, value: bool = true) -> void:
	_write_flag(flag_name, value)
	_emit_state_changed()


func _write_flag(key: String, value: bool) -> void:
	var rules: Dictionary = DataManager.battle_rules.growth
	var granted: bool = value and not has_flag(key)
	var reward: int = int(rules.quest_exp.get(key, 0))
	var before: Dictionary = _growth_snapshot() if reward > 0 and value != has_flag(key) else {}
	flags[key] = value
	if granted:
		_announce_ex(key)
		_camp_event("flag", key)
	if not before.is_empty():
		_apply_levels(before)
		if granted:
			var message: String = "研习开放  ·  +%d EXP  ·  按 B 分配技艺点" if key == rules.unlock_flag else "委托完成  ·  全队 +%d EXP"
			EventBus.toast_requested.emit(message % reward, GameConstants.TOAST_EXP)
	if granted and key in rules.point_flags:
		EventBus.toast_requested.emit("全员技艺点 +1  ·  %s" % ("按 B 研习" if has_flag(rules.unlock_flag) else "交印后可研习"), GameConstants.TOAST_POINT)


func _announce_ex(key: String) -> void:
	for actor: String in party_ids:
		var hero: Dictionary = DataManager.characters[actor]
		for id: String in hero.get("ex_skills", []):
			var skill: Dictionary = DataManager.skills[id]
			if skill.unlock_flag == key and key in progression(actor).completed:
				EventBus.toast_requested.emit("%s 习得 EX「%s」" % [hero.name, skill.name], GameConstants.TOAST_INFO)


func journey_progress() -> Dictionary:
	var story: Dictionary = DataManager.journey
	var marks: Dictionary = story.get("milestones", {})
	var completed: Array[String] = []
	var papers: Array[Dictionary] = []
	var chapters: Array[Dictionary] = []
	var reached: int = -1
	for id: String in story.get("route", []):
		if not marks.has(id):
			break
		var mark: Dictionary = marks[id]
		if mark.get("on_arrival", false) and not has_flag(mark.steps.front().flag):
			break
		for step: Dictionary in mark.steps:
			chapters.append({"id": id, "title": mark.title, "step": step})
			if has_flag(step.flag):
				reached = chapters.size() - 1
	var goal: String = ""
	var cursor: Dictionary = {}
	for index: int in chapters.size():
		cursor = chapters[index]
		var current: Dictionary = marks[cursor.id]
		if index > reached:
			if cursor.step.flag == current.steps.front().flag:
				goal = current.start
			break
		goal = cursor.step.goal
		for paper: Dictionary in cursor.step.papers:
			var copy: Dictionary = paper.duplicate(true)
			copy.chapter = cursor.title
			papers.append(copy)
		if cursor.step.flag == current.steps.back().flag:
			completed.append(cursor.id)
	return {"current": cursor.get("id", ""), "title": cursor.get("title", ""),
		"goal": goal, "completed": completed, "papers": papers}


func commission_day() -> int:
	return floori(world_minutes / GameConstants.DAY_MINUTES)


func is_commission_contact(id: String) -> bool:
	var rules: Dictionary = DataManager.journey.commissions
	if id != rules.board and id not in rules.contacts:
		return false
	if DataManager.get_interactable(id).room != current_room_id:
		return false
	if id in DataManager.town.residents():
		var shift: Dictionary = DataManager.town.period(id, day_minute())
		return not shift.is_empty() and not shift.get("home", false)
	return true


func open_commissions(id: String) -> bool:
	if not can_player_move() or not is_commission_contact(id):
		return false
	_commission_source = id
	EventBus.journal_toggle_requested.emit(GameConstants.QUEST_TAB)
	if ui_mode != GameConstants.UIMode.JOURNAL:
		_commission_source = ""
	return at_commission_board()


func at_commission_board() -> bool:
	return ui_mode == GameConstants.UIMode.JOURNAL and is_commission_contact(_commission_source)


func accept_commission(id: String) -> bool:
	if _emitting_state_changed or not at_commission_board() or not _board.accept(id, commission_day()):
		return false
	if _tracked_quest.is_empty():
		_tracked_quest = id
	_emit_state_changed()
	EventBus.commission_changed.emit()
	return true


func claim_commission(id: String) -> bool:
	if _emitting_state_changed or not at_commission_board():
		return false
	var reward: int = _board.claim(id, commission_day(), inventory, _take_item)
	if reward <= 0:
		return false
	gold += reward
	_emit_state_changed()
	EventBus.commission_changed.emit()
	EventBus.toast_requested.emit("委托报酬  +%d G" % reward, GameConstants.TOAST_GOLD)
	return true


func quest_log(board: bool = false) -> Dictionary:
	var logbook: Dictionary = {}
	if not board:
		logbook = QuestLog.entries(journey_progress(), DataManager.journey.quests, flags, inventory, DataManager.characters)
		for actor: String in party_ids:
			var hero: Dictionary = DataManager.get_character(actor)
			var growth: Dictionary = progression(actor)
			if not growth.unlocked or not hero.has("ex_quest"):
				continue
			var abilities: PackedStringArray = []
			for skill: String in hero.ex_skills:
				abilities.append(DataManager.get_skill(skill).name)
			logbook["ex_" + actor] = {
				"title": hero.quest_title, "kind": hero.name + " · EX", "done": growth.objective.is_empty(),
				"goal": growth.objective.get("goal", "两招 EX 均已习得"),
				"progress": "%d / %d 步" % [growth.completed.size(), hero.ex_quest.size()],
				"note": "到达后按 Z 调查。第一招自动装备，第二招可在技艺研习中替换。",
				"reward": "、".join(abilities), "reward_icons": hero.ex_skills.duplicate(),
			}
		if has_flag(GameConstants.SIGNED_PASS):
			var region: String = DataManager.rooms[current_room_id].region
			_add_forge_tasks(logbook, region)
			var has_battles: bool = false
			for room: Dictionary in DataManager.rooms.values():
				if room.region == region and not room.get("encounters", []).is_empty():
					has_battles = true
					break
			for id: String in DataManager.items:
				var item: Dictionary = DataManager.items[id]
				if not item.has("awakening"):
					continue
				var count: int = _weapon_trials.get(id, 0)
				var forged: bool = _enhancements.get(id, 0) == 3
				if count or (forged and item.awakening.steps[0].region == region and (has_battles or item.awakening.steps[0].has("object"))):
					logbook["weapon_" + id] = QuestLog.weapon_entry(item, count, forged and equipped.has(id))
	logbook.merge(_board.entries(commission_day(), inventory, board))
	for id: String in logbook:
		logbook[id].tracked = id == _tracked_quest and not logbook[id].done
	return logbook


func _add_forge_tasks(logbook: Dictionary, region: String) -> void:
	for keeper: String in DataManager.shops:
		var shop: Dictionary = DataManager.shops[keeper]
		if not shop.has("lesson"):
			continue
		var home: String = DataManager.rooms[DataManager.interactables[keeper].room].region
		var done: bool = home in _crafts
		var lesson_seen: bool = get_inspect_count(shop.lesson) > 0
		if home != region and not done and not lesson_seen:
			continue
		var craft: String = Reforge.stage(DataManager.battle_rules.reforge, home).name
		var goal: String = "到%s查看%s" % [shop.name, DataManager.interactables[shop.lesson].display_name]
		if lesson_seen:
			goal = "在%s用旧武器完成首次重铸" % shop.name
		logbook["forge_" + home] = {
			"title": craft + "第一炉", "kind": "工艺", "done": done,
			"goal": "已学会%s重铸" % craft if done else goal, "note": shop.caption,
			"progress": "%d / 2 步" % [2 if done else int(lesson_seen)],
			"reward": "首炉免费，之后在各地铁匠铺都能使用%s工艺。" % craft,
		}


func tracked_goal() -> String:
	if _tracked_quest.is_empty():
		return ""
	var entry: Dictionary = quest_log().get(_tracked_quest, {})
	return entry.goal if entry.get("tracked", false) else ""


func track_quest(id: String) -> bool:
	if ui_mode != GameConstants.UIMode.JOURNAL or _emitting_state_changed:
		return false
	var entry: Dictionary = quest_log().get(id, {})
	if entry.is_empty() or entry.done:
		return false
	_tracked_quest = "" if entry.tracked else id
	_emit_state_changed()
	return true


func room_hint() -> String:
	var room: Dictionary = DataManager.get_room(current_room_id)
	for marker: Dictionary in room.get("encounters", []):
		var lure: Dictionary = DataManager.encounters[marker.id].get("lure", {})
		if not lure.is_empty():
			return _lure_hint(marker.id, lure)
	return room_guidance().text


func room_guidance() -> Dictionary:
	var room: Dictionary = DataManager.get_room(current_room_id)
	for hint: Dictionary in room.get("hints", []):
		if evaluate_condition(hint.condition, ""):
			return hint
	return {"text": room.get("subtitle", "")}


func wind_direction(dial_id: String) -> int:
	var dial: Dictionary = DataManager.get_interactable(dial_id).get("wind_dial", {})
	if dial.is_empty():
		return -1
	return (GameConstants.WIND_DIRECTIONS.find(dial.initial) + get_inspect_count(dial_id)) % GameConstants.WIND_DIRECTIONS.size()


func turn_wind_dial(dial_id: String) -> bool:
	var obj: Dictionary = DataManager.get_interactable(dial_id)
	if not can_player_move() or not obj.has("wind_dial") or obj.room != current_room_id:
		return false
	var puzzle: Dictionary = DataManager.get_room(current_room_id).wind_puzzle
	inspect_counts[dial_id] = get_inspect_count(dial_id) + 1
	EventBus.sfx_requested.emit("wind_dial", -6.0)
	for rule: Dictionary in puzzle.rules:
		var matches: bool = true
		for key: String in rule.directions:
			if GameConstants.WIND_DIRECTIONS[wind_direction(key)] != rule.directions[key]:
				matches = false
				break
		if matches and not has_flag(rule.actions[0].key):
			apply_actions_batch(rule.actions)
			if rule.actions[0].key == puzzle.bridge.flag:
				EventBus.sfx_requested.emit("bridge", -4.0)
			return true
	_emit_state_changed()
	return true


func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


func _is_weapon(id: String) -> bool:
	return DataManager.get_item(id).get("passive", {}).get("slot") == GameConstants.SLOT_WEAPON


func shop_entries(keeper: String, action: GameConstants.ShopAction) -> Array[String]:
	var shop: Dictionary = DataManager.get_shop(keeper)
	var ids: Array[String] = []
	if shop.is_empty():
		return ids
	if action == GameConstants.ShopAction.REST and shop.rest:
		for wake: int in DataManager.town.wake_times:
			ids.append("")
	elif action == GameConstants.ShopAction.REFORGE:
		if not _reforge_target(keeper).is_empty():
			for id: String in inventory:
				if _is_weapon(id):
					ids.append(id)
	elif action == GameConstants.ShopAction.SERVICE and shop.get("forge", false):
		for id: String in inventory:
			if _is_weapon(id):
				ids.append(id)
		if ids.is_empty():
			for id: String in shop.goods:
				if _is_weapon(id):
					ids.append(id)
	elif action == GameConstants.ShopAction.ALCHEMY and shop.has("alchemy"):
		ids.assign(shop.alchemy.keys())
	elif action == GameConstants.ShopAction.SERVICE and shop.has("service"):
		ids.assign(shop.service.offers.keys())
	elif action in [GameConstants.ShopAction.BUY, GameConstants.ShopAction.SELL]:
		ids.assign(shop.goods)
		for shelf: Array in shop.get("shelves", []):
			ids.append_array(shelf)
	return ids


func forge_pairs(keeper: String) -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	if not DataManager.get_shop(keeper).get("forge", false) or not shop_open(keeper):
		return pairs
	if DataManager.get_interactable(keeper).get("room") != current_room_id:
		return pairs
	var weapons: Array[String] = []
	for id: String in inventory:
		if not _is_weapon(id) or get_item_count(id) < 1:
			continue
		for other: String in weapons:
			if DataManager.items[id].passive.weapon_type != DataManager.items[other].passive.weapon_type:
				continue
			var a: int = _enhancements.get(other, 0)
			var b: int = _enhancements.get(id, 0)
			if a != b:
				pairs.append({"left": other, "right": id, "a": a, "b": b, "alternate": other in _tempered or id in _tempered})
		weapons.append(id)
	return pairs


func transfer_forge(keeper: String, quote: Dictionary) -> bool:
	if ui_mode != GameConstants.UIMode.SHOP or _active_battle != null or _emitting_state_changed:
		return false
	if quote not in forge_pairs(keeper):
		return false
	_set_forge_rank(quote.left, quote.b, quote.alternate)
	_set_forge_rank(quote.right, quote.a, quote.alternate)
	_emit_state_changed()
	EventBus.sfx_requested.emit("equip", -6.0)
	EventBus.shop_transaction_completed.emit()
	return true


func _set_forge_rank(id: String, level: int, alternate: bool) -> void:
	if level > 0:
		_enhancements[id] = level
	else:
		_enhancements.erase(id)
	_tempered.erase(id)
	if level == 3 and alternate:
		_tempered.append(id)


func _reforge_target(keeper: String) -> Dictionary:
	var shop: Dictionary = DataManager.shops.get(keeper, {})
	if not shop.get("forge", false) or not shop_open(keeper) or not has_flag(GameConstants.SIGNED_PASS):
		return {}
	if DataManager.interactables[keeper].room != current_room_id:
		return {}
	var local: String = ""
	if shop.has("lesson") and get_inspect_count(shop.lesson) > 0:
		local = DataManager.rooms[current_room_id].region
	return Reforge.target(DataManager.battle_rules.reforge, _crafts, local)


func _reforge_quote(keeper: String, id: String) -> Dictionary:
	var row: Dictionary = _reforge_target(keeper)
	if row.is_empty() or not inventory.has(id) or not _is_weapon(id):
		return {}
	var offer: Dictionary = Reforge.quote(item_info(id), row, row.region not in _crafts)
	var quote: Dictionary = _offer_quote(offer)
	if quote.after <= quote.before:
		quote.reason = "当前工艺无法再提升这件武器。"
	return quote


func _forge_quote(id: String) -> Dictionary:
	if not _is_weapon(id):
		return {}
	var level: int = _enhancements.get(id, 0)
	var steps: Array = DataManager.battle_rules.forge
	var material: String = DataManager.battle_rules.field_loot.material
	var cost: Dictionary = steps[level] if level < steps.size() else {"material": 0, "price": 0}
	var reason: String = ""
	if not inventory.has(id):
		reason = "先买入武器，或去野外寻找。"
	elif level >= steps.size():
		reason = "已强化至最高等级。"
	elif get_item_count(material) < cost.material:
		reason = "还差 %d 份%s。" % [cost.material - get_item_count(material), DataManager.get_item(material).name]
	elif gold < cost.price:
		reason = "还差 %d G。" % (cost.price - gold)
	return {"reason": reason, "price": int(cost.price), "costs": {material: int(cost.material)},
		"level": level, "max": steps.size()}


func _offer_quote(offer: Dictionary) -> Dictionary:
	if offer.is_empty():
		return {}
	offer["reason"] = ""
	for id: String in offer.costs:
		var missing: int = int(offer.costs[id]) - get_item_count(id)
		if missing > 0:
			offer.reason = "还差 %d 份%s。" % [missing, DataManager.get_item(id).name]
			break
	for id: String in offer.get("items", {}):
		if DataManager.get_item(id).has("passive") and inventory.has(id):
			offer.reason = "这件装备已拥有。"
	if offer.has("survey"):
		var known: Array = known_weaknesses.get(offer.survey, [])
		for tag: String in DataManager.get_enemy(offer.survey).weaknesses:
			if tag not in known:
				offer["reveal"] = tag
				break
		if not offer.has("reveal"):
			offer.reason = "已经掌握全部弱点。"
	if offer.has("restore"):
		offer["recovery"] = {}
		for actor: String in party_ids:
			if not vitals.has(actor):
				continue
			var stats: Dictionary = progression(actor).stats
			var hp: int = mini(stats.max_hp, vitals[actor].hp + offer.restore.hp)
			var sp: int = mini(stats.max_sp, vitals[actor].sp + offer.restore.sp)
			if hp > vitals[actor].hp or sp > vitals[actor].sp:
				offer.recovery[actor] = {"hp": hp, "sp": sp}
		if offer.recovery.is_empty():
			offer.reason = "全队 HP 和 SP 已满。"
	if not offer.reason and gold < offer.price:
		offer.reason = "还差 %d G。" % (offer.price - gold)
	return offer


func _alchemy_quote(recipe: Dictionary) -> Dictionary:
	if recipe.is_empty():
		return {}
	var id: String = recipe.product
	var item: Dictionary = item_info(id)
	recipe["name"] = item.name
	if recipe.has("catalyst") and inventory.has(recipe.catalyst):
		recipe.price = ceili(recipe.price * DataManager.get_item(recipe.catalyst).catalyst_rate)
	var quote: Dictionary = _offer_quote(recipe)
	if progression(get_leader_id()).stats.level < recipe.required_level:
		quote.reason = "队伍达到 Lv.%d 后开放。" % recipe.required_level
	if recipe.has("tier"):
		var grades: Array = DataManager.battle_rules.field_loot.grades
		var grade: Dictionary = grades[recipe.tier]
		var prior: int = _grades.get(id, 0) if inventory.has(id) else -1
		quote.name = "%s·%s" % [grade.name, item.name]
		quote["value"] = int(item.base_value) + int(grade.bonus) + int(item.enhancement)
		if prior >= recipe.tier:
			quote.reason = "已有同等或更高品质。"
		elif prior + 1 < recipe.tier:
			quote.reason = "先炼成%s·%s。" % [grades[prior + 1].name, item.name]
	return quote


func shop_quote(keeper: String, item_id: String, action: GameConstants.ShopAction) -> Dictionary:
	var shop: Dictionary = DataManager.get_shop(keeper)
	if not shop_open(keeper) or DataManager.get_interactable(keeper).get("room") != current_room_id:
		return {}
	if action == GameConstants.ShopAction.REST:
		if shop.get("rest", false) and item_id.is_empty():
			return {"price": 0, "reason": ""}
		return {}
	if action == GameConstants.ShopAction.REFORGE:
		return _reforge_quote(keeper, item_id)
	if action == GameConstants.ShopAction.ALCHEMY:
		return _alchemy_quote(shop.get("alchemy", {}).get(item_id, {}))
	if action == GameConstants.ShopAction.SERVICE:
		if shop.get("forge", false):
			return _forge_quote(item_id)
		return _offer_quote(shop.service.offers.get(item_id, {})) if shop.has("service") else {}
	if action not in [GameConstants.ShopAction.BUY, GameConstants.ShopAction.SELL] or item_id not in shop_entries(keeper, action):
		return {}
	var item: Dictionary = DataManager.get_item(item_id)
	var price: int = int(item.price)
	var reason: String = ""
	if action == GameConstants.ShopAction.SELL:
		price = floori(price * float(shop.resale))
		if get_item_count(item_id) < 1:
			reason = "行囊中没有这件商品。"
		elif equipped.has(item_id):
			reason = "正在佩戴，请先在行囊中卸下。"
	elif item.has("passive") and get_item_count(item_id) > 0:
		reason = "这件装备已拥有。"
	elif gold < price:
		reason = "还差 %d G。" % (price - gold)
	return {"price": price, "reason": reason}


func trade(keeper: String, item_id: String, action: GameConstants.ShopAction, wake_index: int = 0) -> bool:
	if ui_mode != GameConstants.UIMode.SHOP or _active_battle != null or _emitting_state_changed:
		return false
	var quote: Dictionary = shop_quote(keeper, item_id, action)
	if quote.is_empty() or not String(quote.reason).is_empty():
		return false
	var cue: String = "coin"
	match action:
		GameConstants.ShopAction.REST:
			if wake_index < 0 or wake_index >= DataManager.town.wake_times.size():
				return false
			cue = "heal"
			var target: int = DataManager.town.wake_times[wake_index]
			var advance: int = target - day_minute()
			if advance <= 0:
				advance += GameConstants.DAY_MINUTES
			world_minutes = floorf(world_minutes) + advance
			_camp_event("trade", "rest")
			for actor: String in party_ids:
				var stats: Dictionary = progression(actor).stats
				vitals[actor] = {"hp": int(stats.max_hp), "sp": int(stats.max_sp)}
		GameConstants.ShopAction.SERVICE, GameConstants.ShopAction.ALCHEMY, GameConstants.ShopAction.REFORGE:
			for material: String in quote.costs:
				_take_item(material, quote.costs[material])
			gold -= int(quote.price)
			if action == GameConstants.ShopAction.REFORGE:
				cue = "forge"
				if quote.free:
					_crafts.append(quote.region)
				_reforged[item_id] = quote.region
			elif quote.has("product"):
				var id: String = quote.product
				if action == GameConstants.ShopAction.ALCHEMY:
					cue = "alchemy"
					_board.record(CommissionBoard.CRAFT, id)
				if quote.has("tier"):
					inventory[id] = 1
					if quote.tier > 0:
						_grades[id] = int(quote.tier)
				else:
					inventory[id] = get_item_count(id) + 1
			elif quote.has("level"):
				cue = "forge"
				_enhancements[item_id] = quote.level + 1
			elif quote.has("reveal"):
				known_weaknesses.get_or_add(quote.survey, []).append(quote.reveal)
			elif quote.has("recovery"):
				vitals.merge(quote.recovery, true)
			else:
				for id: String in quote.items:
					inventory[id] = get_item_count(id) + int(quote.items[id])
		GameConstants.ShopAction.BUY:
			gold -= int(quote.price)
			inventory[item_id] = get_item_count(item_id) + 1
			if inventory[item_id] >= 2 and DataManager.items[item_id].category == "料理":
				_camp_event("trade", "food_pair")
		GameConstants.ShopAction.SELL:
			gold += int(quote.price)
			_take_item(item_id, 1)
	_emit_state_changed()
	if action == GameConstants.ShopAction.REST:
		EventBus.town_minute_changed.emit(day_minute())
	EventBus.sfx_requested.emit(cue, -6.0)
	EventBus.shop_transaction_completed.emit()
	return true


func progression(actor: String, additional_exp: int = 0) -> Dictionary:
	var hero: Dictionary = DataManager.get_character(actor)
	if hero.is_empty():
		return {}
	return HeroGrowth.progress(hero, DataManager.battle_rules.growth, party_exp + additional_exp, flags)


func study_plan(actor: String) -> Dictionary:
	if actor not in party_ids:
		return {}
	return HeroGrowth.plan(DataManager.get_character(actor), DataManager.skills, DataManager.battle_rules.growth, progression(actor), training.get(actor, {}))


func set_study(actor: String, ranks: Dictionary, worn: Array, selections: Dictionary = {}) -> bool:
	if actor not in party_ids or ui_mode not in [GameConstants.UIMode.JOURNAL, GameConstants.UIMode.EXPLORE]:
		return false
	var growth: Dictionary = progression(actor)
	if not growth.unlocked:
		return false
	var source: Dictionary = training.get(actor, {}).duplicate(true)
	if source.has("active") and not selections.has("active"):
		for id: Variant in ranks:
			if not source.ranks.has(id) and DataManager.skills.has(id) and id not in source.active and source.active.size() < DataManager.battle_rules.growth.active_slots:
				source.active.append(id)
	source.merge(selections, true)
	source["ranks"] = ranks
	source["worn"] = worn
	var build: Dictionary = HeroGrowth.plan(DataManager.get_character(actor), DataManager.skills, DataManager.battle_rules.growth, growth, source)
	for key: Variant in selections:
		if key not in ["active", "alternate", "ex"] or build[key] != selections[key]:
			return false
	if build.ranks != ranks or build.worn != worn:
		return false
	training[actor] = _training_record(build)
	_emit_state_changed()
	return true


func _training_record(build: Dictionary) -> Dictionary:
	return {"ranks": build.ranks, "worn": build.worn, "active": build.active, "alternate": build.alternate, "ex": build.ex}


func switch_temper(item_id: String) -> bool:
	if ui_mode not in [GameConstants.UIMode.JOURNAL, GameConstants.UIMode.EXPLORE] or _active_battle != null:
		return false
	if _enhancements.get(item_id, 0) != 3 or not equipped.has(item_id) or not _is_weapon(item_id):
		return false
	if item_id in _tempered:
		_tempered.erase(item_id)
	else:
		_tempered.append(item_id)
	EventBus.sfx_requested.emit("equip", -6.0)
	_emit_state_changed()
	return true


func equip(item_id: String, wearer_id: String, second: bool = false) -> bool:
	if ui_mode not in [GameConstants.UIMode.JOURNAL, GameConstants.UIMode.EXPLORE]:
		return false
	if not _assign_equipment(item_id, wearer_id, true, second):
		return false
	EventBus.sfx_requested.emit("equip", -6.0)
	_emit_state_changed()
	return true


func _assign_equipment(item_id: String, wearer_id: String, replace: bool = true, second: bool = false) -> bool:
	var passive: Dictionary = DataManager.get_item(item_id).get("passive", {})
	if passive.is_empty() or get_item_count(item_id) <= 0:
		return false
	if wearer_id.is_empty():
		equipped.erase(item_id)
		secondary.erase(item_id)
		return true
	if not _fits(wearer_id, passive, second):
		return false
	var other: String = equipped_item(wearer_id, passive.slot, second)
	if other:
		if not replace:
			return false
		equipped.erase(other)
		secondary.erase(other)
	secondary.erase(item_id)
	if second:
		secondary.append(item_id)
	equipped[item_id] = wearer_id
	return true


func consume_item(item_id: String, qty: int = 1) -> bool:
	if not _take_item(item_id, qty):
		return false
	_emit_state_changed()
	return true


func _take_item(item_id: String, qty: int) -> bool:
	var current: int = get_item_count(item_id)
	if qty <= 0 or current < qty:
		return false
	var remaining: int = current - qty
	if remaining <= 0:
		inventory.erase(item_id)
		equipped.erase(item_id)
		secondary.erase(item_id)
		_grades.erase(item_id)
		_enhancements.erase(item_id)
		_tempered.erase(item_id)
	else:
		inventory[item_id] = remaining
	return true


func get_region_progress(region_id: String) -> int:
	return clampi(int(region_progress.get(region_id, 0)), 0, 100)


func get_explored_count_in_room(room_id: String) -> int:
	var count: int = 0
	for item in DataManager.get_interactables_in_room(room_id):
		if has_explored(String(item.get("id", ""))):
			count += 1
	return count


func _unlock_skit(id: String, quiet: bool = false) -> void:
	if not DataManager.skits.has(id) or id in unlocked_skits:
		return
	unlocked_skits.append(id)
	if not quiet:
		EventBus.toast_requested.emit("营火剧场解锁   [H] 观看\n《%s》" % DataManager.skits[id].title, GameConstants.TOAST_SKIT)


func _camp_event(kind: String, value: String = "") -> void:
	for id: String in DataManager.skits:
		var gate: Dictionary = DataManager.skits[id].get("unlock", {})
		if gate.is_empty() or id in unlocked_skits:
			continue
		if kind == "restore":
			if gate.has("flag") and has_flag(gate.flag):
				_unlock_skit(id, true)
			elif gate.has("inspect") and not gate.has("requires_flag") and has_explored(gate.inspect):
				_unlock_skit(id, true)
		elif gate.get(kind) == value and (not gate.has("requires_flag") or has_flag(gate.requires_flag)):
			_unlock_skit(id)


func get_unwatched_skits() -> Array[String]:
	var result: Array[String] = []
	for sid in unlocked_skits:
		if sid not in watched_skits:
			result.append(sid)
	return result


func mark_skit_watched(skit_id: String) -> void:
	if skit_id != "" and skit_id not in watched_skits:
		watched_skits.append(skit_id)
		_emit_state_changed()


func get_party_path_actions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for char_id: String in party_ids:
		var ch: Dictionary = DataManager.get_character(char_id)
		var pa_id: String = String(ch.get("path_action_id", ""))
		if pa_id == "":
			continue
		var pa: Dictionary = DataManager.get_path_action(pa_id)
		if not pa.is_empty():
			pa["portrait"] = ch.portrait
			pa["actor_name"] = String(ch.get("name", char_id))
			result.append(pa)
	return result


func _quest_here(id: String) -> bool:
	for actor: String in party_ids:
		if progression(actor).objective.get("object") == id:
			return true
	return false


func _tale_here(target: String) -> String:
	for id: String in DataManager.journey.quests:
		var quest: Dictionary = DataManager.journey.quests[id]
		if not quest.has("companion") or not has_flag(quest.unlock_flag) or quest.companion not in party_ids:
			continue
		var index: int = QuestLog.tale_index(quest, flags)
		if index < quest.steps.size() and quest.steps[index].object == target:
			return id
	return ""


func _tale_dialogue(id: String, target: String) -> Dictionary:
	var quest: Dictionary = DataManager.journey.quests[id]
	var index: int = QuestLog.tale_index(quest, flags)
	var step: Dictionary = quest.steps[index]
	var choices: Array = []
	for branch: Dictionary in step.get("choices", []):
		choices.append({
			"label": branch.label, "lines": branch.lines.duplicate(true),
			"actions": [{"type": GameConstants.EFFECT_SET_FLAG, "key": branch.flag}]
		})
	return {
		"id": target, "display_name": quest.title, "stage_index": index, "total_stages": quest.steps.size(),
		"tale": id, "entry": {
			"lines": step.lines.duplicate(true), "choices": choices,
			"actions": [{"type": GameConstants.EFFECT_SET_FLAG, "key": step.flag}]
		}
	}


func _milestone_title(entry: Dictionary) -> String:
	for effect: Dictionary in entry.get("actions", []):
		if effect.type != GameConstants.EFFECT_SET_FLAG or has_flag(effect.key):
			continue
		for mark: Dictionary in DataManager.journey.milestones.values():
			for step: Dictionary in mark.steps:
				if step.flag == effect.key:
					return mark.title
	return ""


func get_interactable_summary(interactable_id: String) -> Dictionary:
	var data: Dictionary = DataManager.get_interactable(interactable_id)
	var entries: Array = data.get("default", [])
	var total: int = maxi(entries.size(), 1)
	var count: int = get_inspect_count(interactable_id)
	var exhausted: bool = count >= total
	var chapter: String = ""
	if not entries.is_empty():
		var active: Dictionary = entries[_default_stage(entries, interactable_id)]
		chapter = _milestone_title(active)
		if not chapter.is_empty() or active.get("condition", {}).has("has_item"):
			exhausted = false
	var display_name: String = data.get("display_name", interactable_id)
	var shift: Dictionary = DataManager.town.period(interactable_id, day_minute())
	if not shift.is_empty() and shift.room == current_room_id:
		display_name += " · " + String(shift.task)
	var variant: Dictionary = data.get("sprite_variant", {})
	if not variant.is_empty() and not entries.is_empty() and entries[0].has("choices"):
		var guard: Dictionary = entries[0].get("condition", {})
		if guard.get("flag") == variant.flag and not guard.get("equals", true):
			exhausted = has_flag(variant.flag)
	if not variant.is_empty() and has_flag(variant.flag):
		display_name = variant.get("display_name", display_name)
	if data.has("wind_dial"):
		var puzzle: Dictionary = DataManager.get_room(data.room).wind_puzzle
		display_name += " · 朝%s（顺时针旋转）" % puzzle.labels[wind_direction(interactable_id)]
		exhausted = has_flag(puzzle.bridge.flag)
	var tale: String = ""
	if (data.has("quest") and _quest_here(interactable_id)) or _inspection_weapon(interactable_id):
		exhausted = false
		display_name += " · EX"
	elif not shift.get("home", false) and not _board.inspection_job(interactable_id).is_empty():
		exhausted = false
		display_name += " · 委托"
	else:
		tale = _tale_here(interactable_id)
		if not tale.is_empty():
			exhausted = false
			display_name += " · " + String(DataManager.characters[DataManager.journey.quests[tale].companion].name)
	var pa_dict: Dictionary = data.get("path_actions", {})
	var available_actions: Array[String] = []
	if is_commission_contact(interactable_id):
		available_actions.append(CommissionBoard.MENU_NAME)
	for pa in get_party_path_actions():
		var pa_id: String = String(pa.get("id", ""))
		if pa_dict.has(pa_id):
			available_actions.append(String(pa.get("name", pa_id)))
	return {
		"id": interactable_id,
		"display_name": display_name,
		"inspect_count": count,
		"total_stages": total,
		"has_explored": count > 0,
		"is_exhausted": exhausted,
		"chapter": chapter,
		"tale": tale,
		"path_action_names": available_actions,
	}


func evaluate_condition(condition: Dictionary, interactable_id: String) -> bool:
	if condition.is_empty():
		return true
	var count: int = get_inspect_count(interactable_id)
	if condition.has("inspect_count_eq") and count != int(condition["inspect_count_eq"]):
		return false
	if condition.has("inspect_count_gte") and count < int(condition["inspect_count_gte"]):
		return false
	if condition.has("flag"):
		var expected: bool = bool(condition.get("equals", true))
		if has_flag(String(condition["flag"])) != expected:
			return false
	if condition.has("has_item") and get_item_count(condition.has_item) < 1:
		return false
	if condition.has("min_explored_objects"):
		if get_explored_count_in_room(current_room_id) < int(condition["min_explored_objects"]):
			return false
	return true


func _default_stage(entries: Array, interactable_id: String) -> int:
	for i: int in range(entries.size()):
		var candidate: Dictionary = entries[i]
		if evaluate_condition(candidate.get("condition", {}), interactable_id):
			return i
	return maxi(0, entries.size() - 1)


func resolve_default_interaction(interactable_id: String) -> Dictionary:
	var data: Dictionary = DataManager.get_interactable(interactable_id)
	if data.is_empty():
		return {}
	var entries: Array = data.get("default", [])
	if data.has("quest") and _quest_here(interactable_id):
		return {"id": interactable_id, "entry": data.quest, "display_name": data.display_name, "stage_index": 0, "total_stages": 1}
	var summary: Dictionary = get_interactable_summary(interactable_id)
	if not summary.tale.is_empty():
		return _tale_dialogue(summary.tale, interactable_id)
	var matched_idx: int = _default_stage(entries, interactable_id)
	var matched_entry: Dictionary = {} if entries.is_empty() else entries[matched_idx]
	var shift: Dictionary = DataManager.town.period(interactable_id, day_minute())
	var visit: Dictionary = DataManager.town.visit(interactable_id, day_minute())
	if not visit.is_empty():
		matched_entry = matched_entry.duplicate(true)
		var hint: String = "暂不接待。%s%s 再来敲门吧。" % ["明日 " if visit.tomorrow else "", TownSchedule.clock(visit.next)]
		if not visit.hosts.is_empty():
			var names: PackedStringArray = []
			for host: String in visit.hosts:
				names.append(String(DataManager.get_npc(host).name).split("·")[-1])
			hint = "、".join(names) + "在家。朝门口往前走，就可以进屋拜访。"
		matched_entry.lines.append({"speaker": "旁白", "portrait": "narrator", "mood": GameConstants.MOOD_NEUTRAL, "text": hint})
	if shift.has("remark") and shift.room == current_room_id:
		var npc: Dictionary = DataManager.get_npc(interactable_id)
		matched_entry = {"lines": [{"speaker": npc.name, "portrait": interactable_id.trim_prefix("npc_"), "mood": GameConstants.MOOD_HAPPY, "text": shift.remark}]}
	if not (shift.get("home", false) and shift.room == current_room_id):
		matched_entry = _commission_dialogue(interactable_id, matched_entry)
	return {
		"id": interactable_id,
		"display_name": summary.display_name,
		"entry": matched_entry,
		"chapter": summary.chapter,
		"stage_index": matched_idx,
		"total_stages": maxi(entries.size(), 1),
	}


func _commission_dialogue(target: String, entry: Dictionary) -> Dictionary:
	var id: String = _board.inspection_job(target)
	var messages: Array[String] = _board.followups(target, commission_day())
	if (id.is_empty() and messages.is_empty()) or entry.has("choices"):
		return entry
	var result: Dictionary = entry.duplicate(true)
	if not id.is_empty():
		var job: Dictionary = DataManager.journey.commissions.jobs[id]
		if job.get("replace_flavor", false) and not entry.has("actions"):
			result.lines.clear()
		result.lines.append_array(job.scene)
	if not messages.is_empty():
		var npc: Dictionary = DataManager.get_npc(target)
		for message: String in messages:
			result.lines.append({"speaker": npc.name, "portrait": target.trim_prefix("npc_"), "mood": GameConstants.MOOD_HAPPY, "text": message})
	return result


func resolve_path_action(interactable_id: String, action_id: String) -> Dictionary:
	var data: Dictionary = DataManager.get_interactable(interactable_id)
	var pa_meta: Dictionary = DataManager.get_path_action(action_id)
	var pa_map: Dictionary = data.get("path_actions", {})
	var display_name: String = String(data.get("display_name", interactable_id))
	var action_name: String = String(pa_meta.get("name", action_id))

	if not pa_map.has(action_id):
		return {
			"success": false,
			"lines": pa_meta.get("fallback_lines", []),
			"actions": [],
			"display_name": display_name,
			"action_name": action_name,
		}

	var spec: Dictionary = pa_map[action_id]
	var used_key: String = "%s::%s" % [interactable_id, action_id]
	if bool(path_action_used.get(used_key, false)):
		return {
			"success": false,
			"lines": [
				{
					"speaker": "旁白",
					"portrait": "narrator",
					"mood": GameConstants.MOOD_NEUTRAL,
					"text": "已经对『%s』执行过【%s】了，这里没有更多新发现了。" % [display_name, action_name],
				}
			],
			"actions": [],
			"display_name": display_name,
			"action_name": action_name,
		}

	var cost_item: String = String(spec.get("cost_item", ""))
	if cost_item != "":
		if get_item_count(cost_item) <= 0:
			var cost_info: Dictionary = DataManager.get_item(cost_item)
			var item_name: String = String(cost_info.get("name", cost_item))
			return {
				"success": false,
				"lines": [
					{
						"speaker": "希尔达",
						"portrait": "hilda",
						"mood": GameConstants.MOOD_SWEAT,
						"text": "想用【%s】需要消耗 1 份『%s』，不过背包里已经吃光啦！" % [action_name, item_name],
					}
				],
				"actions": [],
				"display_name": display_name,
				"action_name": action_name,
			}
		consume_item(cost_item, 1)

	path_action_used[used_key] = true
	return {
		"success": true,
		"lines": spec.get("lines", []),
		"actions": spec.get("actions", []),
		"display_name": display_name,
		"action_name": action_name,
	}


func _inspection_weapon(source: String) -> String:
	if not has_flag(GameConstants.SIGNED_PASS) or _active_battle != null or DataManager.interactables.get(source, {}).get("room") != current_room_id:
		return ""
	for id: String in equipped:
		if _enhancements.get(id, 0) != 3 or not DataManager.items[id].has("awakening"):
			continue
		var steps: Array = DataManager.items[id].awakening.steps
		var count: int = _weapon_trials.get(id, 0)
		if count < steps.size() and steps[count].get("object") == source:
			return id
	return ""


func _advance_weapon(id: String, feats: Array, source: String) -> void:
	if not has_flag(GameConstants.SIGNED_PASS) or not equipped.has(id) or _enhancements.get(id, 0) != 3:
		return
	var trial: Dictionary = DataManager.items[id].awakening
	var count: int = _weapon_trials.get(id, 0)
	if count >= trial.steps.size() or not QuestLog.trial_matches(trial.steps[count], DataManager.rooms[current_room_id].region, feats, source):
		return
	_weapon_trials[id] = count + 1
	var complete: bool = count + 1 == trial.steps.size()
	var message: String = "武器觉醒   EX · " + trial.name if complete else trial.title + "   " + trial.steps[count + 1].goal
	EventBus.toast_requested.emit(message, GameConstants.TOAST_INFO)


func record_default_inspection(interactable_id: String) -> void:
	for shop: Dictionary in DataManager.shops.values():
		if shop.get("lesson") == interactable_id and (DataManager.interactables[interactable_id].room != current_room_id or not has_flag(GameConstants.SIGNED_PASS) or _active_battle != null):
			return
	if DataManager.get_interactable(interactable_id).has("quest") and _quest_here(interactable_id):
		return
	var shift: Dictionary = DataManager.town.period(interactable_id, day_minute())
	if shift.get("home", false) and shift.room == current_room_id:
		return
	inspect_counts[interactable_id] = get_inspect_count(interactable_id) + 1
	_board.record(CommissionBoard.INSPECT, interactable_id)
	var weapon: String = _inspection_weapon(interactable_id)
	if weapon:
		_advance_weapon(weapon, ["inspect"], interactable_id)
	_camp_event("inspect", interactable_id)
	_emit_state_changed()


func apply_actions_batch(actions: Array) -> void:
	if actions.is_empty():
		return
	for raw: Variant in actions:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		_apply_single_action(raw as Dictionary)
	_emit_state_changed()


func _handover(action: Dictionary) -> void:
	var required: String = action.get("requires_flag", "")
	var completed: String = action.get("key", "")
	var item_id: String = action.get("id", "")
	if completed.is_empty() or has_flag(completed) or not has_flag(required):
		return
	var rewards: Array = action.get("rewards", [])
	if rewards.is_empty() or not _take_item(item_id, 1):
		return
	_write_flag(completed, true)
	for reward: Dictionary in rewards:
		_apply_single_action(reward)


func _apply_single_action(action: Dictionary) -> void:
	var eff_type: String = String(action.get("type", ""))
	match eff_type:
		GameConstants.EFFECT_HANDOVER:
			_handover(action)
		GameConstants.EFFECT_ADD_ITEM:
			var item_id: String = String(action.get("id", ""))
			var qty: int = int(action.get("qty", 1))
			if item_id != "" and qty > 0:
				inventory[item_id] = get_item_count(item_id) + qty
				var item_data: Dictionary = DataManager.get_item(item_id)
				if item_data.has("passive"):
					_assign_equipment(item_id, get_leader_id(), false)
				EventBus.item_received.emit(item_id, qty)
		GameConstants.EFFECT_ADD_GOLD:
			var amount: int = int(action.get("amount", 0))
			if amount != 0:
				gold = maxi(0, gold + amount)
				EventBus.toast_requested.emit("获得铜币：+%d G" % amount, GameConstants.TOAST_GOLD)
		GameConstants.EFFECT_UNLOCK_BOOK:
			var book_id: String = String(action.get("id", ""))
			if book_id != "" and book_id not in unlocked_books:
				unlocked_books.append(book_id)
				var book_data: Dictionary = DataManager.get_book(book_id)
				EventBus.toast_requested.emit(
					"收录藏书：《%s》（按 B 阅读）" % String(book_data.get("title", book_id)),
					GameConstants.TOAST_BOOK
				)
		GameConstants.EFFECT_UNLOCK_CODEX:
			var codex_id: String = String(action.get("id", ""))
			if codex_id != "" and codex_id not in unlocked_codex:
				unlocked_codex.append(codex_id)
				var entry: Dictionary = DataManager.get_codex_entry(codex_id)
				EventBus.toast_requested.emit(
					"解锁见闻录：%s" % String(entry.get("title", codex_id)),
					GameConstants.TOAST_CODEX
				)
		GameConstants.EFFECT_UNLOCK_SKIT:
			_unlock_skit(String(action.get("id", "")))
		GameConstants.EFFECT_ADD_MAP_PROGRESS:
			var region_id: String = String(action.get("region", GameConstants.DEFAULT_REGION_ID))
			var delta_val: int = int(action.get("amount", 0))
			var current: int = get_region_progress(region_id)
			if delta_val > 0 and current < 100:
				var next_val: int = mini(current + delta_val, 100)
				region_progress[region_id] = next_val
				EventBus.toast_requested.emit(
					"区域探索度 +%d%%（当前 %d%%）" % [next_val - current, next_val],
					GameConstants.TOAST_INFO
				)
		GameConstants.EFFECT_RECOVER_PARTY:
			if _active_battle == null:
				for actor: String in party_ids:
					vitals.erase(actor)
				EventBus.toast_requested.emit("全队 HP、SP 恢复", GameConstants.TOAST_INFO)
		GameConstants.EFFECT_SET_FLAG:
			var key: String = String(action.get("key", ""))
			if key != "":
				_write_flag(key, bool(action.get("value", true)))
		GameConstants.EFFECT_TOAST:
			var msg: String = String(action.get("text", ""))
			if msg != "":
				EventBus.toast_requested.emit(msg, GameConstants.TOAST_INFO)
		_:
			push_error("[GameState] Unknown action type: %s" % eff_type)


func _emit_state_changed() -> void:
	if _emitting_state_changed:
		return
	if not _tracked_quest.is_empty() and tracked_goal().is_empty():
		_tracked_quest = ""
	_emitting_state_changed = true
	EventBus.state_changed.emit()
	_emitting_state_changed = false


func capture_save(position: Vector2, facing: String) -> Dictionary:
	player_position = [position.x, position.y]
	player_facing = facing
	return to_save_dict()


func to_save_dict() -> Dictionary:
	return {
		"schema_version": GameConstants.SAVE_SCHEMA_VERSION,
		"current_room_id": current_room_id,
		"player_position": player_position.duplicate(),
		"player_facing": player_facing,
		"played_seconds": floori(played_seconds),
		"world_minutes": world_minutes,
		"party_ids": party_ids.duplicate(),
		"inspect_counts": inspect_counts.duplicate(true),
		"path_action_used": path_action_used.duplicate(true),
		"flags": flags.duplicate(true),
		"inventory": inventory.duplicate(true),
		"equipped": equipped.duplicate(),
		"secondary": secondary.duplicate(),
		"training": training.duplicate(true),
		"gold": gold,
		"party_exp": party_exp,
		"enhancements": _enhancements.duplicate(),
		"grades": _grades.duplicate(),
		"reforged": _reforged.duplicate(),
		"crafts": _crafts.duplicate(),
		"weapon_trials": _weapon_trials.duplicate(),
		"tempered": _tempered.duplicate(),
		"bestiary": _bestiary.duplicate(),
		"respawn_at": _respawn_at.duplicate(),
		"lure_counts": _lure_counts.duplicate(),
		"tracked_quest": _tracked_quest,
		"commissions": _board.snapshot(commission_day()),
		"vitals": vitals.duplicate(true),
		"known_weaknesses": known_weaknesses.duplicate(true),
		"region_progress": region_progress.duplicate(true),
		"unlocked_books": unlocked_books.duplicate(),
		"unlocked_codex": unlocked_codex.duplicate(),
		"unlocked_skits": unlocked_skits.duplicate(),
		"watched_skits": watched_skits.duplicate(),
	}


func from_save_dict(data: Dictionary) -> void:
	_reset_state()
	var room_id: String = str(data.get("current_room_id", GameConstants.DEFAULT_ROOM_ID))
	current_room_id = room_id if DataManager.rooms.has(room_id) else GameConstants.DEFAULT_ROOM_ID
	gold = maxi(0, _read_stat(data.get("gold"), GameConstants.DEFAULT_GOLD))
	played_seconds = maxf(0.0, _read_stat(data.get("played_seconds"), 0))
	var elapsed: Variant = data.get("world_minutes")
	if (elapsed is float or elapsed is int) and is_finite(elapsed) and elapsed >= 0.0 and elapsed < 1e12:
		world_minutes = float(elapsed)
	_board.restore(data.get("commissions"), commission_day())
	if data.get("tracked_quest") is String:
		_tracked_quest = data.tracked_quest
	if data.get("lure_counts") is Dictionary:
		for id: String in data.lure_counts:
			var lure: Dictionary = DataManager.get_encounter(id).get("lure", {})
			var count: Variant = data.lure_counts[id]
			if not lure.is_empty() and (count is int or count is float) and is_finite(count) and count > 0:
				_lure_counts[id] = int(minf(count, lure.wins))
	if data.get("respawn_at") is Dictionary:
		for id: String in data.respawn_at:
			var deadline: Variant = data.respawn_at[id]
			var delay: float = DataManager.get_encounter(id).get("respawn_minutes", 0)
			if (deadline is int or deadline is float) and is_finite(deadline) and delay > 0 and deadline > world_minutes:
				_respawn_at[id] = minf(deadline, world_minutes + delay)
	var xy: Variant = data.get("player_position")
	if room_id == current_room_id and xy is Array and xy.size() == 2:
		if (xy[0] is float or xy[0] is int) and (xy[1] is float or xy[1] is int):
			player_position = xy.duplicate()
	var facing: String = str(data.get("player_facing", ""))
	if GameConstants.FACING_VECTORS.has(facing):
		player_facing = facing

	var raw_party: Variant = data.get("party_ids", [])
	if typeof(raw_party) == TYPE_ARRAY and not (raw_party as Array).is_empty():
		party_ids.clear()
		for cid: Variant in raw_party as Array:
			if cid is String and DataManager.characters.has(cid) and cid not in party_ids:
				party_ids.append(cid)
	if party_ids.is_empty():
		party_ids = DataManager.get_initial_party_ids()

	if data.get("inspect_counts") is Dictionary:
		for k: String in (data["inspect_counts"] as Dictionary).keys():
			if DataManager.interactables.has(k):
				inspect_counts[k] = maxi(0, _read_stat(data.inspect_counts[k], 0))

	if data.get("path_action_used") is Dictionary:
		for key: String in data.path_action_used:
			var pair: PackedStringArray = key.split("::")
			if pair.size() == 2 and DataManager.get_interactable(pair[0]).get("path_actions", {}).has(pair[1]):
				path_action_used[key] = data.path_action_used[key] == true

	if data.get("flags") is Dictionary:
		for flag: String in data.flags:
			if data.flags[flag] is bool:
				flags[flag] = data.flags[flag]

	var version: int = _read_stat(data.get("schema_version"), 0)
	if version >= GameConstants.BATTLE_SAVE_VERSION:
		_restore_battle_data(data)
	if version >= GameConstants.SAVE_SCHEMA_VERSION and data.get("training") is Dictionary:
		for actor: String in party_ids:
			if data.training.get(actor) is Dictionary:
				var build: Dictionary = HeroGrowth.plan(DataManager.get_character(actor), DataManager.skills, DataManager.battle_rules.growth, progression(actor), data.training[actor])
				training[actor] = _training_record(build)

	if data.get("inventory") is Dictionary:
		inventory.clear()
		for item_id: String in (data["inventory"] as Dictionary).keys():
			var qty: int = _read_stat(data.inventory[item_id], 0)
			if DataManager.items.has(item_id) and qty > 0:
				inventory[item_id] = qty

	if has_flag(GameConstants.SIGNED_PASS):
		_restore_reforge(data)
	if has_flag(GameConstants.SIGNED_PASS) and data.get("weapon_trials") is Dictionary:
		for id: String in data.weapon_trials:
			var count: int = _read_stat(data.weapon_trials[id], 0)
			if count > 0 and count == data.weapon_trials[id] and DataManager.items.get(id, {}).has("awakening") and count <= DataManager.items[id].awakening.steps.size():
				_weapon_trials[id] = count
	if data.get("enhancements") is Dictionary:
		for id: String in data.enhancements:
			var level: int = _read_stat(data.enhancements[id], 0)
			if inventory.has(id) and level > 0 and level <= DataManager.battle_rules.forge.size() and _is_weapon(id):
				_enhancements[id] = level
	for id: String in _filter_valid_ids(data.get("tempered"), _enhancements):
		if _enhancements[id] == 3:
			_tempered.append(id)
	if data.get("grades") is Dictionary:
		for id: String in data.grades:
			var tier: int = _read_stat(data.grades[id], 0)
			if inventory.has(id) and tier > 0 and tier < DataManager.battle_rules.field_loot.grades.size() and DataManager.items[id].get("passive", {}).has("stat"):
				_grades[id] = tier

	var second: Array = data.secondary if version >= GameConstants.SAVE_SCHEMA_VERSION and data.get("secondary") is Array else []
	if version >= GameConstants.EQUIPMENT_SAVE_VERSION and data.get("equipped") is Dictionary:
		for item_id: String in data.equipped:
			if data.equipped[item_id] is String:
				_assign_equipment(item_id, data.equipped[item_id], false, item_id in second)

	if data.get("region_progress") is Dictionary:
		for region: String in data.region_progress:
			region_progress[region] = clampi(_read_stat(data.region_progress[region], 0), 0, 100)

	unlocked_books = _filter_valid_ids(data.get("unlocked_books", []), DataManager.books)
	unlocked_codex = _filter_valid_ids(data.get("unlocked_codex", []), DataManager.codex_entries)
	unlocked_skits = _filter_valid_ids(data.get("unlocked_skits", []), DataManager.skits)
	watched_skits = _filter_valid_ids(data.get("watched_skits", []), DataManager.skits)
	_restore_bestiary(data)
	_camp_event("restore")
	_emit_state_changed()


func _filter_valid_ids(raw_list: Variant, registry: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if typeof(raw_list) != TYPE_ARRAY:
		return result
	for entry: Variant in raw_list as Array:
		if entry is String and registry.has(entry) and entry not in result:
			result.append(entry)
	return result


func _restore_reforge(data: Dictionary) -> void:
	var stages: Array = DataManager.battle_rules.reforge
	if data.get("crafts") is Array:
		for row: Dictionary in stages:
			if row.region in data.crafts:
				_crafts.append(row.region)
	if data.get("reforged") is Dictionary:
		for id: String in data.reforged:
			var region: Variant = data.reforged[id]
			if region is String and region in _crafts and _is_weapon(id):
				var item: Dictionary = DataManager.items[id]
				if Reforge.base(item, Reforge.stage(stages, region)) > item.passive.value:
					_reforged[id] = region


func item_info(id: String) -> Dictionary:
	var item: Dictionary = DataManager.get_item(id)
	if not item.get("passive", {}).has("stat"):
		return item
	var grade: Dictionary = DataManager.battle_rules.field_loot.grades[_grades.get(id, 0)]
	var level: int = _enhancements.get(id, 0)
	item["enhancement"] = level
	if level > 0:
		item.name += " +%d" % level
	if item.passive.slot == GameConstants.SLOT_WEAPON:
		var region: String = _reforged.get(id, item.get("native", ""))
		var row: Dictionary = Reforge.stage(DataManager.battle_rules.reforge, region)
		item["craft"] = row.get("name", "")
		item["base_value"] = Reforge.base(item, row)
		item.passive.value = item.base_value
	item.passive.value = int(item.passive.value) + int(grade.bonus) + level
	item["quality"] = grade.name
	item["tier"] = _grades.get(id, 0)
	if item.has("affix"):
		item.affix["value"] = int(item.affix["values"][int(level >= 2)])
		item.description = item.affix.text % item.affix.value
	if item.has("awakening"):
		var count: int = _weapon_trials.get(id, 0)
		item["weapon_ex"] = count == item.awakening.steps.size()
		if item.weapon_ex:
			if level == 3:
				item.name += " EX"
			item["trial_hint"] = "已觉醒" if level == 3 else "已觉醒，恢复 +3 后生效"
		elif not has_flag(GameConstants.SIGNED_PASS):
			item["trial_hint"] = "西境关口署名后，将武器强化至 +3"
		else:
			item["trial_hint"] = ("" if level == 3 and equipped.has(id) else "装备 +3 后，") + item.awakening.steps[count].goal
	if level == 3:
		var paths: Array = GameConstants.TEMPER_PATHS[item.passive.weapon_type]
		var branch: int = int(id in _tempered)
		item["temper"] = paths[branch][0]
		item["other_path"] = paths[1 - branch][1]
		item.description += " · %s：%s" % [paths[branch][1], paths[branch][2]]
	return item


func _fits(actor: String, passive: Dictionary, second: bool) -> bool:
	if actor not in party_ids or passive.is_empty() or (second and passive.slot != GameConstants.SLOT_ACCESSORY):
		return false
	return passive.slot != GameConstants.SLOT_WEAPON or passive.weapon_type == DataManager.get_character(actor).weapon_type


func equipped_item(actor: String, slot: String, second: bool = false) -> String:
	for id: String in equipped:
		if equipped[id] == actor and (id in secondary) == second and DataManager.items[id].passive.slot == slot:
			return id
	return ""


func _worn(actor: String) -> Array[String]:
	var ids: Array[String] = []
	for id: String in equipped:
		if equipped[id] == actor:
			ids.append(id)
	return ids


func _outfit(actor: String, ids: Array[String], battle: bool = false) -> Dictionary:
	var stats: Dictionary = progression(actor).stats
	var passives: Dictionary = {}
	var pair: String = ""
	var affixes: Dictionary = {}
	for id: String in ids:
		var item: Dictionary = item_info(id)
		var passive: Dictionary = item.passive
		if item.has("affix"):
			affixes[item.affix.type] = item.affix.value
		if item.has("temper"):
			affixes[item.temper] = 1
			if item.get("weapon_ex", false):
				affixes[item.awakening.effect] = 1
			if stats.level >= 20:
				affixes["masterwork"] = 1
		if passive.has("stat"):
			stats[passive.stat] += int(passive.value)
		else:
			passives[passive.type] = passive
			if not battle and passive.type == GameConstants.PASSIVE_SWIFT_START:
				stats.spd += int(passive.spd)
		var bonus: Dictionary = DataManager.battle_rules.gear_pairs.get(id, {})
		if not bonus.is_empty() and bonus.accessory in ids:
			stats[bonus.stat] += int(bonus.value)
			pair = id
	return {"stats": stats, "passives": passives, "pair": pair, "affixes": affixes}


func equipped_stats(actor: String) -> Dictionary:
	return _outfit(actor, _worn(actor)).stats if actor in party_ids else {}


func equipment_preview(actor: String, item_id: String, second: bool = false) -> Dictionary:
	var passive: Dictionary = DataManager.get_item(item_id).get("passive", {})
	if not _fits(actor, passive, second):
		return {}
	var ids: Array[String] = _worn(actor)
	var before: Dictionary = _outfit(actor, ids)
	var replaced: String = equipped_item(actor, passive.slot, second)
	ids.erase(replaced)
	if item_id not in ids:
		ids.append(item_id)
	var after: Dictionary = _outfit(actor, ids)
	return {"before": before.stats, "after": after.stats, "replaced": replaced,
		"pair": after.pair, "lost_pair": before.pair if before.pair != after.pair else ""}


func get_battle_setup(encounter_id: String) -> Dictionary:
	var setup: Dictionary = DataManager.get_battle_setup(encounter_id, party_ids)
	if not setup.is_empty():
		setup["grades"] = _grades.duplicate()
		setup["inventory"] = inventory.duplicate(true)
		setup["known_weaknesses"] = known_weaknesses.duplicate(true)
		for hero: Dictionary in setup.heroes:
			var growth: Dictionary = progression(hero.id)
			var build: Dictionary = study_plan(hero.id)
			var outfit: Dictionary = _outfit(hero.id, _worn(hero.id), true)
			hero.stats = outfit.stats
			hero["passives"] = outfit.passives
			hero["affixes"] = outfit.affixes
			var weapon: String = equipped_item(hero.id, GameConstants.SLOT_WEAPON)
			if _enhancements.get(weapon, 0) == 3 and DataManager.items[weapon].has("awakening"):
				hero["trial_weapon"] = weapon
			hero["bonuses"] = {}
			if not growth.unlocked:
				hero.erase("trait")
			for id: String in build.worn:
				hero.bonuses[id] = int(hero.talents[id]["values"][build.ranks[id] - 1])
			hero.skills = build.active.duplicate()
			for id: String in hero.skills:
				setup.skills[id] = HeroGrowth.upgraded(setup.skills[id], build.ranks.get(id, 1), setup.rules.growth, id in build.alternate)
			if build.ex:
				hero.skills.append(build.ex)
			if vitals.has(hero.id):
				hero["vitals"] = vitals[hero.id].duplicate(true)
	return setup


func _read_stat(value: Variant, fallback: int) -> int:
	return int(value) if value is int or value is float else fallback


func _restore_battle_data(data: Dictionary) -> void:
	party_exp = maxi(0, _read_stat(data.get("party_exp"), 0))
	if data.get("vitals") is Dictionary:
		for hero_id: String in party_ids:
			var raw: Variant = data.vitals.get(hero_id)
			if not raw is Dictionary:
				continue
			var stats: Dictionary = progression(hero_id).stats
			vitals[hero_id] = {
				"hp": clampi(_read_stat(raw.get("hp"), int(stats.max_hp)), 1, int(stats.max_hp)),
				"sp": clampi(_read_stat(raw.get("sp"), int(stats.max_sp)), 0, int(stats.max_sp)),
			}
	if data.get("known_weaknesses") is Dictionary:
		for key: Variant in data.known_weaknesses:
			var foe: Dictionary = DataManager.get_enemy(str(key))
			var tags: Variant = data.known_weaknesses[key]
			if foe.is_empty() or not tags is Array:
				continue
			var known: Array = []
			for tag: String in foe.weaknesses:
				if tag in tags:
					known.append(tag)
			known_weaknesses[key] = known


func bestiary_entry(id: String) -> Dictionary:
	var foe: Dictionary = DataManager.enemies.get(id, {})
	if foe.is_empty():
		return {}
	var tags: Array = known_weaknesses.get(id, [])
	var known: bool = _bestiary.has(id) or not tags.is_empty() or foe.get("codex_id", "") in unlocked_codex
	return {"known": known, "defeated": _bestiary.get(id, 0), "weaknesses": tags.duplicate()}


func _restore_bestiary(data: Dictionary) -> void:
	if data.has("bestiary"):
		if not data.bestiary is Dictionary:
			return
		for id: Variant in data.bestiary:
			if not id is String or not DataManager.enemies.has(id):
				continue
			var count: Variant = data.bestiary[id]
			if (count is int or count is float) and is_finite(count) and count >= 0 and count <= GameConstants.MAX_DEFEATED and count == floor(count):
				_bestiary[id] = int(count)
		return
	for encounter: Dictionary in DataManager.encounters.values():
		if _respawn_at.has(encounter.id) or (encounter.has("clear_flag") and has_flag(encounter.clear_flag)):
			for id: String in encounter.enemies:
				_bestiary[id] = _bestiary.get(id, 0) + 1


func current_encounter(encounter_id: String) -> Dictionary:
	var room: Dictionary = DataManager.get_room(current_room_id)
	for spawn: Dictionary in room.get("encounters", []):
		if spawn.id == encounter_id:
			if spawn.has("requires_flag") and not has_flag(spawn.requires_flag):
				return {}
			return DataManager.get_encounter(encounter_id)
	return {}


func encounter_ready(encounter_id: String) -> bool:
	var entry: Dictionary = DataManager.encounters.get(encounter_id, {})
	if entry.has("lure") and _lure_counts.get(encounter_id, 0) < entry.lure.wins:
		return false
	if entry.has("respawn_minutes"):
		return world_minutes >= float(_respawn_at.get(encounter_id, 0.0))
	return entry.has("clear_flag") and not has_flag(entry.clear_flag)


func begin_battle(encounter_id: String, battle_seed: int) -> BattleEngine:
	if not can_player_move() or _active_battle != null:
		return null
	var encounter: Dictionary = current_encounter(encounter_id)
	if encounter.is_empty() or not encounter_ready(encounter_id):
		return null
	if encounter.has("story") and not has_flag(encounter.story.intro_flag):
		return null
	var setup: Dictionary = get_battle_setup(encounter_id)
	if setup.is_empty():
		return null
	_active_battle = BattleEngine.new(setup, battle_seed)
	set_ui_mode(GameConstants.UIMode.BATTLE)
	return _active_battle


func defeat_fee() -> int:
	var rule: Dictionary = DataManager.battle_rules.defeat.duplicate(true)
	return mini(gold, clampi(floori(gold * float(rule.gold_rate)), int(rule.min_fee), int(rule.max_fee)))


func _growth_snapshot() -> Dictionary:
	var prior: Dictionary = {}
	for id: String in party_ids:
		prior[id] = progression(id).stats
	return prior


func _apply_levels(prior: Dictionary) -> void:
	var changes: PackedStringArray = []
	for id: String in party_ids:
		var stats: Dictionary = progression(id).stats
		if stats.level == prior[id].level:
			continue
		if vitals.has(id):
			vitals[id].hp = clampi(int(vitals[id].hp) + int(stats.max_hp) - int(prior[id].max_hp), 1, stats.max_hp)
			vitals[id].sp = clampi(int(vitals[id].sp) + int(stats.max_sp) - int(prior[id].max_sp), 0, stats.max_sp)
		if stats.level > prior[id].level:
			changes.append("%s Lv.%d → %d" % [DataManager.get_character(id).name, prior[id].level, stats.level])
	if not changes.is_empty():
		EventBus.toast_requested.emit("升级   " + "  ·  ".join(changes), GameConstants.TOAST_LEVEL)


func _record_lures(victory: String) -> void:
	_lure_counts.erase(victory)
	for id: String in DataManager.encounters:
		var lure: Dictionary = DataManager.encounters[id].get("lure", {})
		if lure.is_empty() or victory not in lure.sources:
			continue
		var count: int = _lure_counts.get(id, 0)
		if count >= lure.wins:
			continue
		_lure_counts[id] = count + 1
		EventBus.toast_requested.emit(_lure_hint(id, lure), GameConstants.TOAST_INFO)


func _lure_hint(id: String, lure: Dictionary) -> String:
	var count: int = _lure_counts.get(id, 0)
	if count >= lure.wins:
		return lure.hint
	var foe: String = DataManager.encounters[id].enemies[0]
	return "%s的踪迹  %d / %d" % [DataManager.get_enemy(foe).name, count, lure.wins]


func finish_battle(battle: BattleEngine) -> bool:
	if battle == null or battle != _active_battle or battle.outcome == GameConstants.BattleOutcome.ACTIVE:
		return false
	var report: Dictionary = battle.result()
	_active_battle = null
	inventory.clear()
	for item_id: String in report.inventory:
		if report.inventory[item_id] > 0:
			inventory[item_id] = int(report.inventory[item_id])
	known_weaknesses = report.known_weaknesses.duplicate(true)
	for unit: Dictionary in report.units:
		if unit.enemy:
			var defeated: int = _bestiary.get(unit.id, 0)
			_bestiary[unit.id] = mini(GameConstants.MAX_DEFEATED, defeated + int(battle.outcome == GameConstants.BattleOutcome.VICTORY))
		else:
			vitals[unit.id] = {"hp": maxi(1, int(unit.hp)), "sp": int(unit.sp)}
	if battle.outcome == GameConstants.BattleOutcome.VICTORY:
		for unit: Dictionary in report.units:
			if unit.trial_weapon and equipped.get(unit.trial_weapon) == unit.id:
				_advance_weapon(unit.trial_weapon, unit.feats, report.encounter_id)
		_board.record(CommissionBoard.HUNT, report.encounter_id)
		var encounter: Dictionary = DataManager.get_encounter(report.encounter_id)
		if encounter.has("respawn_minutes"):
			_record_lures(report.encounter_id)
			_respawn_at[report.encounter_id] = world_minutes + float(encounter.respawn_minutes)
		else:
			flags[encounter.clear_flag] = true
		gold += int(report.rewards.gold)
		var before: Dictionary = _growth_snapshot()
		party_exp += int(report.rewards.exp)
		_apply_levels(before)
		if report.rewards.has("gear"):
			var gear: Dictionary = report.rewards.gear
			if gear.tier > 0 and (not gear.owned or gear.upgrade):
				_grades[gear.id] = gear.tier
		for item_id: String in report.rewards.drops:
			inventory[item_id] = get_item_count(item_id) + int(report.rewards.drops[item_id])
		for foe_id: String in encounter.enemies:
			var entry: String = DataManager.get_enemy(foe_id).get("codex_id", "")
			if entry != "" and entry not in unlocked_codex:
				unlocked_codex.append(entry)
	elif battle.outcome == GameConstants.BattleOutcome.DEFEAT:
		gold -= defeat_fee()
		vitals.clear()
	set_ui_mode(GameConstants.UIMode.EXPLORE)
	_emit_state_changed()
	return true
