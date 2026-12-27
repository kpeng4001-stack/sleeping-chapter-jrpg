class_name Reforge
extends RefCounted


static func stage(rules: Array, region: String) -> Dictionary:
	for row: Dictionary in rules:
		if row.region == region:
			return row
	return {}


static func target(rules: Array, crafts: Array, local: String) -> Dictionary:
	var best: Dictionary = {}
	for row: Dictionary in rules:
		if row.region == local or row.region in crafts:
			best = row
	return best


static func base(item: Dictionary, row: Dictionary) -> int:
	var initial: int = item.get("base_value", item.passive.value)
	if row.is_empty():
		return initial
	return maxi(initial, int(row[item.passive.weapon_type]))


static func quote(item: Dictionary, row: Dictionary, free: bool) -> Dictionary:
	var costs: Dictionary = {}
	if not free:
		for id: String in row.costs:
			costs[id] = int(row.costs[id])
	var before: int = item.passive.value
	var after: int = before - int(item.base_value) + base(item, row)
	return {
		"region": row.region, "craft": row.name, "before": before, "after": after,
		"price": 0 if free else int(row.price), "costs": costs,
		"free": free, "stat": item.passive.stat,
	}
