class_name RoomScenery
extends RefCounted

const MAX_ROOMS := 3
const MIN_DECORATIONS := 48

var source: Dictionary
var terrain: Array[TileMapLayer] = []
var windows: Array[Sprite2D] = []
var rotations: Array[Dictionary] = []
var booths: Dictionary = {}
var _detached: Dictionary[Node2D, Array] = {}


static func reusable(cfg: Dictionary) -> bool:
	return cfg.is_read_only() and cfg.get("decorations", []).size() >= MIN_DECORATIONS and not cfg.has("wind_puzzle") and not cfg.has("backdrop_path")


func park(groups: Array[Node2D], actors: Node2D) -> void:
	for layer: TileMapLayer in terrain:
		layer.visibility_layer = 0
		layer.name = source.id + "_" + String(layer.name)
	terrain[1].collision_enabled = false
	terrain[1].update_internals()
	for group: Node2D in groups:
		var nodes: Array[Node] = []
		for child: Node in group.get_children():
			if group == actors and not (child is Sprite2D or (child is Interactable and not child.anim_sprite.visible)):
				continue
			group.remove_child(child)
			nodes.append(child)
		_detached[group] = nodes


func restore() -> void:
	for layer: TileMapLayer in terrain:
		layer.name = String(layer.name).trim_prefix(source.id + "_")
		layer.visibility_layer = 1
	terrain[1].collision_enabled = true
	terrain[1].update_internals()
	for group: Node2D in _detached:
		for child: Node in _detached[group]:
			group.add_child(child)
	_detached.clear()
	for entry: Dictionary in rotations:
		entry.node.rotation = 0.0


func discard() -> void:
	for nodes: Array in _detached.values():
		for child: Node in nodes:
			child.free()
	_detached.clear()
	for layer: TileMapLayer in terrain:
		layer.queue_free()
