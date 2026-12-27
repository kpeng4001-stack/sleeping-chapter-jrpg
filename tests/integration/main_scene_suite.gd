extends RefCounted

var _main: Node


func _press(action: String) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	_main.get_viewport().push_input(event, true)


func _key(code: Key, shift: bool = false) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.shift_pressed = shift
		event.pressed = down
		_main.get_viewport().push_input(event, true)


func _pointer_button(button: MouseButton, point: Vector2 = Vector2(540, 480)) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = point
		event.pressed = down
		_main.get_viewport().push_input(event, true)
