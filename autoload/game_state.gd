extends Node

var current_room_id: String = GameConstants.DEFAULT_ROOM_ID
var ui_mode: GameConstants.UIMode = GameConstants.UIMode.EXPLORE

var party_ids: Array[String] = []
var inspect_counts: Dictionary = {}
var path_action_used: Dictionary = {}
var flags: Dictionary = {}
var inventory: Dictionary = {}
var gold: int = GameConstants.DEFAULT_GOLD
var region_progress: Dictionary = {}

var unlocked_books: Array[String] = []
var unlocked_codex: Array[String] = []
var unlocked_skits: Array[String] = []
var watched_skits: Array[String] = []

var _emitting_state_changed: bool = false


func _ready() -> void:
	reset_new_game()


func reset_new_game() -> void:
	current_room_id = GameConstants.DEFAULT_ROOM_ID
	ui_mode = GameConstants.UIMode.EXPLORE
	party_ids = DataManager.get_initial_party_ids()
	inspect_counts.clear()
	path_action_used.clear()
	flags.clear()
	inventory.clear()
	gold = GameConstants.DEFAULT_GOLD
	region_progress = { GameConstants.DEFAULT_REGION_ID: 10 }
	unlocked_books.clear()
	unlocked_codex.clear()
	unlocked_skits.clear()
	watched_skits.clear()

	for item_id in DataManager.items.keys():
		var item_data: Dictionary = DataManager.items[item_id]
		var init_qty: int = int(item_data.get("initial_qty", 0))
		if init_qty > 0:
			inventory[String(item_id)] = init_qty

	_emit_state_changed()


func can_player_move() -> bool:
	return ui_mode == GameConstants.UIMode.EXPLORE


func set_ui_mode(mode: GameConstants.UIMode) -> void:
	ui_mode = mode


func set_current_room(room_id: String) -> void:
	current_room_id = room_id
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
	flags[flag_name] = value
	_emit_state_changed()


func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


func consume_item(item_id: String, qty: int = 1) -> bool:
	var current: int = get_item_count(item_id)
	if current < qty:
		return false
	var remaining: int = current - qty
	if remaining <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = remaining
	_emit_state_changed()
	return true


func get_region_progress(region_id: String) -> int:
	return clampi(int(region_progress.get(region_id, 0)), 0, 100)


func get_explored_count_in_room(room_id: String) -> int:
	var count: int = 0
	for item in DataManager.get_interactables_in_room(room_id):
		if has_explored(String(item.get("id", ""))):
			count += 1
	return count


func get_total_interactables_in_room(room_id: String) -> int:
	return DataManager.get_interactables_in_room(room_id).size()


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
	for char_id in party_ids:
		var ch: Dictionary = DataManager.get_character(char_id)
		var pa_id: String = String(ch.get("path_action_id", ""))
		if pa_id == "":
			continue
		var pa: Dictionary = DataManager.get_path_action(pa_id)
		if not pa.is_empty():
			pa["actor_name"] = String(ch.get("name", char_id))
			result.append(pa)
	return result


