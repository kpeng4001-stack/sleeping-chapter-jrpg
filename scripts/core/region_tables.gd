class_name RegionTables
extends RefCounted

var sections: Dictionary = {"rooms": {}, "interactables": {}, "dialogues": {}}


func add_shard(region: String, table: String, document: Variant) -> String:
	if not sections.has(table) or not document is Dictionary or document.size() != 1 or not document.get(table) is Dictionary:
		return "Expected a single '%s' object" % table
	var records: Dictionary = document[table]
	var merged: Dictionary = sections[table]
	for key: String in records:
		var record: Variant = records[key]
		if merged.has(key):
			return "Duplicate %s ID '%s'" % [table, key]
		if not record is Dictionary or record.get("id") != key:
			return "Invalid record '%s'" % key
		if table == "rooms" and record.get("region") != region:
			return "Room '%s' must belong to '%s'" % [key, region]
	merged.merge(records)
	return ""
