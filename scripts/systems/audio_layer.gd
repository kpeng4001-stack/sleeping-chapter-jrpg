class_name AudioLayer
extends Node

var current_id: String = ""
var level: float = 1.0
var duck: float = 1.0
var _voices: Array[AudioStreamPlayer] = []
var _active: int = 0
var _fade: float = 1.0
var _duration: float = 1.0
var _gains: Array[float] = [0.0, 0.0]
var _outgoing: float = 0.0
var _duck_level: float = 1.0


func _ready() -> void:
	for index: int in range(2):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)


func position_seconds() -> float:
	return _voices[_active].get_playback_position() if not current_id.is_empty() else 0.0


func switch_to(id: String, library: Dictionary, seconds: float, offset: float = 0.0) -> void:
	if current_id == id:
		return
	var track: Dictionary = library.get(id, {})
	var stream: AudioStream = null
	if not id.is_empty():
		if track.is_empty() or not ResourceLoader.exists(track.path):
			return
		stream = load(track.path) as AudioStream
		if stream == null:
			return
	_outgoing = _gains[_active] * _fade
	_active = 1 - _active
	var voice: AudioStreamPlayer = _voices[_active]
	voice.stop()
	voice.stream = stream
	voice.volume_linear = 0.0
	_gains[_active] = db_to_linear(float(track.get("gain_db", 0.0))) if stream != null else 0.0
	_duration = seconds
	_fade = 0.0
	current_id = id
	if stream != null and DisplayServer.get_name() != "headless":
		voice.play(fmod(offset, stream.get_length()))


func _process(delta: float) -> void:
	_duck_level = move_toward(_duck_level, duck, delta * 2.0)
	_fade = minf(1.0, _fade + delta / _duration)
	_voices[_active].volume_linear = level * _duck_level * _fade * _gains[_active]
	var old: AudioStreamPlayer = _voices[1 - _active]
	if old.stream != null:
		old.volume_linear = level * _duck_level * (1.0 - _fade) * _outgoing
		if _fade >= 1.0:
			old.stop()
			old.stream = null


func _exit_tree() -> void:
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
		voice.stream = null