func get_interactable_summary(interactable_id: String) -> Dictionary:
	var data: Dictionary = DataManager.get_interactable(interactable_id)
	var entries: Array = data.get("default", [])
	var total: int = maxi(entries.size(), 1)
	var count: int = get_inspect_count(interactable_id)
	var exhausted: bool = count >= total
	var pa_dict: Dictionary = data.get("path_actions", {})
	var available_actions: Array[String] = []
	for pa in get_party_path_actions():
		var pa_id: String = String(pa.get("id", ""))
		if pa_dict.has(pa_id):
			available_actions.append(String(pa.get("name", pa_id)))
	return {
		"id": interactable_id,
		"display_name": String(data.get("display_name", interactable_id)),
		"inspect_count": count,
		"total_stages": total,
		"has_explored": count > 0,
		"is_exhausted": exhausted,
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
	if condition.has("min_explored_objects"):
		if get_explored_count_in_room(current_room_id) < int(condition["min_explored_objects"]):
			return false
	return true


func resolve_default_interaction(interactable_id: String) -> Dictionary:
	var data: Dictionary = DataManager.get_interactable(interactable_id)
	if data.is_empty():
		return {}
	var entries: Array = data.get("default", [])
	var matched_entry: Dictionary = {}
	var matched_idx: int = 0
	for i in range(entries.size()):
		var candidate: Dictionary = entries[i]
		if evaluate_condition(candidate.get("condition", {}), interactable_id):
			matched_entry = candidate
			matched_idx = i
			break
	if matched_entry.is_empty() and not entries.is_empty():
		matched_entry = entries[entries.size() - 1]
		matched_idx = entries.size() - 1
	return {
		"id": interactable_id,
		"display_name": String(data.get("display_name", interactable_id)),
		"entry": matched_entry,
		"stage_index": matched_idx,
		"total_stages": maxi(entries.size(), 1),
	}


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
			var item_info: Dictionary = DataManager.get_item(cost_item)
			var item_name: String = String(item_info.get("name", cost_item))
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


func record_default_inspection(interactable_id: String) -> void:
	inspect_counts[interactable_id] = get_inspect_count(interactable_id) + 1
	_emit_state_changed()


func apply_actions_batch(actions: Array) -> void:
	if actions.is_empty():
		return
	for raw in actions:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		_apply_single_action(raw as Dictionary)
	_emit_state_changed()


func _apply_single_action(action: Dictionary) -> void:
	var eff_type: String = String(action.get("type", ""))
	match eff_type:
		GameConstants.EFFECT_ADD_ITEM:
			var item_id: String = String(action.get("id", ""))
			var qty: int = int(action.get("qty", 1))
			if item_id != "" and qty > 0:
				inventory[item_id] = get_item_count(item_id) + qty
				var item_data: Dictionary = DataManager.get_item(item_id)
				EventBus.toast_requested.emit(
					"获得物品：%s ×%d" % [String(item_data.get("name", item_id)), qty],
					GameConstants.TOAST_ITEM
				)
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
			var skit_id: String = String(action.get("id", ""))
			if skit_id != "" and skit_id not in unlocked_skits:
				unlocked_skits.append(skit_id)
				var skit_data: Dictionary = DataManager.get_skit(skit_id)
				EventBus.toast_requested.emit(
					"营火小剧场解锁：《%s》（按 H 观看）" % String(skit_data.get("title", skit_id)),
					GameConstants.TOAST_SKIT
				)
		GameConstants.EFFECT_ADD_MAP_PROGRESS:
			var region_id: String = String(action.get("region", GameConstants.DEFAULT_REGION_ID))
			var delta_val: int = int(action.get("amount", 0))
			if delta_val > 0:
				var next_val: int = clampi(get_region_progress(region_id) + delta_val, 0, 100)
				region_progress[region_id] = next_val
				EventBus.toast_requested.emit(
					"区域探索度 +%d%%（当前 %d%%）" % [delta_val, next_val],
					GameConstants.TOAST_INFO
				)
		GameConstants.EFFECT_SET_FLAG:
			var key: String = String(action.get("key", ""))
			if key != "":
				flags[key] = bool(action.get("value", true))
		GameConstants.EFFECT_TOAST:
			var msg: String = String(action.get("text", ""))
			if msg != "":
				EventBus.toast_requested.emit(msg, GameConstants.TOAST_INFO)
		_:
			push_error("[GameState] Unknown action type: %s" % eff_type)


func _emit_state_changed() -> void:
	if _emitting_state_changed:
		return
	_emitting_state_changed = true
	EventBus.state_changed.emit()
	_emitting_state_changed = false


func to_save_dict() -> Dictionary:
	return {
		"schema_version": GameConstants.SAVE_SCHEMA_VERSION,
		"current_room_id": current_room_id,
		"party_ids": party_ids.duplicate(),
		"inspect_counts": inspect_counts.duplicate(true),
		"path_action_used": path_action_used.duplicate(true),
		"flags": flags.duplicate(true),
		"inventory": inventory.duplicate(true),
		"gold": gold,
		"region_progress": region_progress.duplicate(true),
		"unlocked_books": unlocked_books.duplicate(),
		"unlocked_codex": unlocked_codex.duplicate(),
		"unlocked_skits": unlocked_skits.duplicate(),
		"watched_skits": watched_skits.duplicate(),
	}


func from_save_dict(data: Dictionary) -> void:
	reset_new_game()
	var room_id: String = String(data.get("current_room_id", GameConstants.DEFAULT_ROOM_ID))
	current_room_id = room_id if DataManager.rooms.has(room_id) else GameConstants.DEFAULT_ROOM_ID
	gold = maxi(0, int(data.get("gold", GameConstants.DEFAULT_GOLD)))

	var raw_party: Variant = data.get("party_ids", [])
	if typeof(raw_party) == TYPE_ARRAY and not (raw_party as Array).is_empty():
		party_ids.clear()
		for cid in raw_party as Array:
			var c_str: String = String(cid)
			if DataManager.characters.has(c_str):
				party_ids.append(c_str)
	if party_ids.is_empty():
		party_ids = DataManager.get_initial_party_ids()

	if typeof(data.get("inspect_counts", {})) == TYPE_DICTIONARY:
		for k in (data["inspect_counts"] as Dictionary).keys():
			if DataManager.interactables.has(String(k)):
				inspect_counts[String(k)] = maxi(0, int((data["inspect_counts"] as Dictionary)[k]))

	if typeof(data.get("path_action_used", {})) == TYPE_DICTIONARY:
		path_action_used = (data["path_action_used"] as Dictionary).duplicate(true)

	if typeof(data.get("flags", {})) == TYPE_DICTIONARY:
		flags = (data["flags"] as Dictionary).duplicate(true)

	if typeof(data.get("inventory", {})) == TYPE_DICTIONARY:
		inventory.clear()
		for item_id in (data["inventory"] as Dictionary).keys():
			var iid: String = String(item_id)
			var qty: int = int((data["inventory"] as Dictionary)[item_id])
			if DataManager.items.has(iid) and qty > 0:
				inventory[iid] = qty

	if typeof(data.get("region_progress", {})) == TYPE_DICTIONARY:
		region_progress = (data["region_progress"] as Dictionary).duplicate(true)

	unlocked_books = _filter_valid_ids(data.get("unlocked_books", []), DataManager.books)
	unlocked_codex = _filter_valid_ids(data.get("unlocked_codex", []), DataManager.codex_entries)
	unlocked_skits = _filter_valid_ids(data.get("unlocked_skits", []), DataManager.skits)
	watched_skits = _filter_valid_ids(data.get("watched_skits", []), DataManager.skits)
	_emit_state_changed()


func _filter_valid_ids(raw_list: Variant, registry: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if typeof(raw_list) != TYPE_ARRAY:
		return result
	for entry in raw_list as Array:
		var s: String = String(entry)
		if registry.has(s) and s not in result:
			result.append(s)
	return result
