class_name AudioLayer
extends Node

var current_id: String = ""
var level: float = 1.0
var duck: float = 1.0
var _voices: Array[AudioStreamPlayer] = []
var _active: int = 0
var _fade: float = 1.0
var _duration: float = 1.0
var _gains: Vector2 = Vector2.ZERO
var _power: Vector2 = Vector2.ZERO
var _start_power: Vector2 = Vector2.ZERO
var _duck_level: float = 1.0


func _ready() -> void:
	for index: int in range(2):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)


func position_seconds() -> float:
	return _voices[_active].get_playback_position() if not current_id.is_empty() else 0.0


static func read_stream(path: Variant) -> AudioStream:
	if not path is String or path.is_empty() or not ResourceLoader.exists(path, "AudioStream"):
		return null
	var stream: AudioStream = load(path) as AudioStream
	return stream if stream != null and stream.get_length() > 0.0 else null


func switch_to(id: String, library: Dictionary, seconds: float, offset: float = 0.0, pitch: float = 1.0, sync: bool = false) -> bool:
	if _voices.is_empty() or not is_finite(seconds) or seconds < 0.0 or not is_finite(offset) or not is_finite(pitch) or pitch <= 0.0:
		return false
	if current_id == id and not sync:
		return true
	var stream: AudioStream
	var gain: float = 0.0
	if not id.is_empty():
		var track: Variant = library.get(id)
		if not track is Dictionary:
			return false
		var db: Variant = track.get("gain_db", 0.0)
		if typeof(db) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(db) or db > 0.0:
			return false
		stream = read_stream(track.get("path"))
		if stream == null:
			return false
		gain = db_to_linear(db)
	var next: int = 1 - _active
	if sync or _voices[next].stream != stream:
		if _power[next] > _power[_active]:
			next = _active
		var voice: AudioStreamPlayer = _voices[next]
		voice.stop()
		voice.stream = stream
		voice.pitch_scale = pitch
		voice.volume_linear = 0.0
		_power[next] = 0.0
		if stream != null and DisplayServer.get_name() != "headless":
			voice.play(fposmod(offset, stream.get_length()))
	_gains[next] = gain
	_start_power = _power
	_active = next
	_duration = seconds
	_fade = 0.0
	current_id = id
	return true


func _process(delta: float) -> void:
	if not is_equal_approx(_duck_level, duck):
		var response: float = 15.0 if duck < _duck_level else 5.0
		_duck_level = lerpf(_duck_level, duck, 1.0 - exp(-delta * response))
	if _fade < 1.0:
		_fade = minf(1.0, _fade + delta / _duration) if _duration > 0.0 else 1.0
		var blend: float = 0.5 - 0.5 * cos(PI * _fade)
		_power = _start_power * (1.0 - blend)
		if not current_id.is_empty():
			_power[_active] += blend
	for i: int in _voices.size():
		var voice: AudioStreamPlayer = _voices[i]
		if voice.stream == null:
			continue
		voice.volume_linear = level * _duck_level * sqrt(_power[i]) * _gains[i]
		if i != _active and _fade >= 1.0:
			voice.stop()
			voice.stream = null


func _exit_tree() -> void:
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
		voice.stream = null
