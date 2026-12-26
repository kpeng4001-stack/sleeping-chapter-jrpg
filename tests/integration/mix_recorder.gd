extends RefCounted

var _capture: AudioEffectCapture = AudioEffectCapture.new()
var _file: FileAccess
var _slot: int
var _peak: float = 0.0
var _context: String = ""


func begin(folder: String) -> bool:
	if DisplayServer.get_name() == "headless" or folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		return false
	var path: String = folder.path_join("prologue.wav")
	if FileAccess.file_exists(path):
		return false
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		return false
	_write_header(0)
	_slot = AudioServer.get_bus_effect_count(0)
	_capture.buffer_length = 3.0
	AudioServer.add_bus_effect(0, _capture)
	return true


func _write_header(size: int) -> void:
	var rate: int = int(AudioServer.get_mix_rate())
	_file.seek(0)
	_file.store_string("RIFF")
	_file.store_32(36 + size)
	_file.store_string("WAVEfmt ")
	_file.store_32(16)
	_file.store_16(1)
	_file.store_16(2)
	_file.store_32(rate)
	_file.store_32(4 * rate)
	_file.store_16(4)
	_file.store_16(16)
	_file.store_string("data")
	_file.store_32(size)


func sample(sound: SfxPlayer) -> void:
	if _file == null:
		return
	var context: String = "%s/%s  music trim %.1f dB" % [sound.music.current_id, sound.ambience.current_id, linear_to_db(sound.music.duck)]
	if context != _context:
		_context = context
		print("MIX %.3fs  %s" % [_capture.get_pushed_frames() / AudioServer.get_mix_rate(), context])
	_drain()


func _drain() -> void:
	var frames: int = _capture.get_frames_available()
	if frames == 0:
		return
	var samples: PackedVector2Array = _capture.get_buffer(frames)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(samples.size() * 4)
	for i: int in range(samples.size()):
		var frame: Vector2 = samples[i]
		_peak = maxf(_peak, maxf(absf(frame.x), absf(frame.y)))
		pcm.encode_s16(i * 4, clampi(roundi(frame.x * 32767.0), -32768, 32767))
		pcm.encode_s16(i * 4 + 2, clampi(roundi(frame.y * 32767.0), -32768, 32767))
	_file.store_buffer(pcm)


func finish() -> bool:
	if _file == null:
		return false
	var lost: int = _capture.get_discarded_frames()
	_drain()
	AudioServer.remove_bus_effect(0, _slot)
	var size: int = _file.get_position() - 44
	var valid: bool = _file.get_error() == OK and size > 0 and lost == 0 and _peak > 0.0 and _peak < 1.0
	_write_header(size)
	_file.flush()
	valid = valid and _file.get_error() == OK and _file.get_length() == size + 44
	_file.close()
	_file = null
	print("MIX %.2f dBFS sample peak, %d discarded frames, %d bytes" % [linear_to_db(_peak), lost, size])
	return valid
