extends Node

const MAX_ART_REQUESTS := 4

const DATA_PATHS: Dictionary = {
	"tutorials": "res://data/tutorials.json",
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
	"coral_port": "res://data/regions/coral_port",
	"emerald_forest": "res://data/regions/emerald_forest",
	"frost_mirror": "res://data/regions/frost_mirror",
	"greenfield": "res://data/regions/greenfield",
	"red_canyon": "res://data/regions/red_canyon",
	"star_island": "res://data/regions/star_island",
	"white_sand": "res://data/regions/white_sand",
}

var tutorials: Dictionary = {}
var journey: Dictionary = {}
var story_steps: Dictionary = {}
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

var _upcoming: Dictionary = {}
var _pending: Array[String] = []
var _loading: Array[String] = []
var _texture_cache: Dictionary = {}
var _frames_cache: Dictionary = {}
var _tileset_cache: Dictionary = {}


func _ready() -> void:
	_ensure_input_actions()
	var problem: String = reload_all()
	if not problem.is_empty():
		push_error("[DataManager] " + problem)
		get_tree().paused = true
		if DisplayServer.get_name() != "headless":
			OS.alert("无法读取旅途资料。请检查游戏文件后重启。\n" + problem, "风信旅团")
		get_tree().quit(1)


func reload_all() -> String:
	var regions := RegionTables.new()
	var problem: String = _load_regions(regions)
	if not problem.is_empty():
		return problem
	var pending: Dictionary = _read_sections()
	for key: String in DATA_PATHS:
		if key != "tutorials" and pending.get(key, {}).is_empty():
			return "数据表缺失或格式有误  " + DATA_PATHS[key]
	if not pending.audio.get("levels") is Dictionary or not pending.audio.levels.has_all(GameConstants.AUDIO_CHANNELS):
		return "缺少初始音量  " + DATA_PATHS.audio
	if not pending.battle_rules.get("growth") is Dictionary:
		return "缺少成长规则  " + DATA_PATHS.battle_rules
	var regional: Dictionary = regions.sections
	var steps: Dictionary = _story_index(pending.journey)
	if steps.is_empty() or not MorningRoute.valid(pending.journey.get("morning"), regional.rooms, regional.interactables, pending.characters):
		return "旅程记录不完整  " + DATA_PATHS.journey
	if not TownSchedule.can_build(pending.town_life, regional.rooms):
		return "居民日程与房间配置不完整  " + DATA_PATHS.town_life
	var schedule := TownSchedule.new(pending.town_life, regional.rooms, pending.shops)
	_freeze_section(steps)
	rooms = regional.rooms
	interactables = regional.interactables
	dialogues = regional.dialogues
	tutorials = pending.tutorials
	journey = pending.journey
	story_steps = steps
	audio = pending.audio
	shops = pending.shops
	characters = pending.characters
	path_actions = pending.path_actions
	npcs = pending.npcs
	town = schedule
	books = pending.books
	skits = pending.skits
	codex_entries = pending.codex
	items = pending.items
	skills = pending.skills
	enemies = pending.enemies
	encounters = pending.encounters
	battle_rules = pending.battle_rules
	prepare_visuals(PackedStringArray())
	return ""


func _read_sections() -> Dictionary:
	return {
		"tutorials": _load_section("tutorials", "tutorials"),
		"journey": _load_section("journey", "journey"),
		"audio": _load_section("audio", "audio"),
		"shops": _load_section("shops", "shops"),
		"characters": _load_section("characters", "characters"),
		"path_actions": _load_section("path_actions", "path_actions"),
		"npcs": _load_section("npcs", "npcs"),
		"town_life": _load_section("town_life", "town_life"),
		"books": _load_section("books", "books"),
		"skits": _load_section("skits", "skits"),
		"codex": _load_section("codex", "entries"),
		"items": _load_section("items", "items"),
		"skills": _load_section("skills", "skills"),
		"enemies": _load_section("enemies", "enemies"),
		"encounters": _load_section("encounters", "encounters"),
		"battle_rules": _load_section("battle_rules", "battle_rules")
	}


func _valid_exhibits(panel: Variant) -> bool:
	if not panel is Dictionary:
		return false
	for key: String in ["traced", "engraving", "contents"]:
		if not panel.get(key) is String or panel[key].strip_edges().is_empty():
			return false
	var counts := {"spots": 3, "sky": 3, "places": 4, "pins": 4, "compass": 3, "plates": 4}
	for key: String in counts:
		var rows: Variant = panel.get(key)
		if not rows is Array or rows.size() != counts[key]:
			return false
		for entry: Variant in rows:
			if not entry is String or entry.strip_edges().is_empty():
				return false
	return true


