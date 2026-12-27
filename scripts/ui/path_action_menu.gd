class_name PathActionMenu
extends Control

@onready var target_label: Label = $MenuPanel/MenuVBox/Header/TargetLabel
@onready var buttons_vbox: VBoxContainer = $MenuPanel/MenuVBox/ButtonsVBox
@onready var desc_label: Label = $MenuPanel/MenuVBox/DescLabel

var _open: bool = false
var _target_id: String = ""
var _actions: Array[Dictionary] = []
var _buttons: Array[Button] = []
var _selected_idx: int = 0


func _ready() -> void:
	visible = false
	$MenuPanel/MenuVBox/Header/Close.pressed.connect(close_menu)
	EventBus.path_action_menu_requested.connect(open_for_target)


func is_menu_open() -> bool:
	return _open


func open_for_target(target_info: Dictionary) -> void:
	var tid: String = String(target_info.get("id", ""))
	if _open or not GameState.can_player_move() or not DataManager.interactables.has(tid):
		return
	_target_id = tid
	_actions = GameState.get_party_path_actions(tid)
	if GameState.is_commission_contact(tid):
		_actions.append({
			"id": CommissionBoard.MENU_ID, "name": CommissionBoard.MENU_NAME, "actor_name": "代办",
			"portrait": GameConstants.DEFAULT_PORTRAIT_PATH, "description": "每天换新委托，接下的委托不过期。"
		})
	if _actions.is_empty():
		return

	target_label.text = "%s　·　地图指令" % String(target_info.get("display_name", tid))
	_rebuild_buttons()
	_selected_idx = 0
	_update_selection()

	_open = true
	visible = true
	GameState.set_ui_mode(GameConstants.UIMode.PATH_ACTION)
	EventBus.sfx_requested.emit("cursor", -5.0)


func close_menu() -> void:
	if not _open:
		return
	_open = false
	visible = false
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	EventBus.path_action_menu_closed.emit()


func _rebuild_buttons() -> void:
	for child in buttons_vbox.get_children():
		buttons_vbox.remove_child(child)
		child.queue_free()
	_buttons.clear()

	for i in range(_actions.size()):
		var pa: Dictionary = _actions[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.custom_minimum_size = Vector2(360.0, 60.0)
		btn.icon = DataManager.load_texture(pa.portrait)
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 48)
		btn.add_theme_constant_override("h_separation", 15)
		var idx_copy: int = i
		btn.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseMotion and not event.relative.is_zero_approx():
				_select(idx_copy)
		)
		btn.pressed.connect(func() -> void: _execute_action(idx_copy))
		buttons_vbox.add_child(btn)
		_buttons.append(btn)


func _select(index: int) -> void:
	var next: int = wrapi(index, 0, _buttons.size())
	if _selected_idx != next:
		AtlasMotion.focus(_buttons[_selected_idx], _buttons[next])
		_selected_idx = next
		_update_selection()


func _update_selection() -> void:
	for i in range(_buttons.size()):
		var btn: Button = _buttons[i]
		var pa: Dictionary = _actions[i]
		var actor_name: String = String(pa.get("actor_name", ""))
		var action_name: String = String(pa.get("name", ""))
		var cost_item: String = pa.get("cost_item", "")
		var tag: String = "  ·  有线索" if pa.get("has_reaction", false) else ""
		if pa.get("used", false):
			tag = "  ·  已记下"
		elif not cost_item.is_empty():
			var item_info: Dictionary = DataManager.get_item(cost_item)
			var item_name: String = String(item_info.get("name", cost_item))
			tag = "　%s ×1　持有 %d" % [item_name, GameState.get_item_count(cost_item)]
		btn.text = "  %s    %s%s" % [actor_name, action_name, tag]
		btn.theme_type_variation = &"IconChosen" if i == _selected_idx else &"IconOrder"

	if _selected_idx >= 0 and _selected_idx < _actions.size():
		desc_label.text = String(_actions[_selected_idx].get("description", ""))


func _execute_action(idx: int) -> void:
	if not _open or idx < 0 or idx >= _actions.size():
		return
	var pa: Dictionary = _actions[idx]
	var action_id: String = String(pa.get("id", ""))
	var target_copy: String = _target_id
	close_menu()

	if action_id == CommissionBoard.MENU_ID:
		GameState.open_commissions(target_copy)
		return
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
		_select(_selected_idx - 1)
		return true
	if event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_select(_selected_idx + 1)
		return true
	if event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_execute_action(_selected_idx)
		return true
	return true
