extends Node

const SessionFiles := preload("res://tests/integration/session_files.gd")

var _files: SessionFiles = SessionFiles.new()
var _scene_number: int = 0
var _released: Array[WeakRef] = []


func _exit_tree() -> void:
	if not _files.clean():
		push_error("Replay could not clear temporary files")


func _make_main() -> Node:
	_scene_number += 1
	var directory: String = _files.root.path_join(str(_scene_number))
	var scene: Node = preload("res://scenes/main.tscn").instantiate()
	scene.save_system = SaveSystem.new(directory)
	scene.audio_path = directory.path_join("audio.cfg")
	return scene


func _release_scene(scene: Node) -> void:
	_released.append(weakref(scene))
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		_released.append(weakref(player))
		if player.has_stream_playback():
			_released.append(weakref(player.get_stream_playback()))
	scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_released = _released.filter(_still_alive)


func _still_alive(reference: WeakRef) -> bool:
	return reference.get_ref() != null


func _finish_replay(scene: Node, status: int = 0) -> void:
	if scene != null:
		await _release_scene(scene)
	if DisplayServer.get_name() != "headless":
		var started: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - started < 400 or (_released.any(_still_alive) and Time.get_ticks_msec() - started < 2000):
			await get_tree().process_frame
	var cleaned: bool = _files.clean()
	if _released.any(_still_alive) or not cleaned:
		push_error("Replay leaked scene, audio playback or files")
		status = 1
	else:
		print("Replay released")
	get_tree().quit(status)
