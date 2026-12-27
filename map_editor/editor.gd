extends Control

const Canvas := preload("res://map_editor/canvas.gd")
const EditorIO := preload("res://map_editor/editor_io.gd")
const ACCENT := Color("fbd486")
const MUTED := Color("9fbfbe")

var canvas := Canvas.new()
var files := EditorIO.new()
var world: WorldMap
var viewport := SubViewport.new()
var inspector := VBoxContainer.new()
var rooms := OptionButton.new()
var tools := OptionButton.new()
var status := Label.new()
var coordinates := Label.new()
var notice := AcceptDialog.new()
var preview := Button.new()
var undo := Button.new()
var redo := Button.new()
var save := Button.new()
var toolbar := HBoxContainer.new()
var sidebar := VBoxContainer.new()
var _previewing: bool
var _solo: bool
var _busy: bool
var _standalone: bool
var _view_room: String
var _revisions: Dictionary
var _choice := ConfirmationDialog.new()


func _ready() -> void:
	_standalone = get_tree().current_scene == self
	if _standalone:
		get_tree().auto_accept_quit = false
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_window().min_size = Vector2i(980, 680)
		get_window().title = "%s · 地图编辑器" % ProjectSettings.get_setting("application/config/name")
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	_build_ui()
	world = preload("res://scenes/world/world_map.tscn").instantiate()
	viewport.add_child(world)
	(world.get_node("Backdrop") as ColorRect).hide()
	canvas.world = world
	canvas.changed.connect(_changed)
	canvas.selected.connect(_select)
	canvas.sampled.connect(_choose_brush)
	canvas.pointer.connect(func(text: String) -> void: coordinates.text = text)
	EventBus.room_transition_requested.connect(_travel, CONNECT_DEFERRED)
	for region: String in DataManager.REGION_DIRS:
		files.open_region(region)
		_revisions[region] = files.revision
	for id: String in DataManager.rooms:
		rooms.add_item(DataManager.rooms[id].name)
	rooms.item_selected.connect(_switch_room)
	for group: String in Canvas.GROUPS:
		tools.add_item(Canvas.GROUPS[group])
	tools.item_selected.connect(_switch_tool)
	_open(GameConstants.TOWN_ROOM_ID)
	canvas.resized.connect(_resized)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _standalone:
		_guard("退出编辑器", get_tree().quit)


func _guard(action: String, callback: Callable) -> void:
	if canvas.room == canvas.base:
		callback.call()
		return
	_choice.title = "尚未保存"
	_choice.dialog_text = "放弃当前房间的修改并%s？" % action
	_choice.ok_button_text = "放弃修改"
	_choice.cancel_button_text = "取消"
	for item: Dictionary in _choice.confirmed.get_connections():
		_choice.confirmed.disconnect(item.callable)
	_choice.confirmed.connect(callback, CONNECT_ONE_SHOT)
	_choice.popup_centered()


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	return row


