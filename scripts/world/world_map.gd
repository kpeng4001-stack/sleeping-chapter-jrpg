class_name WorldMap
extends Node2D

const INTERACTABLE_SCENE: PackedScene = preload("res://scenes/entities/interactable.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/entities/field_enemy.tscn")
const PORTAL_SCENE: PackedScene = preload("res://scenes/entities/portal.tscn")
const WIND_SWAY_SHADER: Shader = preload("res://assets/shaders/wind_sway.gdshader")
const LIGHT_RADIAL_TEX_PATH: String = "res://assets/sprites/effects/light_radial_soft.png"

@onready var world_modulate: CanvasModulate = $WorldModulate
@onready var map_root: Node2D = $MapRoot
@onready var backdrop_sprite: Sprite2D = $MapRoot/BackdropSprite
@onready var ground_layer: TileMapLayer = $MapRoot/GroundLayer
@onready var wall_layer: TileMapLayer = $MapRoot/WallLayer
@onready var collision_bodies: Node2D = $MapRoot/CollisionBodies
@onready var decor_back_layer: Node2D = $MapRoot/DecorBack
@onready var overhead_layer: TileMapLayer = $MapRoot/OverheadLayer
@onready var decor_front_layer: Node2D = $MapRoot/DecorFront
@onready var cloud_shadow_overlay: ColorRect = $MapRoot/CloudShadowOverlay
@onready var lights_layer: Node2D = $MapRoot/LightsLayer
@onready var entities_layer: Node2D = $MapRoot/Entities
@onready var portals_layer: Node2D = $MapRoot/Portals
@onready var ambience_particles: CPUParticles2D = $MapRoot/AmbienceParticles
@onready var player: Player = $MapRoot/Entities/Player
@onready var follower: Follower = $MapRoot/Entities/Follower

var _rotating_props: Array[Dictionary] = []


func _ready() -> void:
	map_root.scale = Vector2.ONE
	load_room(GameState.current_room_id, GameConstants.DEFAULT_SPAWN_KEY)


func _process(delta: float) -> void:
	for entry in _rotating_props:
		var node: Node2D = entry["node"] as Node2D
		if is_instance_valid(node):
			node.rotation += float(entry["speed"]) * delta


func load_room(room_id: String, spawn_key: String = GameConstants.DEFAULT_SPAWN_KEY) -> void:
	var cfg: Dictionary = DataManager.get_room(room_id)
	if cfg.is_empty():
		push_error("[WorldMap] Room config not found: %s" % room_id)
		return

	_clear_dynamic_nodes()
	map_root.position = _arr_to_vec2(cfg.get("origin", [0, 0]), Vector2.ZERO)

	for layer in [ground_layer, wall_layer, overhead_layer]:
		layer.clear()

	var backdrop_path: String = String(cfg.get("backdrop_path", ""))
	if backdrop_path != "":
		var bd_tex: Texture2D = DataManager.load_texture(backdrop_path)
		backdrop_sprite.texture = bd_tex
		backdrop_sprite.visible = bd_tex != null
		var bd_scale: float = float(cfg.get("backdrop_scale", 1.0))
		backdrop_sprite.scale = Vector2(bd_scale, bd_scale)
		backdrop_sprite.position = _arr_to_vec2(cfg.get("backdrop_offset", [0, 0]), Vector2.ZERO)
	else:
		backdrop_sprite.visible = false
		backdrop_sprite.texture = null
		var tileset_path: String = String(cfg.get("tileset", ""))
		var tileset: TileSet = load(tileset_path) as TileSet if ResourceLoader.exists(tileset_path) else null
		for layer in [ground_layer, wall_layer, overhead_layer]:
			layer.tile_set = tileset
		var legend: Dictionary = cfg.get("legend", {})
		_paint_layer(ground_layer, cfg.get("ground_grid", []), legend)
		_paint_layer(wall_layer, cfg.get("wall_grid", []), legend)
		_paint_layer(overhead_layer, cfg.get("overhead_grid", []), legend)

	var tile_size: int = int(cfg.get("tile_size", 32))
	var room_w_px: int = int(cfg.get("width_tiles", 18)) * tile_size
	var room_h_px: int = int(cfg.get("height_tiles", 14)) * tile_size

	_spawn_collision_rects(cfg.get("collision_rects", []))
	_spawn_decorations(cfg.get("decorations", []))
	_spawn_interactables(cfg.get("interactables", []))
	_spawn_npcs(cfg.get("npcs", []))
	_spawn_encounters(cfg.get("encounters", []))
	_spawn_portals(cfg.get("portals", []))
	_apply_atmosphere_and_lights(cfg, room_w_px, room_h_px)
	_apply_ambience(cfg)

	var spawns: Dictionary = cfg.get("spawn_points", {})
	var spawn_raw: Variant = spawns.get(spawn_key, cfg.get("player_spawn", [96, 96]))
	var spawn_pos: Vector2 = _arr_to_vec2(spawn_raw, Vector2(96.0, 96.0))
	player.configure_character(GameState.get_leader_id())
	player.reset_trail(spawn_pos)
	player.configure_camera_limits(room_w_px, room_h_px)
	follower.configure_character(GameState.get_follower_id(), player, GameConstants.FOLLOWER_TRAIL_SPACING)

	GameState.set_current_room(room_id)
	EventBus.room_loaded.emit(room_id)