func _story_index(config: Dictionary) -> Dictionary:
	if not _valid_exhibits(config.get("exhibits")):
		return {}
	if not config.get("route") is Array or not config.get("milestones") is Dictionary or not config.get("commissions") is Dictionary:
		return {}
	if config.route.slice(0, config.milestones.size()) != config.milestones.keys():
		return {}
	var steps: Dictionary = {}
	for chapter: Variant in config.milestones.values():
		if not chapter is Dictionary or not chapter.get("title") is String or not chapter.get("steps") is Array or chapter.steps.is_empty():
			return {}
		for step: Variant in chapter.steps:
			if not step is Dictionary or not step.get("flag") is String or step.flag.is_empty() or steps.has(step.flag):
				return {}
			steps[step.flag] = {"title": chapter.title, "first_inspection": step.get("first_inspection", "")}
	return steps


func _load_regions(regional: RegionTables) -> String:
	for region: String in REGION_DIRS:
		var directory: String = REGION_DIRS[region]
		for table: String in regional.sections:
			var path: String = directory.path_join(table + ".json")
			var document: Dictionary = _read_document(path)
			var problem: String = regional.add_shard(region, table, document)
			if not problem.is_empty():
				return "%s  %s" % [path, problem]
	for table: String in regional.sections:
		if regional.sections[table].is_empty():
			return "合并后缺少记录  " + table + ".json"
	_freeze_section(regional.sections)
	return ""