func _label(parent: Control, text: String, color: Color = MUTED) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _action(parent: Control, title: String, callback: Callable, button: Button = Button.new()) -> Button:
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _toggle(parent: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.toggled.connect(callback)
	parent.add_child(button)
	return button


func _expand(node: Control) -> void:
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _shortcut(button: Button, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.ctrl_pressed = true
	button.shortcut = Shortcut.new()
	button.shortcut.events = [event]
	button.tooltip_text = event.as_text()


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color("16262f")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	layout.add_theme_constant_override("separation", 12)
	var top: HBoxContainer = _row(layout)
	var title: Label = _label(top, "地图编辑器", ACCENT)
	title.add_theme_font_size_override("font_size", 19)
	top.add_child(toolbar)
	_expand(toolbar)
	rooms.custom_minimum_size.x = 180
	rooms.fit_to_longest_item = false
	toolbar.add_child(rooms)
	_action(toolbar, "撤销", canvas.step.bind(true), undo)
	_action(toolbar, "重做", canvas.step.bind(false), redo)
	_expand(_label(toolbar, ""))
	_action(toolbar, "检查", _perform.bind("check"))
	_action(toolbar, "导出副本", _perform.bind("export"))
	_action(toolbar, "保存", _perform.bind("save"), save)
	_shortcut(undo, KEY_Z)
	_shortcut(redo, KEY_Y)
	_shortcut(save, KEY_S)
	_action(top, "▶  走图预览", _toggle_preview, preview)
	preview.tooltip_text = "方向键移动，Shift 奔跑。可穿过出口，不触发战斗或存档。"
	preview.add_theme_color_override("font_color", ACCENT)
	var body: HBoxContainer = _row(layout)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	sidebar.custom_minimum_size.x = 268
	sidebar.add_theme_constant_override("separation", 10)
	body.add_child(sidebar)
	var layers: HBoxContainer = _row(sidebar)
	layers.add_child(tools)
	_expand(tools)
	_action(layers, "帮助", _show_help)
	var overlays: HBoxContainer = _row(sidebar)
	_expand(_toggle(overlays, "网格", _overlay.bind("grid")))
	_expand(_toggle(overlays, "碰撞", _overlay.bind("collisions")))
	_expand(_action(overlays, "全图", canvas.fit))
	sidebar.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sidebar.add_child(scroll)
	scroll.add_child(inspector)
	_expand(inspector)
	inspector.add_theme_constant_override("separation", 9)
	var stage := SubViewportContainer.new()
	_expand(stage)
	stage.stretch = true
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.clip_contents = true
	body.add_child(stage)
	viewport.world_2d = World2D.new()
	viewport.transparent_bg = true
	viewport.gui_disable_input = true
	stage.add_child(viewport)
	stage.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.clip_contents = true
	canvas.mouse_default_cursor_shape = Control.CURSOR_CROSS
	var bottom: HBoxContainer = _row(layout)
	_expand(status)
	status.clip_text = true
	bottom.add_child(status)
	bottom.add_child(coordinates)
	coordinates.add_theme_color_override("font_color", MUTED)
	add_child(notice)
	add_child(_choice)


func _show_help() -> void:
	var guide: String = "拖动圆点移动，或从列表选中后点击空白处放置。"
	if canvas.group in Canvas.LAYERS:
		guide = "左键绘制，右键擦除。按住 Alt 单击取样。"
	elif canvas.group == "collision_rects":
		guide = "拖动画框，拖中心点移动。按住 Shift 可叠放。\n红色区域也包括墙体、装饰和实体，这里只能修改手绘框。"
	elif canvas.group in ["npcs", "interactables", "encounters"]:
		guide += "\n新增内容需先在数据表登记。"
	_report(Canvas.GROUPS[canvas.group], guide + "\n\n滚轮缩放，按住中键拖动画布。")


func _overlay(on: bool, key: String) -> void:
	canvas.set(key, on)
	canvas.queue_redraw()


func _resized() -> void:
	if not _previewing:
		canvas.fit()


func _switch_room(i: int) -> void:
	rooms.select(DataManager.rooms.keys().find(canvas.room.id))
	_guard("切换房间", _open.bind(DataManager.rooms.keys()[i]))


func _open(id: String) -> void:
	var cfg: Dictionary = DataManager.get_room(id)
	files.open_region(cfg.region)
	files.revision = _revisions[cfg.region]
	rooms.select(DataManager.rooms.keys().find(id))
	canvas.open(cfg)
	tools.select(0)
	_changed()
	canvas.fit.call_deferred()


func _switch_tool(i: int) -> void:
	canvas.group = Canvas.GROUPS.keys()[i]
	canvas.index = -1 if canvas.entries().is_empty() else 0
	canvas.queue_redraw()
	_inspect()


func _select(i: int) -> void:
	canvas.index = i
	canvas.queue_redraw()
	_inspect()


func _changed() -> void:
	undo.disabled = canvas.undo.is_empty()
	redo.disabled = canvas.redo.is_empty()
	save.disabled = canvas.room == canvas.base
	save.text = "保存" if save.disabled else "保存 *"
	_inspect()


func _show_layers() -> void:
	var isolate: bool = _solo and canvas.group in Canvas.LAYERS and not _previewing
	world.ground_layer.visible = not isolate or canvas.group == "ground_grid"
	world.wall_layer.visible = not isolate or canvas.group == "wall_grid"
	world.overhead_layer.visible = not isolate or canvas.group == "overhead_grid"
	for layer: Node2D in [world.decor_back_layer, world.decor_front_layer, world.entities_layer, world.portals_layer]:
		layer.visible = not isolate
	world.ambience_particles.visible = not isolate
	world.cloud_shadow_overlay.visible = not isolate


func _isolate(on: bool) -> void:
	_solo = on
	_show_layers()


func _inspect() -> void:
	status.text = ""
	_show_layers()
	for child: Node in inspector.get_children():
		inspector.remove_child(child)
		child.queue_free()
	if canvas.group in Canvas.LAYERS:
		_palette()
	else:
		_objects()


func _choose_brush(symbol: String) -> void:
	canvas.brush = symbol
	_inspect()


func _palette() -> void:
	var room: Dictionary = canvas.room
	var atlas := world.ground_layer.tile_set.get_source(0) as TileSetAtlasSource
	_toggle(inspector, "仅查看当前图层", _isolate).set_pressed_no_signal(_solo)
	var palette := GridContainer.new()
	palette.columns = 5
	inspector.add_child(palette)
	for key: String in room.legend:
		var tile: Variant = room.legend[key]
		var button: Button = _action(palette, "", _choose_brush.bind(key))
		button.custom_minimum_size = Vector2(46, 46)
		button.toggle_mode = true
		button.button_pressed = key == canvas.brush
		if tile == null:
			button.text = "×"
			button.tooltip_text = "擦除"
		else:
			button.tooltip_text = "图块 %s   (%d, %d)" % [key, tile[0], tile[1]]
			var texture := AtlasTexture.new()
			texture.atlas = atlas.texture
			texture.region = atlas.get_tile_texture_region(Vector2i(tile[0], tile[1]))
			button.icon = texture
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _object_name(i: int) -> String:
	var obj: Variant = canvas.entries()[i]
	match canvas.group:
		"spawn_points":
			return canvas.room.spawn_points.keys()[i]
		"collision_rects":
			return "碰撞框 %d   ·   %d × %d" % [i + 1, obj[2], obj[3]]
		"decorations":
			return "%d   %s" % [i + 1, obj.sprite_path.get_file()]
		"npcs":
			return DataManager.get_npc(obj.npc_id).name
		"interactables":
			return DataManager.get_interactable(obj.id).display_name
	return obj.get("label", obj.id)


func _options(values: Array, selected: int, callback: Callable) -> OptionButton:
	var menu := OptionButton.new()
	menu.fit_to_longest_item = false
	menu.focus_mode = Control.FOCUS_NONE
	for value: String in values:
		menu.add_item(value)
	menu.select(selected)
	if callback.is_valid():
		menu.item_selected.connect(callback)
	inspector.add_child(menu)
	return menu


func _note(text: String) -> void:
	var label: Label = _label(inspector, text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _objects() -> void:
	var names: Array = []
	var group: String = canvas.group
	for i: int in range(canvas.entries().size()):
		names.append(_object_name(i))
	if canvas.index >= 0:
		var menu: OptionButton = _options(names, canvas.index, _select)
		menu.tooltip_text = "%d / %d" % [canvas.index + 1, names.size()]
		var point: Vector2 = canvas.point(canvas.index)
		var pos: HBoxContainer = _row(inspector)
		for axis: int in range(2):
			var number := SpinBox.new()
			number.prefix = "XY"[axis]
			number.max_value = canvas.bounds()[axis] - 1
			number.value = point[axis]
			number.custom_minimum_size.x = 113
			number.value_changed.connect(_coordinate.bind(axis), CONNECT_DEFERRED)
			pos.add_child(number)
		var item: Variant = canvas.entries()[canvas.index]
		if item is Dictionary:
			menu.tooltip_text += "    " + item.get("npc_id", item.get("id", item.get("sprite_path", "")))
		if group == "portals":
			_destinations(item)
		if group == "npcs" and DataManager.town.speed(item.npc_id) > 0:
			menu.tooltip_text += "\n圆点是登记位置，实际活动由作息表控制。"
		if group == "encounters" and item.has("patrol"):
			menu.tooltip_text += "\n移动巡逻起点不会改变后续途经点。"
		if group != "spawn_points" or names[canvas.index] != GameConstants.DEFAULT_SPAWN_KEY:
			_action(inspector, "移除所选", _remove)
	if group in ["spawn_points", "portals"]:
		_action(inspector, "新增" + Canvas.GROUPS[group], _add_link)
	elif group in ["npcs", "interactables", "encounters"]:
		_available()
	elif names.is_empty() and group == "decorations":
		_note("暂无装饰")


func _coordinate(value: float, axis: int) -> void:
	if canvas.index < 0:
		return
	var pos: Vector2 = canvas.point(canvas.index)
	pos[axis] = value
	canvas.begin()
	canvas.move_entry(pos)
	canvas.finish()


func _destinations(item: Dictionary) -> void:
	_label(inspector, "目的地", ACCENT)
	var names: Array = []
	for id: String in DataManager.rooms:
		names.append(DataManager.rooms[id].name)
	_options(names, DataManager.rooms.keys().find(item.target_room), _set_target)
	var keys: Array = _spawns(item.target_room)
	_options(keys, keys.find(item.target_spawn), _set_spawn.bind(keys))
	if item.has("requires_flag"):
		_note("通行条件   " + item.requires_flag)


func _spawns(id: String) -> Array:
	return canvas.room.spawn_points.keys() if id == canvas.room.id else DataManager.rooms[id].spawn_points.keys()


func _set_target(i: int) -> void:
	canvas.begin()
	var item: Dictionary = canvas.room.portals[canvas.index]
	item.target_room = DataManager.rooms.keys()[i]
	item.target_spawn = GameConstants.DEFAULT_SPAWN_KEY
	canvas.finish()


func _set_spawn(i: int, keys: Array) -> void:
	canvas.begin()
	canvas.room.portals[canvas.index].target_spawn = keys[i]
	canvas.finish()


func _remove() -> void:
	canvas.begin()
	if canvas.group == "spawn_points":
		canvas.room.spawn_points.erase(canvas.room.spawn_points.keys()[canvas.index])
	else:
		canvas.room[canvas.group].remove_at(canvas.index)
	canvas.index = mini(canvas.index, canvas.entries().size() - 1)
	canvas.finish()


func _add_link() -> void:
	var spawn: bool = canvas.group == "spawn_points"
	var keys: Array = canvas.room.spawn_points.keys() if spawn else []
	for door: Dictionary in canvas.room.portals:
		keys.append(door.id)
	var prefix: String = "spawn_" if spawn else "portal_"
	var n: int = 1
	while keys.has(prefix + str(n)):
		n += 1
	var id: String = prefix + str(n)
	canvas.begin()
	if spawn:
		canvas.room.spawn_points[id] = canvas.room.player_spawn.duplicate()
	else:
		canvas.room.portals.append({"id": id, "pos": canvas.room.player_spawn.duplicate(), "size": [32, 24],
			"target_room": canvas.room.id, "target_spawn": GameConstants.DEFAULT_SPAWN_KEY})
	canvas.index = canvas.entries().size() - 1
	canvas.finish()


func _available() -> void:
	var group: String = canvas.group
	var field: String = "npc_id" if group == "npcs" else "id"
	var ids: Array = []
	var catalog: Dictionary = {"npcs": DataManager.npcs, "interactables": DataManager.interactables, "encounters": DataManager.encounters}
	for id: String in catalog[group]:
		if group == "encounters":
			var placed: bool = false
			for other: Dictionary in DataManager.rooms.values():
				if other.id != canvas.room.id and other.get(group, []).any(func(e: Dictionary) -> bool: return e.id == id):
					placed = true
			if placed:
				continue
		else:
			var key: String = DataManager.get_npc(id).interactable_id if group == "npcs" else id
			if DataManager.get_interactable(key).room != canvas.room.id:
				continue
			if group == "interactables" and DataManager.npcs.values().any(func(n: Dictionary) -> bool: return n.interactable_id == id):
				continue
		if not canvas.entries().any(func(e: Dictionary) -> bool: return e[field] == id):
			ids.append(id)
	if ids.is_empty():
		if canvas.entries().is_empty():
			_note("暂无" + Canvas.GROUPS[group])
		return
	var menu: OptionButton = _options(ids, 0, Callable())
	_action(inspector, "放置登记项", func() -> void: _place(field, ids[menu.selected]))


func _place(field: String, id: String) -> void:
	var item: Dictionary = {field: id, "pos": canvas.room.player_spawn.duplicate()}
	if canvas.group == "encounters":
		item.merge({"size": [36, 32], "scale": 0.25})
	for original: Dictionary in canvas.base.get(canvas.group, []):
		if original[field] == id:
			item = original.duplicate(true)
	canvas.begin()
	var list: Array = canvas.room.get_or_add(canvas.group, [])
	list.append(item)
	canvas.index = list.size() - 1
	canvas.finish()


func _toggle_preview() -> void:
	if _busy:
		return
	_previewing = not _previewing
	canvas.visible = not _previewing
	toolbar.visible = not _previewing
	sidebar.visible = not _previewing
	preview.text = "返回编辑" if _previewing else "▶  走图预览"
	if _previewing:
		_show_layers()
		_view_room = canvas.room.id
		var key: String = GameConstants.DEFAULT_SPAWN_KEY
		if canvas.group == "spawn_points" and canvas.index >= 0:
			key = canvas.room.spawn_points.keys()[canvas.index]
		_travel(_view_room, key)
		GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	else:
		GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
		canvas.refresh()
		_inspect()
		canvas.update_view.call_deferred()


func _travel(id: String, key: String) -> void:
	if not _previewing:
		return
	_view_room = id
	var layout: Dictionary = canvas.room if id == canvas.room.id else DataManager.get_room(id)
	world.build_layout(layout, key)
	world.player.show()
	world.follower.show()
	status.text = "%s  ·  %s" % [layout.name, key]


func _process(_delta: float) -> void:
	if not _previewing:
		return
	var factor: float = minf(float(viewport.size.x) / GameConstants.WORLD_VIEWPORT_WIDTH, float(viewport.size.y) / GameConstants.WORLD_VIEWPORT_HEIGHT)
	var center: Vector2 = Vector2(viewport.size) * 0.5
	var extent: Vector2 = center / factor
	var room: Dictionary = DataManager.rooms[_view_room]
	var bounds: Vector2 = Vector2(room.width_tiles, room.height_tiles) * float(room.tile_size)
	var limit: Vector2 = extent.min(bounds * 0.5)
	var focus: Vector2 = world.player.position.clamp(limit, bounds - limit) + world.map_root.position
	viewport.canvas_transform = Transform2D(0.0, Vector2.ONE * factor, 0.0, (center - focus * factor).round())
	coordinates.text = "像素 %d, %d" % [world.player.position.x, world.player.position.y]


func physics_error() -> String:
	var player: Player = world.player
	var body := player.get_node("CollisionShape2D") as CollisionShape2D
	var areas: Array[CollisionShape2D] = []
	for door: MapPortal in world.portals_layer.get_children():
		areas.append(door.shape_node)
	for entity: Node in world.entities_layer.get_children():
		if entity is FieldEnemy:
			areas.append(entity.hitbox)
	for key: String in canvas.room.spawn_points:
		var pose: Transform2D = player.global_transform
		pose.origin = world.map_root.to_global(MapGeometry.vector(canvas.room.spawn_points[key]))
		if player.test_move(pose, Vector2.ZERO, null, 0.001, true):
			return "出生点 %s 与实体或墙体重叠" % key
		for area: CollisionShape2D in areas:
			if body.shape.collide(pose * body.transform, area.shape, area.global_transform):
				return "出生点 %s 与传送门或怪物重叠" % key
	return ""


func _perform(mode: String) -> void:
	if _busy or _previewing:
		return
	_busy = true
	status.text = "正在校验地图…"
	var current: Dictionary = canvas.room.duplicate(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_busy = false
	if current != canvas.room:
		status.text = "草稿已变化，请重新检查"
		return
	var error: String = physics_error()
	if not error.is_empty():
		status.text = "地图检查失败"
		_report(status.text, error)
		return
	var dest: String = "user://%s_%d_rooms.json" % [current.region, Time.get_ticks_usec()]
	var result: Dictionary = files.process(current, mode, dest)
	if not result.ok:
		status.text = "地图检查失败"
		_report(status.text, result.message)
		return
	status.text = result.message
	if mode == "save":
		_revisions[current.region] = files.revision
		canvas.base = current
		_changed()
		status.text = "已保存    " + files.source
	elif mode == "export":
		_report("已导出完整地域副本", result.message + "\n" + ProjectSettings.globalize_path(dest))


func _report(title: String, text: String) -> void:
	notice.title = title
	notice.dialog_text = text.left(600)
	notice.dialog_autowrap = true
	notice.popup_centered(Vector2i(620, 240))
