class_name MenuCommands
extends RefCounted

var _mode: GameConstants.UIMode
var _revision: int = 0
var _held: Dictionary[Button, Array] = {}


func _init(mode: GameConstants.UIMode) -> void:
	_mode = mode


func bind_button(button: Button, action: Callable) -> void:
	button.button_down.connect(_begin.bind(button))
	button.pressed.connect(_activate.bind(button, action))


func invalidate() -> void:
	_revision += 1


func _begin(button: Button) -> void:
	_held[button] = [_revision, GameState.ui_revision]


func _activate(button: Button, action: Callable) -> void:
	var held_at: Array = _held.get(button, [])
	_held.erase(button)
	if not held_at.is_empty() and held_at != [_revision, GameState.ui_revision]:
		return
	if GameState.ui_mode != _mode or button.disabled or not button.is_visible_in_tree():
		return
	if button.get_mouse_filter_with_override() != Control.MOUSE_FILTER_IGNORE:
		action.call()
