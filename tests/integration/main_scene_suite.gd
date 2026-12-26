extends RefCounted

var _main: Node


func _press(action: String) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	_main.get_viewport().push_input(event, true)