func _clear_dynamic_nodes() -> void:
	_rotating_props.clear()
	for child in entities_layer.get_children():
		if child != player and child != follower:
			child.queue_free()
	for child in portals_layer.get_children():
		child.queue_free()
	for child in decor_back_layer.get_children():
		child.queue_free()
	for child in decor_front_layer.get_children():
		child.queue_free()
	for child in collision_bodies.get_children():
		child.queue_free()
	for child in lights_layer.get_children():
		child.queue_free()


func _apply_atmosphere_and_lights(cfg: Dictionary, room_w_px: int, room_h_px: int) -> void:
	var amb_raw: Variant = cfg.get("ambient_color", [0.97, 0.95, 0.90])
	if typeof(amb_raw) == TYPE_ARRAY and (amb_raw as Array).size() >= 3:
		var a: Array = amb_raw
		world_modulate.color = Color(float(a[0]), float(a[1]), float(a[2]), 1.0)
	else:
		world_modulate.color = Color(0.97, 0.95, 0.90, 1.0)

	var use_clouds: bool = bool(cfg.get("cloud_shadows", false))
	cloud_shadow_overlay.visible = use_clouds
	cloud_shadow_overlay.position = Vector2.ZERO
	cloud_shadow_overlay.size = Vector2(float(room_w_px), float(room_h_px))

	var light_tex: Texture2D = DataManager.load_texture(LIGHT_RADIAL_TEX_PATH)
	var lights: Variant = cfg.get("lights", [])
	if typeof(lights) != TYPE_ARRAY or light_tex == null:
		return
	for raw in lights as Array:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var ld: Dictionary = raw
		var pt := PointLight2D.new()
		pt.texture = light_tex
		pt.position = _arr_to_vec2(ld.get("pos", [0, 0]), Vector2.ZERO)
		var col_raw: Variant = ld.get("color", [1.0, 0.88, 0.62])
		if typeof(col_raw) == TYPE_ARRAY and (col_raw as Array).size() >= 3:
			var c: Array = col_raw
			pt.color = Color(float(c[0]), float(c[1]), float(c[2]), 1.0)
		pt.energy = float(ld.get("energy", 0.7))
		pt.texture_scale = float(ld.get("scale", 1.2))
		lights_layer.add_child(pt)