func _read_document(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return {}
	return parser.data


func _load_section(key: String, root_field: String) -> Dictionary:
	var document: Dictionary = _read_document(DATA_PATHS[key])
	var section: Variant = document.get(root_field)
	if document.size() != 1 or not section is Dictionary:
		return {}
	if key == "tutorials":
		for id: String in section.keys():
			if not LessonBook.valid(id, section[id]):
				section.erase(id)
	elif key not in ["journey", "audio", "town_life", "battle_rules"]:
		for id: String in section:
			var record: Variant = section[id]
			if id.is_empty() or not record is Dictionary or (key != "shops" and record.get("id") != id):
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


func get_encounter(encounter_id: String, period: String = "day", pick: int = 0) -> Dictionary:
	var entry: Dictionary = _copy_record(encounters, encounter_id)
	if period not in ["day", "night"] or pick < 0:
		return {}
	if not entry.has("rotation"):
		return entry if pick == 0 else {}
	if pick >= entry.rotation.night.size():
		return {}
	if period == "night":
		entry.enemies = entry.rotation.night[pick]
	elif pick > 0:
		entry.enemies = entry.rotation.day[pick - 1]
	return entry


func get_battle_setup(encounter_id: String, party: Array[String], period: String = "day", pick: int = 0) -> Dictionary:
	if not encounters.has(encounter_id) or party.is_empty():
		return {}
	var encounter: Dictionary = get_encounter(encounter_id, period, pick)
	if encounter.is_empty():
		return {}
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


func prepare_visuals(paths: PackedStringArray) -> void:
	var upcoming: Dictionary = {}
	_pending.clear()
	for path: String in paths:
		if path.is_empty() or upcoming.has(path):
			continue
		var asset: Resource = ResourceLoader.get_cached_ref(path)
		upcoming[path] = asset
		if asset == null and path not in _loading:
			_pending.append(path)
	_upcoming = upcoming
	_pending.reverse()
	set_process(not _pending.is_empty() or not _loading.is_empty())


func _process(_delta: float) -> void:
	for path: String in _loading.duplicate():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_visual(path)
	for i: int in MAX_ART_REQUESTS - _loading.size():
		if _pending.is_empty():
			break
		_start_visual(_pending.pop_back())
	if _pending.is_empty() and _loading.is_empty():
		set_process(false)


func _start_visual(path: String) -> void:
	if _upcoming.get(path) == null and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
		_loading.append(path)


func _visual(path: String) -> Resource:
	var asset: Resource
	if path in _loading:
		_loading.erase(path)
		asset = ResourceLoader.load_threaded_get(path)
	else:
		asset = _upcoming.get(path)
		if asset == null:
			asset = load(path)
	if _upcoming.has(path):
		_upcoming[path] = asset
	return asset


func _exit_tree() -> void:
	_pending.clear()
	_upcoming.clear()
	for path: String in _loading.duplicate():
		_visual(path)


func load_tileset(path: String) -> TileSet:
	if _tileset_cache.has(path):
		return _tileset_cache[path]
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tiles: TileSet = _visual(path) as TileSet
	if tiles != null:
		_tileset_cache[path] = tiles
	return tiles


func load_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		push_error("[DataManager] Missing texture resource: %s" % path)
		return null
	var tex: Texture2D = _visual(path) as Texture2D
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
	var sf: SpriteFrames = _visual(path) as SpriteFrames
	_frames_cache[path] = sf
	return sf


func _ensure_input_actions() -> void:
	var bindings: Dictionary = {
		GameConstants.ACTION_AUDIO_MENU: [KEY_F6],
		GameConstants.ACTION_LESSONS: [KEY_F1],
		GameConstants.ACTION_SAVE_MENU: [KEY_F5],
		GameConstants.ACTION_LOAD_MENU: [KEY_F9],
		GameConstants.ACTION_NEW_GAME: [KEY_N],
		GameConstants.ACTION_RETURN_TITLE: [KEY_T],
		GameConstants.ACTION_BOOST_DEC: [KEY_Q],
		GameConstants.ACTION_BOOST_INC: [KEY_E],
		GameConstants.ACTION_MOVE_UP: [KEY_W, KEY_UP],
		GameConstants.ACTION_MOVE_DOWN: [KEY_S, KEY_DOWN],
		GameConstants.ACTION_MOVE_LEFT: [KEY_A, KEY_LEFT],
		GameConstants.ACTION_MOVE_RIGHT: [KEY_D, KEY_RIGHT],
		GameConstants.ACTION_RESET_STUDY: [KEY_R],
		GameConstants.ACTION_SPRINT: [KEY_SHIFT],
		GameConstants.ACTION_INTERACT: [KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE],
		GameConstants.ACTION_CANCEL: [KEY_X, KEY_ESCAPE, KEY_BACKSPACE],
		GameConstants.ACTION_PATH_ACTION: [KEY_TAB, KEY_V],
		GameConstants.ACTION_TOWN_GUIDE: [KEY_M],
		GameConstants.ACTION_OPEN_JOURNAL: [KEY_C, KEY_B, KEY_I],
		GameConstants.ACTION_OPEN_SKIT: [KEY_H],
		GameConstants.ACTION_DIALOGUE_LOG: [KEY_L],
		GameConstants.ACTION_FULLSCREEN: [KEY_F11],
	}
	for action_name: String in bindings.keys():
		var action_str: String = String(action_name)
		if not InputMap.has_action(action_str):
			InputMap.add_action(action_str)
		InputMap.action_erase_events(action_str)
		var key_list: Array = bindings[action_name]
		for kc: int in key_list:
			var key_ev := InputEventKey.new()
			key_ev.physical_keycode = int(kc) as Key
			InputMap.action_add_event(action_str, key_ev)
	_bind_gamepad()


func _bind_gamepad() -> void:
	var buttons: Dictionary = {
		GameConstants.ACTION_MOVE_UP: [JOY_BUTTON_DPAD_UP],
		GameConstants.ACTION_MOVE_DOWN: [JOY_BUTTON_DPAD_DOWN],
		GameConstants.ACTION_MOVE_LEFT: [JOY_BUTTON_DPAD_LEFT],
		GameConstants.ACTION_MOVE_RIGHT: [JOY_BUTTON_DPAD_RIGHT],
		GameConstants.ACTION_INTERACT: [JOY_BUTTON_A],
		GameConstants.ACTION_CANCEL: [JOY_BUTTON_B],
		GameConstants.ACTION_PATH_ACTION: [JOY_BUTTON_Y],
		GameConstants.ACTION_OPEN_JOURNAL: [JOY_BUTTON_X],
		GameConstants.ACTION_BOOST_DEC: [JOY_BUTTON_LEFT_SHOULDER],
		GameConstants.ACTION_BOOST_INC: [JOY_BUTTON_RIGHT_SHOULDER],
		GameConstants.ACTION_TOWN_GUIDE: [JOY_BUTTON_BACK],
		GameConstants.ACTION_AUDIO_MENU: [JOY_BUTTON_START],
		GameConstants.ACTION_SPRINT: [JOY_BUTTON_LEFT_STICK],
		GameConstants.ACTION_DIALOGUE_LOG: [JOY_BUTTON_RIGHT_STICK],
	}
	for action_name: String in buttons.keys():
		for code: int in buttons[action_name]:
			var btn := InputEventJoypadButton.new()
			btn.button_index = code as JoyButton
			InputMap.action_add_event(action_name, btn)
	var axes: Dictionary = {
		GameConstants.ACTION_MOVE_UP: [JOY_AXIS_LEFT_Y, -1.0],
		GameConstants.ACTION_MOVE_DOWN: [JOY_AXIS_LEFT_Y, 1.0],
		GameConstants.ACTION_MOVE_LEFT: [JOY_AXIS_LEFT_X, -1.0],
		GameConstants.ACTION_MOVE_RIGHT: [JOY_AXIS_LEFT_X, 1.0],
		GameConstants.ACTION_SPRINT: [JOY_AXIS_TRIGGER_RIGHT, 1.0],
		GameConstants.ACTION_OPEN_SKIT: [JOY_AXIS_TRIGGER_LEFT, 1.0],
	}
	for action_name: String in axes.keys():
		var spec: Array = axes[action_name]
		var axis := InputEventJoypadMotion.new()
		axis.axis = int(spec[0]) as JoyAxis
		axis.axis_value = float(spec[1])
		InputMap.action_add_event(action_name, axis)
		InputMap.action_set_deadzone(action_name, 0.35)
