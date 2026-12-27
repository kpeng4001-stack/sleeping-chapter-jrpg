class_name MusicDirector
extends AudioLayer

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _library: Dictionary = {}
var _score: Dictionary = {}
var _scores: Dictionary = {}
var _region: String = ""
var _bag: Array[String] = []
var _unavailable: Dictionary = {}
var _return_track: String = ""
var _return_time: float = 0.0
var _return_cue: float = 0.0
var _flags: Dictionary = {}
var _layers: Array[AudioLayer] = []
var _stage: int = 0
var _wanted: int = 0
var _last: float = 0.0
var _cue: float = 0.0
var _beat: float = 0.0
var _length: float = 0.0
var _prepared: AudioStream


func _ready() -> void:
	super()
	_rng.randomize()
	for index: int in 2:
		var layer: AudioLayer = AudioLayer.new()
		add_child(layer)
		_layers.append(layer)


func route(region: String, override: String, config: Dictionary, seconds: float) -> void:
	var resume: bool = override.is_empty() and _region == region
	if resume and _return_track.is_empty():
		return
	var id: String = _return_track if resume else region
	if not override.is_empty():
		id = override
	if id.is_empty() or current_id == id:
		return
	var previous: String = current_id
	var previous_time: float = fposmod(position_seconds(), _length) if _length > 0.0 else 0.0
	var offset: float = _return_time if resume else 0.0
	if not switch_to(id, config.tracks, seconds, offset):
		return
	_library = config.tracks
	_scores = config.score
	if not override.is_empty():
		if _return_track.is_empty():
			_return_track = previous
			_return_time = previous_time
			_return_cue = _cue
	else:
		_return_track = ""
		if not resume:
			_region = region
			_unavailable.clear()
			_bag.assign(_scores.get(region, {}).get("alternates", []))
	_score = _scores.get(region if override.is_empty() else override, {})
	_begin_score(offset, resume)


func progress(flags: Dictionary) -> void:
	_flags.clear()
	for score: Dictionary in _scores.values():
		if score.has("flag") and flags.get(score.flag, false):
			_flags[score.flag] = true
	if _score.has("flag"):
		_wanted = int(_flags.has(_score.flag))


func pressure(health: float, broken: bool) -> void:
	if _score.is_empty() or _score.has("flag"):
		return
	if health <= 0.0:
		_set_stage(0, 0.0)
	elif health <= 0.3:
		_wanted = 2
	elif broken or health <= 0.65:
		_wanted = maxi(_wanted, 1)


func _begin_score(offset: float, resume: bool = false) -> void:
	_prepared = null
	_last = offset
	_length = _voices[_active].stream.get_length()
	_beat = 60.0 / float(_score.get("bpm", 120))
	var phrase: float = _beat * float(_score.get("bar", 4)) * 4.0
	_cue = floorf((_length + 0.02) / phrase) * phrase
	if absf(_cue - _length) < 0.02:
		_cue = _length
	_cue += float(_library[current_id].get("downbeat", 0.0))
	if resume:
		_cue = _return_cue
	elif _score.has("alternates"):
		_queue_next()
	_set_stage(int(_flags.has(_score.get("flag", ""))), offset, true)


func _set_stage(value: int, position: float, sync: bool = false) -> void:
	_wanted = value
	var elapsed: float = position - float(_library[current_id].get("downbeat", 0.0))
	for i: int in _layers.size():
		if not sync and (i < value) == (i < _stage):
			continue
		if i >= value:
			_layers[i].switch_to("", _library, 0.2)
			continue
		var part: String = _score.parts[i]
		var tempo: float = _library.get(part, {}).get("bpm", 0.0)
		var ratio: float = float(_score.bpm) / tempo if tempo > 0.0 else 0.0
		if not _layers[i].switch_to(part, _library, _beat, elapsed * ratio, ratio, true):
			_layers[i].switch_to("", _library, 0.2)
	_stage = value


func _queue_next() -> void:
	if _bag.is_empty():
		_bag.assign(_score.alternates)
		_bag.append(_region)
	for i: int in range(_bag.size() - 1, -1, -1):
		if _unavailable.has(_bag[i]) or not _library.get(_bag[i]) is Dictionary:
			_bag.remove_at(i)
	if _bag.is_empty() or (_bag.size() == 1 and _bag[0] == current_id):
		_bag.clear()
		return
	var index: int = _rng.randi_range(0, _bag.size() - 1)
	if _bag[index] == current_id:
		index = (index + _rng.randi_range(1, _bag.size() - 1)) % _bag.size()
	var next: String = _bag[index]
	_bag[index] = _bag.back()
	_bag[-1] = next


func _skip_piece(id: String) -> void:
	_unavailable[id] = true
	_bag.erase(id)
	_prepared = null
	_queue_next()


func _advance(position: float) -> void:
	var wrapped: bool = position < _last - _length * 0.5
	var origin: float = _library[current_id].get("downbeat", 0.0)
	if _score.has("alternates") and not _bag.is_empty():
		if wrapped:
			_cue -= _length
		var next: String = _bag.back()
		if position >= _cue:
			var start: float = position - _cue + float(_library.get(next, {}).get("downbeat", 0.0))
			if switch_to(next, _library, _beat * 2.0, start):
				_bag.pop_back()
				_begin_score(start)
				return
			_skip_piece(next)
		elif _prepared == null and _cue - position < _beat * float(_score.bar):
			_prepared = read_stream(_library.get(next, {}).get("path"))
			if _prepared == null:
				_skip_piece(next)
	var unit: float = _beat * (float(_score.bar) if _score.has("flag") else 1.0)
	var previous: float = _last - (_length if wrapped else 0.0)
	if _wanted != _stage and floorf((previous - origin) / unit) < floorf((position - origin) / unit):
		_set_stage(_wanted, position)
	_last = position


func _process(delta: float) -> void:
	if not _score.is_empty() and _voices[_active].playing:
		_advance(fposmod(position_seconds(), _length))
	super(delta)
	for layer: AudioLayer in _layers:
		layer.level = level
		layer.duck = duck
