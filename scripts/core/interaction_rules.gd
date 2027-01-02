class_name InteractionRules
extends RefCounted

const FIELDS := {
	GameConstants.EFFECT_HANDOVER: ["id", "requires_flag", "key", "rewards"],
	GameConstants.EFFECT_ADD_ITEM: ["id", "qty"],
	GameConstants.EFFECT_ADD_GOLD: ["amount"],
	GameConstants.EFFECT_ADD_MAP_PROGRESS: ["region", "amount"],
	GameConstants.EFFECT_RECOVER_PARTY: [],
	GameConstants.EFFECT_JOIN_PARTY: ["id"],
	GameConstants.EFFECT_SET_FLAG: ["key", "value"],
	GameConstants.EFFECT_TOAST: ["text"],
	GameConstants.EFFECT_UNLOCK_BOOK: ["id"],
	GameConstants.EFFECT_UNLOCK_SKIT: ["id"],
	GameConstants.EFFECT_UNLOCK_CODEX: ["id"],
}


static func _text(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()


static func matches(condition: Dictionary, flags: Dictionary, inventory: Dictionary, count: int, explored: int, time_of_day: String) -> bool:
	for key: Variant in condition:
		var value: Variant = condition[key]
		match key:
			"time_of_day":
				if not value is String or value not in ["day", "night"] or value != time_of_day:
					return false
			"inspect_count_eq", "inspect_count_gte", "min_explored_objects":
				var threshold: int = SaveRecord.integer(value, -1)
				var current: int = explored if key == "min_explored_objects" else count
				if threshold < 0 or current < threshold or (key == "inspect_count_eq" and current != threshold):
					return false
			"has_item":
				if not _text(value) or inventory.get(value, 0) < 1:
					return false
			"flag":
				if not _text(value) or not condition.get("equals", true) is bool or flags.get(value, false) != condition.get("equals", true):
					return false
			"equals":
				if not condition.has("flag") or not value is bool:
					return false
			_:
				return false
	return true


static func valid_actions(actions: Variant, tables: Dictionary) -> bool:
	if not actions is Array:
		return false
	for action: Variant in actions:
		if not action is Dictionary or not _valid_action(action, tables):
			return false
	return true


static func _valid_action(action: Dictionary, tables: Dictionary) -> bool:
	var kind: Variant = action.get("type")
	if not kind is String or not FIELDS.has(kind):
		return false
	var fields: Array = FIELDS[kind]
	for key: Variant in action:
		if key != "type" and key not in fields:
			return false
	var id: Variant = action.get("id")
	if "id" in fields and not _text(id):
		return false
	if "key" in fields and not _text(action.get("key")):
		return false
	match kind:
		GameConstants.EFFECT_HANDOVER:
			var required: Variant = action.get("requires_flag")
			var rewards: Variant = action.get("rewards")
			if not tables.items.has(id) or not _text(required) or required == action.key or not rewards is Array or rewards.is_empty():
				return false
			for reward: Variant in rewards:
				if not reward is Dictionary or reward.get("type") not in [GameConstants.EFFECT_ADD_ITEM, GameConstants.EFFECT_ADD_GOLD]:
					return false
				if not _valid_action(reward, tables):
					return false
			return true
		GameConstants.EFFECT_ADD_ITEM:
			return tables.items.has(id) and SaveRecord.integer(action.get("qty", 1)) > 0
		GameConstants.EFFECT_ADD_GOLD:
			return SaveRecord.integer(action.get("amount")) > 0
		GameConstants.EFFECT_ADD_MAP_PROGRESS:
			var region: Variant = action.get("region", GameConstants.DEFAULT_REGION_ID)
			return region is String and tables.regions.has(region) and SaveRecord.integer(action.get("amount")) > 0
		GameConstants.EFFECT_SET_FLAG:
			return action.get("value", true) is bool
		GameConstants.EFFECT_TOAST:
			return _text(action.get("text"))
		GameConstants.EFFECT_UNLOCK_BOOK:
			return tables.books.has(id)
		GameConstants.EFFECT_UNLOCK_CODEX:
			return tables.codex.has(id)
		GameConstants.EFFECT_UNLOCK_SKIT:
			return tables.skits.has(id)
		GameConstants.EFFECT_RECOVER_PARTY:
			return true
		GameConstants.EFFECT_JOIN_PARTY:
			return tables.characters.has(id)
	return false
