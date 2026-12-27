extends Node

const DATA_PATHS: Dictionary = {
	"journey": "res://data/journey.json",
	"audio": "res://data/audio.json",
	"town_life": "res://data/town_life.json",
	"shops": "res://data/shops.json",
	"characters": "res://data/characters.json",
	"path_actions": "res://data/path_actions.json",
	"npcs": "res://data/npcs.json",
	"books": "res://data/books.json",
	"skits": "res://data/skits.json",
	"codex": "res://data/codex.json",
	"items": "res://data/items.json",
	"skills": "res://data/skills.json",
	"enemies": "res://data/enemies.json",
	"battle_rules": "res://data/battle_rules.json",
	"encounters": "res://data/encounters.json",
}

const REGION_DIRS: Dictionary = {
	"greenfield": "res://data/regions/greenfield",
	"red_canyon": "res://data/regions/red_canyon",
}

var journey: Dictionary = {}
var audio: Dictionary = {}
var characters: Dictionary = {}
var path_actions: Dictionary = {}
var npcs: Dictionary = {}
var rooms: Dictionary = {}
var interactables: Dictionary = {}
var dialogues: Dictionary = {}
var books: Dictionary = {}
var skits: Dictionary = {}
var codex_entries: Dictionary = {}
var town: TownSchedule
var shops: Dictionary = {}
var items: Dictionary = {}
var skills: Dictionary = {}
var enemies: Dictionary = {}
var encounters: Dictionary = {}
var battle_rules: Dictionary = {}

var _texture_cache: Dictionary = {}
var _frames_cache: Dictionary = {}


func _ready() -> void:
	_ensure_input_actions()
	reload_all()


func reload_all() -> void:
	var regional: Dictionary = _load_regions()
	if regional.is_empty():
		return
	rooms = regional.rooms
	interactables = regional.interactables
	dialogues = regional.dialogues
	journey = _load_section("journey", "journey")
	audio = _load_section("audio", "audio")
	shops = _load_section("shops", "shops")
	characters = _load_section("characters", "characters")
	path_actions = _load_section("path_actions", "path_actions")
	npcs = _load_section("npcs", "npcs")
	town = TownSchedule.new(_load_section("town_life", "town_life"), rooms, shops)
	books = _load_section("books", "books")
	skits = _load_section("skits", "skits")
	codex_entries = _load_section("codex", "entries")
	items = _load_section("items", "items")
	skills = _load_section("skills", "skills")
	enemies = _load_section("enemies", "enemies")
	encounters = _load_section("encounters", "encounters")
	battle_rules = _load_section("battle_rules", "battle_rules")


func _load_regions() -> Dictionary:
	var regional: RegionTables = RegionTables.new()
	for region: String in REGION_DIRS:
		var directory: String = REGION_DIRS[region]
		for table: String in regional.sections:
			var path: String = directory.path_join(table + ".json")
			var document: Dictionary = _read_document(path)
			var problem: String = regional.add_shard(region, table, document)
			if not problem.is_empty():
				push_error("[DataManager] %s: %s" % [path, problem])
				return {}
	_freeze_section(regional.sections)
	return regional.sections


