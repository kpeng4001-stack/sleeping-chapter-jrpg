class_name SaveRecord
extends RefCounted

const MAX_EXACT_INTEGER := 9007199254740991


static func write_protected(entry: Dictionary) -> bool:
	return entry.get("protected_backup", false) or entry.get("status") in [GameConstants.SlotStatus.FUTURE, GameConstants.SlotStatus.UNREADABLE]


static func integer(value: Variant, fallback: int = 0) -> int:
	if not (value is int or value is float) or not is_finite(value):
		return fallback
	if value < -MAX_EXACT_INTEGER or value > MAX_EXACT_INTEGER or value != floor(value):
		return fallback
	return int(value)


static func party(data: Dictionary, characters: Dictionary, initial: Array[String]) -> Array[String]:
	var ids: Array[String] = []
	var entries: Variant = data.get("party_ids")
	if entries is Array:
		for id: Variant in entries:
			if id is String and characters.has(id) and id not in ids:
				ids.append(id)
	return initial.duplicate() if ids.is_empty() else ids


static func experience(data: Dictionary) -> int:
	if integer(data.get("schema_version")) < GameConstants.BATTLE_SAVE_VERSION:
		return 0
	return maxi(0, integer(data.get("party_exp")))


static func played_seconds(data: Dictionary) -> int:
	if integer(data.get("schema_version")) < GameConstants.POSITION_SAVE_VERSION:
		return 0
	return maxi(0, integer(data.get("played_seconds")))