func _spawn_collision_rects(rects: Array) -> void:
	for raw in rects:
		if typeof(raw) != TYPE_ARRAY or (raw as Array).size() < 4:
			continue
		var arr: Array = raw
		_add_static_rect(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


func _add_static_rect(rx: float, ry: float, rw: float, rh: float) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = GameConstants.COLLISION_LAYER_WORLD_SOLID
	body.collision_mask = 0
	body.position = Vector2(rx + rw * 0.5, ry + rh * 0.5)
	var shape := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(rw, rh)
	shape.shape = rect_shape
	body.add_child(shape)
	collision_bodies.add_child(body)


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
		var tex: Texture2D = DataManager.load_texture(sprite_path)
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var pos: Vector2 = _arr_to_vec2(cfg.get("pos", [0, 0]), Vector2.ZERO)
		spr.position = pos
		spr.flip_h = bool(cfg.get("flip_h", false))
		spr.z_index = int(cfg.get("z_index", 0))
		var layer_name: String = String(cfg.get("layer", "back"))
		var anchor_bottom: bool = bool(cfg.get("anchor_bottom", layer_name == "ysort"))
		if tex != null and anchor_bottom:
			var pad_b: float = float(cfg.get("anchor_pad", 16.0))
			spr.offset = Vector2(0.0, -float(tex.get_height()) * 0.5 + pad_b)

		if bool(cfg.get("sway", false)):
			var smat := ShaderMaterial.new()
			smat.shader = WIND_SWAY_SHADER
			smat.set_shader_parameter("speed", float(cfg.get("sway_speed", 1.7)))
			smat.set_shader_parameter("strength", float(cfg.get("sway_strength", 1.5)))
			smat.set_shader_parameter("phase_offset", (pos.x + pos.y) * 0.015)
			spr.material = smat

		var rot_speed: float = float(cfg.get("rotate_speed", 0.0))
		if absf(rot_speed) > 0.001:
			_rotating_props.append({ "node": spr, "speed": rot_speed })

		var solid_rect: Variant = cfg.get("solid_rect", null)
		if typeof(solid_rect) == TYPE_ARRAY and (solid_rect as Array).size() >= 4:
			var sr: Array = solid_rect
			_add_static_rect(pos.x + float(sr[0]), pos.y + float(sr[1]), float(sr[2]), float(sr[3]))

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
	var w_px: float = float(int(cfg.get("width_tiles", 18)) * int(cfg.get("tile_size", 32)))
	var h_px: float = float(int(cfg.get("height_tiles", 14)) * int(cfg.get("tile_size", 32)))
	ambience_particles.position = Vector2(w_px * 0.5, h_px * 0.5)
	ambience_particles.emission_rect_extents = Vector2(w_px * 0.48, h_px * 0.48)
	if mode == "wind_petals":
		ambience_particles.amount = 52
		ambience_particles.initial_velocity_min = 10.0
		ambience_particles.initial_velocity_max = 22.0
		ambience_particles.color = Color(1.0, 0.96, 0.80, 0.72)
	else:
		ambience_particles.amount = 24
		ambience_particles.initial_velocity_min = 3.0
		ambience_particles.initial_velocity_max = 8.0
		ambience_particles.color = Color(1.0, 0.94, 0.72, 0.55)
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


func _spawn_encounters(list: Array) -> void:
	for cfg: Dictionary in list:
		var encounter: Dictionary = DataManager.get_encounter(cfg.id)
		if encounter.is_empty() or GameState.has_flag(encounter.clear_flag):
			continue
		var marker: FieldEnemy = ENEMY_SCENE.instantiate() as FieldEnemy
		marker.name = "Enemy_" + String(cfg.id)
		entities_layer.add_child(marker)
		marker.setup(cfg, encounter)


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


func restore_player(xy: Array, direction: String) -> bool:
	var room: Dictionary = DataManager.get_room(GameState.current_room_id)
	var point: Vector2 = _arr_to_vec2(xy, Vector2(-1, -1))
	var bounds: Rect2 = Rect2(0, 0, room.width_tiles * room.tile_size, room.height_tiles * room.tile_size)
	var valid: bool = point.is_finite() and bounds.has_point(point)
	if valid:
		var pose: Transform2D = player.global_transform
		pose.origin = map_root.to_global(point)
		valid = not player.test_move(pose, Vector2.ZERO, null, 0.001, true)
	if valid:
		player.reset_trail(point)
	player.restore_facing(direction)
	follower.configure_character(GameState.get_follower_id(), player, GameConstants.FOLLOWER_TRAIL_SPACING)
	player.camera.reset_smoothing()
	return valid
