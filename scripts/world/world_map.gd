class_name WorldMap
extends Node2D

const INTERACTABLE_SCENE: PackedScene = preload("res://scenes/entities/interactable.tscn")
const PORTAL_SCENE: PackedScene = preload("res://scenes/entities/portal.tscn")

@onready var map_root: Node2D = $MapRoot
@onready var ground_layer: TileMapLayer = $MapRoot/GroundLayer
@onready var wall_layer: TileMapLayer = $MapRoot/WallLayer
@onready var decor_back_layer: Node2D = $MapRoot/DecorBack
@onready var overhead_layer: TileMapLayer = $MapRoot/OverheadLayer
@onready var decor_front_layer: Node2D = $MapRoot/DecorFront
@onready var entities_layer: Node2D = $MapRoot/Entities
@onready var portals_layer: Node2D = $MapRoot/Portals
@onready var ambience_particles: CPUParticles2D = $MapRoot/AmbienceParticles
@onready var player: Player = $MapRoot/Entities/Player
@onready var follower: Follower = $MapRoot/Entities/Follower


func _ready() -> void:
	load_room(GameState.current_room_id, GameConstants.DEFAULT_SPAWN_KEY)


func load_room(room_id: String, spawn_key: String = GameConstants.DEFAULT_SPAWN_KEY) -> void:
	var cfg: Dictionary = DataManager.get_room(room_id)
	if cfg.is_empty():
		push_error("[WorldMap] Room config not found: %s" % room_id)
		return

	_clear_dynamic_nodes()
	map_root.position = _arr_to_vec2(cfg.get("origin", [0, 0]), Vector2.ZERO)

	var tileset_path: String = String(cfg.get("tileset", ""))
	var tileset: TileSet = load(tileset_path) as TileSet if ResourceLoader.exists(tileset_path) else null
	for layer in [ground_layer, wall_layer, overhead_layer]:
		layer.tile_set = tileset
		layer.clear()

	var legend: Dictionary = cfg.get("legend", {})
	_paint_layer(ground_layer, cfg.get("ground_grid", []), legend)
	_paint_layer(wall_layer, cfg.get("wall_grid", []), legend)
	_paint_layer(overhead_layer, cfg.get("overhead_grid", []), legend)

	_spawn_decorations(cfg.get("decorations", []))
	_spawn_interactables(cfg.get("interactables", []))
	_spawn_npcs(cfg.get("npcs", []))
	_spawn_portals(cfg.get("portals", []))
	_apply_ambience(cfg)

	var spawns: Dictionary = cfg.get("spawn_points", {})
	var spawn_raw: Variant = spawns.get(spawn_key, cfg.get("player_spawn", [64, 64]))
	var spawn_pos: Vector2 = _arr_to_vec2(spawn_raw, Vector2(64.0, 64.0))
	player.configure_character(GameState.get_leader_id())
	player.reset_trail(spawn_pos)
	follower.configure_character(GameState.get_follower_id(), player, GameConstants.FOLLOWER_TRAIL_SPACING)

	GameState.set_current_room(room_id)
	EventBus.room_loaded.emit(room_id)


func _clear_dynamic_nodes() -> void:
	for child in entities_layer.get_children():
		if child != player and child != follower:
			child.queue_free()
	for child in portals_layer.get_children():
		child.queue_free()
	for child in decor_back_layer.get_children():
		child.queue_free()
	for child in decor_front_layer.get_children():
		child.queue_free()


func _paint_layer(layer: TileMapLayer, grid: Array, legend: Dictionary) -> void:
	for row_idx in range(grid.size()):
		var row_str: String = String(grid[row_idx])
		for col_idx in range(row_str.length()):
			var symbol: String = row_str.substr(col_idx, 1)
			if not legend.has(symbol):
				continue
			var atlas_val: Variant = legend[symbol]
			if typeof(atlas_val) == TYPE_ARRAY and (atlas_val as Array).size() >= 2:
				var arr: Array = atlas_val
				layer.set_cell(Vector2i(col_idx, row_idx), 0, Vector2i(int(arr[0]), int(arr[1])))


