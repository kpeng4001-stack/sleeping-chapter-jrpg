class_name PathActionMenu
extends Control

@onready var target_label: Label = $MenuPanel/MenuVBox/TargetLabel
@onready var buttons_vbox: VBoxContainer = $MenuPanel/MenuVBox/ButtonsVBox
@onready var desc_label: Label = $MenuPanel/MenuVBox/DescLabel

var _open: bool = false
var _target_id: String = ""
var _actions: Array[Dictionary] = []
var _buttons: Array[Button] = []
var _selected_idx: int = 0


func _ready() -> void:
	visible = false
	EventBus.path_action_menu_requested.connect(open_for_target)


func is_menu_open() -> bool:
	return _open


func open_for_target(target_info: Dictionary) -> void:
	var tid: String = String(target_info.get("id", ""))
	if tid == "":
		return
	_target_id = tid
	_actions = GameState.get_party_path_actions()
	if _actions.is_empty():
		return

	target_label.text = "✦ 对『%s』发动地图指令" % String(target_info.get("display_name", tid))
	_rebuild_buttons()
	_selected_idx = 0
	_update_selection()

	_open = true
	visible = true
	GameState.set_ui_mode(GameConstants.UIMode.PATH_ACTION)


func close_menu() -> void:
	if not _open:
		return
	_open = false
	visible = false
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	EventBus.path_action_menu_closed.emit()


func _rebuild_buttons() -> void:
	for child in buttons_vbox.get_children():
		child.queue_free()
	_buttons.clear()

	var interact_data: Dictionary = DataManager.get_interactable(_target_id)
	var pa_map: Dictionary = interact_data.get("path_actions", {})

	for i in range(_actions.size()):
		var pa: Dictionary = _actions[i]
		var pa_id: String = String(pa.get("id", ""))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(360.0, 44.0)
		var idx_copy: int = i
		btn.mouse_entered.connect(func() -> void:
			_selected_idx = idx_copy
			_update_selection()
		)
		btn.pressed.connect(func() -> void: _execute_action(idx_copy))
		btn.set_meta("has_reaction", pa_map.has(pa_id))
		btn.set_meta("cost_item", String((pa_map.get(pa_id, {}) as Dictionary).get("cost_item", "")))
		buttons_vbox.add_child(btn)
		_buttons.append(btn)


func _update_selection() -> void:
	for i in range(_buttons.size()):
		var btn: Button = _buttons[i]
		var pa: Dictionary = _actions[i]
		var actor_name: String = String(pa.get("actor_name", ""))
		var action_name: String = String(pa.get("name", ""))
		var has_reaction: bool = bool(btn.get_meta("has_reaction", false))
		var cost_item: String = String(btn.get_meta("cost_item", ""))
		var tag: String = " ★有反应" if has_reaction else ""
		if cost_item != "":
			var item_info: Dictionary = DataManager.get_item(cost_item)
			var item_name: String = String(item_info.get("name", cost_item))
			tag += " (需%s ×1, 持有%d)" % [item_name, GameState.get_item_count(cost_item)]
		var prefix: String = "▶ " if i == _selected_idx else "   "
		btn.text = "%s%s · 【%s】%s" % [prefix, actor_name, action_name, tag]
		btn.theme_type_variation = &"SelectedButton" if i == _selected_idx else &""

	if _selected_idx >= 0 and _selected_idx < _actions.size():
		desc_label.text = String(_actions[_selected_idx].get("description", ""))


func _execute_action(idx: int) -> void:
	if not _open or idx < 0 or idx >= _actions.size():
		return
	var pa: Dictionary = _actions[idx]
	var action_id: String = String(pa.get("id", ""))
	var target_copy: String = _target_id
	close_menu()

	var result: Dictionary = GameState.resolve_path_action(target_copy, action_id)
	var lines: Array = result.get("lines", [])
	if lines.is_empty():
		return
	EventBus.dialogue_requested.emit({
		"lines": lines,
		"actions": result.get("actions", []),
		"meta": {
			"type": GameConstants.META_TYPE_PATH_ACTION,
			"interactable_id": target_copy,
			"display_name": String(result.get("display_name", target_copy)),
			"action_name": String(result.get("action_name", action_id)),
		},
	})


func handle_input(event: InputEvent) -> bool:
	if not _open:
		return false
	if event.is_action_pressed(GameConstants.ACTION_CANCEL) or event.is_action_pressed(GameConstants.ACTION_PATH_ACTION):
		close_menu()
		return true
	if event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_selected_idx = (_selected_idx - 1 + _buttons.size()) % _buttons.size()
		_update_selection()
		return true
	if event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_selected_idx = (_selected_idx + 1) % _buttons.size()
		_update_selection()
		return true
	if event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_execute_action(_selected_idx)
		return true
	return true