func _read_document(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		push_error("[DataManager] Missing data file: %s" % path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("[DataManager] Failed to parse JSON object: %s" % path)
		return {}
	return parsed


func _load_section(key: String, root_field: String) -> Dictionary:
	var path: String = DATA_PATHS[key]
	var document: Dictionary = _read_document(path)
	var section: Variant = document.get(root_field)
	if typeof(section) != TYPE_DICTIONARY:
		push_error("[DataManager] Invalid section '%s' in %s" % [root_field, path])
		return {}
	_freeze_section(section)
	return section


func _freeze_section(value: Variant) -> void:
	if value is Dictionary:
		var mapping: Dictionary = value
		for key: String in mapping:
			_freeze_section(mapping[key])
		mapping.make_read_only()
	elif value is Array:
		var entries: Array = value
		for entry: Variant in entries:
			_freeze_section(entry)
		entries.make_read_only()


func _copy_record(table: Dictionary, key: String) -> Dictionary:
	var record: Variant = table.get(key)
	return (record as Dictionary).duplicate(true) if record is Dictionary else {}


func get_shop(keeper: String) -> Dictionary:
	return _copy_record(shops, keeper)


func get_character(char_id: String) -> Dictionary:
	return _copy_record(characters, char_id)


func get_initial_party_ids() -> Array[String]:
	var result: Array[String] = []
	for char_id: String in characters.keys():
		var c: Dictionary = characters[char_id]
		if bool(c.get("initial_in_party", false)):
			result.append(String(char_id))
	return result


func get_path_action(action_id: String) -> Dictionary:
	return _copy_record(path_actions, action_id)


func get_npc(npc_id: String) -> Dictionary:
	return _copy_record(npcs, npc_id)


func get_room(room_id: String) -> Dictionary:
	return _copy_record(rooms, room_id)


func get_interactable(interactable_id: String) -> Dictionary:
	return _copy_record(interactables, interactable_id)


func get_interactables_in_room(room_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: String in interactables.keys():
		var item: Dictionary = interactables[key]
		if String(item.get("room", "")) == room_id:
			result.append(item.duplicate(true))
	return result


func get_dialogue(dialogue_id: String) -> Dictionary:
	return _copy_record(dialogues, dialogue_id)


func get_book(book_id: String) -> Dictionary:
	return _copy_record(books, book_id)


func get_skit(skit_id: String) -> Dictionary:
	return _copy_record(skits, skit_id)


func get_codex_entry(codex_id: String) -> Dictionary:
	return _copy_record(codex_entries, codex_id)


func get_item(item_id: String) -> Dictionary:
	return _copy_record(items, item_id)


func get_skill(skill_id: String) -> Dictionary:
	return _copy_record(skills, skill_id)


func get_enemy(enemy_id: String) -> Dictionary:
	return _copy_record(enemies, enemy_id)


func get_encounter(encounter_id: String) -> Dictionary:
	return _copy_record(encounters, encounter_id)


func get_battle_setup(encounter_id: String, party: Array[String]) -> Dictionary:
	if not encounters.has(encounter_id) or party.is_empty():
		return {}
	var encounter: Dictionary = get_encounter(encounter_id)
	var heroes: Array[Dictionary] = []
	var foes: Array[Dictionary] = []
	for hero_id: String in party:
		if not characters.has(hero_id) or party.count(hero_id) != 1:
			return {}
		heroes.append(get_character(hero_id))
	for foe_id: String in encounter.enemies:
		if not enemies.has(foe_id):
			return {}
		foes.append(get_enemy(foe_id))
	if foes.is_empty():
		return {}
	return {
		"id": encounter_id, "gear_drop": encounter.get("gear_drop", ""), "heroes": heroes, "foes": foes, "can_escape": encounter.can_escape,
		"rules": battle_rules.duplicate(true), "skills": skills.duplicate(true),
		"items": items.duplicate(true),
	}


func get_portrait_texture(portrait_key: String, mood: String = GameConstants.MOOD_NEUTRAL) -> Texture2D:
	if portrait_key == "":
		return load_texture(GameConstants.DEFAULT_PORTRAIT_PATH)
	if portrait_key.begins_with("res://"):
		return load_texture(portrait_key)
	if mood != GameConstants.MOOD_NEUTRAL and mood in GameConstants.VALID_MOODS and portrait_key.is_valid_identifier():
		var expression: String = GameConstants.EXPRESSION_PATH % [portrait_key, mood]
		if ResourceLoader.exists(expression):
			return load_texture(expression)
	var candidate: String = "res://assets/sprites/portraits/%s.png" % portrait_key
	if ResourceLoader.exists(candidate):
		return load_texture(candidate)
	return load_texture(GameConstants.DEFAULT_PORTRAIT_PATH)


func load_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		push_error("[DataManager] Missing texture resource: %s" % path)
		return null
	var tex: Texture2D = load(path) as Texture2D
	_texture_cache[path] = tex
	return tex


func load_sprite_frames(path: String) -> SpriteFrames:
	if path == "":
		return null
	if _frames_cache.has(path):
		return _frames_cache[path] as SpriteFrames
	if not ResourceLoader.exists(path):
		push_error("[DataManager] Missing SpriteFrames resource: %s" % path)
		return null
	var sf: SpriteFrames = load(path) as SpriteFrames
	_frames_cache[path] = sf
	return sf


func _ensure_input_actions() -> void:
	var bindings: Dictionary = {
		GameConstants.ACTION_AUDIO_MENU: [KEY_F6],
		GameConstants.ACTION_SAVE_MENU: [KEY_F5],
		GameConstants.ACTION_LOAD_MENU: [KEY_F9],
		GameConstants.ACTION_NEW_GAME: [KEY_N],
		GameConstants.ACTION_BOOST_DEC: [KEY_Q],
		GameConstants.ACTION_BOOST_INC: [KEY_E],
		GameConstants.ACTION_MOVE_UP: [KEY_W, KEY_UP],
		GameConstants.ACTION_MOVE_DOWN: [KEY_S, KEY_DOWN],
		GameConstants.ACTION_MOVE_LEFT: [KEY_A, KEY_LEFT],
		GameConstants.ACTION_MOVE_RIGHT: [KEY_D, KEY_RIGHT],
		GameConstants.ACTION_SPRINT: [KEY_SHIFT],
		GameConstants.ACTION_INTERACT: [KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E],
		GameConstants.ACTION_CANCEL: [KEY_X, KEY_ESCAPE, KEY_BACKSPACE],
		GameConstants.ACTION_PATH_ACTION: [KEY_TAB, KEY_C],
		GameConstants.ACTION_TOWN_GUIDE: [KEY_M],
		GameConstants.ACTION_OPEN_JOURNAL: [KEY_B, KEY_I],
		GameConstants.ACTION_OPEN_SKIT: [KEY_H],
	}
	for action_name: String in bindings.keys():
		var action_str: String = String(action_name)
		if not InputMap.has_action(action_str):
			InputMap.add_action(action_str)
		var existing_keys: Array[int] = []
		for ev in InputMap.action_get_events(action_str):
			if ev is InputEventKey:
				var key_ev_existing: InputEventKey = ev
				existing_keys.append(
					key_ev_existing.physical_keycode if key_ev_existing.physical_keycode != 0 else key_ev_existing.keycode
				)
		var key_list: Array = bindings[action_name]
		for kc: int in key_list:
			var code: int = int(kc)
			if code not in existing_keys:
				var key_ev := InputEventKey.new()
				key_ev.physical_keycode = code as Key
				InputMap.action_add_event(action_str, key_ev)