func _spawn_decorations(list: Array) -> void:
	for raw in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		var sprite_path: String = String(cfg.get("sprite_path", ""))
		if sprite_path == "":
			continue
		var spr := Sprite2D.new()
		spr.texture = DataManager.load_texture(sprite_path)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.position = _arr_to_vec2(cfg.get("pos", [0, 0]), Vector2.ZERO)
		spr.flip_h = bool(cfg.get("flip_h", false))
		spr.z_index = int(cfg.get("z_index", 0))
		var layer_name: String = String(cfg.get("layer", "back"))
		if layer_name == "front":
			decor_front_layer.add_child(spr)
		elif layer_name == "ysort":
			entities_layer.add_child(spr)
		else:
			decor_back_layer.add_child(spr)


func _apply_ambience(cfg: Dictionary) -> void:
	var amb: Variant = cfg.get("ambience", {})
	if typeof(amb) != TYPE_DICTIONARY or (amb as Dictionary).is_empty():
		ambience_particles.emitting = false
		return
	var amb_dict: Dictionary = amb
	var mode: String = String(amb_dict.get("particles", ""))
	if mode == "":
		ambience_particles.emitting = false
		return
	var w_px: float = float(int(cfg.get("width_tiles", 18)) * int(cfg.get("tile_size", 16)))
	var h_px: float = float(int(cfg.get("height_tiles", 13)) * int(cfg.get("tile_size", 16)))
	ambience_particles.position = Vector2(w_px * 0.5, h_px * 0.5)
	ambience_particles.emission_rect_extents = Vector2(w_px * 0.45, h_px * 0.45)
	if mode == "wind_petals":
		ambience_particles.amount = 24
		ambience_particles.initial_velocity_min = 8.0
		ambience_particles.initial_velocity_max = 16.0
		ambience_particles.color = Color(1.0, 0.96, 0.80, 0.68)
	else:
		ambience_particles.amount = 16
		ambience_particles.initial_velocity_min = 2.0
		ambience_particles.initial_velocity_max = 6.0
		ambience_particles.color = Color(1.0, 0.94, 0.72, 0.48)
	ambience_particles.emitting = true


func _spawn_interactables(list: Array) -> void:
	for raw in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		var inst: Interactable = INTERACTABLE_SCENE.instantiate() as Interactable
		inst.name = "Obj_" + String(cfg.get("id", "unknown"))
		inst.position = _arr_to_vec2(cfg.get("pos", [0, 0]), Vector2.ZERO)
		entities_layer.add_child(inst)
		inst.setup_from_room_config(cfg)


func _spawn_npcs(list: Array) -> void:
	for raw in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		var npc_id: String = String(cfg.get("npc_id", ""))
		var npc_data: Dictionary = DataManager.get_npc(npc_id)
		var inst: Interactable = INTERACTABLE_SCENE.instantiate() as Interactable
		inst.name = "Npc_" + npc_id
		inst.position = _arr_to_vec2(cfg.get("pos", [0, 0]), Vector2.ZERO)
		entities_layer.add_child(inst)
		inst.setup_from_room_config(cfg, npc_data)


func _spawn_portals(list: Array) -> void:
	for raw in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		var portal: MapPortal = PORTAL_SCENE.instantiate() as MapPortal
		portal.name = "Portal_" + String(cfg.get("id", "door"))
		portal.position = _arr_to_vec2(cfg.get("pos", [0, 0]), Vector2.ZERO)
		portals_layer.add_child(portal)
		portal.setup_from_config(cfg)


func _arr_to_vec2(raw: Variant, fallback: Vector2) -> Vector2:
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 2:
		var arr: Array = raw
		return Vector2(float(arr[0]), float(arr[1]))
	return fallback


func get_player() -> Player:
	return player
