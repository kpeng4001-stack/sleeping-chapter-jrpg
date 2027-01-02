class_name SfxPlayer
extends Node

enum Passage { WORLD, OPENING, BRIDGE }

const PITCH_STEPS: Array[float] = [1.0, 0.968, 1.032, 0.984, 1.022, 0.974, 1.016]
const VARIED_CUES: Array[String] = [
	"step_grass", "step_grass_b", "step_stone", "step_stone_b", "step_wood", "step_wood_b",
	"impact", "shield_hit", "swing", "bow", "flame", "gust", "skillet_bash", "slime",
	"golem", "bell_peck", "vent", "rail",
]

@onready var music: MusicDirector = MusicDirector.new()
@onready var ambience: AudioLayer = AudioLayer.new()
var levels: Dictionary = {}
var _config: Dictionary = {}
var _zone: Dictionary = {}
var _preferences := PreferenceFile.new()
var _step: int = 0
var _room_battle: String = ""
var _battle_track: String = ""
var _story: String = ""
var _stream_cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _target_id: String = ""
var _target_wait: float = 0.0
var _bridge_wait: float = 0.0
var _bridge_db: float = 0.0
var _notification_frame: int = -1
var _cue_frames: Dictionary[String, int] = {}
var _victory_voice: AudioStreamPlayer
var _in_dialogue: bool = false
var _passage: Passage = Passage.WORLD
var _night: bool = false
var _tap_wait: float = 0.0
var _pending_taps: Array[Dictionary] = []
var _pitch_idx: int = 0


func _ready() -> void:
	add_child(music)
	add_child(ambience)
	for index: int in range(6):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		_players.append(voice)
		voice.finished.connect(_on_voice_finished.bind(voice))
	EventBus.sfx_requested.connect(_on_sfx_requested)
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.toast_requested.connect(_on_toast_requested.unbind(2))
	EventBus.item_received.connect(_on_toast_requested.unbind(2))
	EventBus.interaction_target_changed.connect(_on_target_changed)
	EventBus.town_minute_changed.connect(_on_minute_changed)
	EventBus.footstep.connect(_on_footstep)
	EventBus.battle_music_changed.connect(_on_battle_music_changed)
	EventBus.save_completed.connect(_on_save_completed)


func configure(config: Dictionary, room: String, path: String = GameConstants.AUDIO_SETTINGS_PATH, minute: int = -1, on_title: bool = false) -> void:
	_passage = Passage.OPENING if on_title else Passage.WORLD
	_stream_cache.clear()
	_config = config
	var prefs: Dictionary = _preferences.read(path, "volume")
	for channel: String in GameConstants.AUDIO_CHANNELS:
		var value: Variant = prefs.get(channel)
		set_level(channel, int(clampf(value, 0, 100)) if value is int or value is float else int(config.levels[channel]))
	enter_room(room, minute)


func set_opening() -> void:
	_passage = Passage.OPENING
	_refresh_layers()


func set_prelude(active: bool) -> void:
	_passage = Passage.BRIDGE if active else Passage.WORLD
	_refresh_layers()


func set_level(channel: String, value: int) -> void:
	if channel not in GameConstants.AUDIO_CHANNELS:
		return
	levels[channel] = clampi(value, 0, 100)
	if channel == "music":
		music.level = levels[channel] / 100.0
	elif channel == "ambience":
		ambience.level = levels[channel] / 100.0
	else:
		if channel == "effects" and levels[channel] == 0:
			_pending_taps.clear()
			_tap_wait = 0.0
			if _victory_voice != null:
				_victory_voice.stop()
				_on_voice_finished(_victory_voice)
		for voice: AudioStreamPlayer in _players:
			if voice.get_meta("channel", "") == channel:
				voice.volume_linear = levels[channel] / 100.0 * float(voice.get_meta("gain"))


func _process(delta: float) -> void:
	if _tap_wait > 0.0:
		_tap_wait -= delta
		if _tap_wait <= 0.0 and not _pending_taps.is_empty():
			var tap: Dictionary = _pending_taps.pop_front()
			_play_taps(tap.key, tap.db)
	if _target_wait > 0.0:
		_target_wait -= delta
		if _target_wait <= 0.0 and not _in_dialogue and _battle_track.is_empty():
			play_sfx("cursor", -17.0)
	if _bridge_wait > 0.0:
		_bridge_wait -= delta
		if _bridge_wait <= 0.0:
			play_sfx("bridge", _bridge_db)


func save_levels(changed: bool = true) -> Error:
	return _preferences.write(levels, changed)


func drain() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	_config = {}
	_zone = {}
	_pending_taps.clear()
	_stream_cache.clear()
	var pending: Array[WeakRef] = []
	for voice: AudioStreamPlayer in find_children("*", "AudioStreamPlayer", true, false):
		if voice.has_stream_playback():
			pending.append(weakref(voice.get_stream_playback()))
		voice.stop()
		voice.stream = null
	var deadline: int = Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < deadline and pending.any(func(ref: WeakRef) -> bool: return ref.get_ref() != null):
		await get_tree().process_frame


func _exit_tree() -> void:
	for voice: AudioStreamPlayer in _players:
		voice.stop()
		voice.stream = null
	_stream_cache.clear()


func enter_room(room: String, minute: int) -> void:
	if _config.is_empty():
		return
	_night = _is_night(minute)
	_target_id = ""
	_target_wait = 0.0
	_bridge_wait = 0.0
	_pending_taps.clear()
	_tap_wait = 0.0
	_room_battle = _config.battle_rooms.get(room, _config.battle_default)
	_zone = _config.zones.get(_config.rooms.get(room, ""), {})
	_step = 0
	_refresh_layers()


func _is_night(minute: int) -> bool:
	var night: Dictionary = _config.night
	return minute >= night.start or (minute >= 0 and minute < night.end)


func _on_minute_changed(minute: int) -> void:
	if _config.is_empty():
		return
	var night: bool = _is_night(minute)
	if _night == night:
		return
	_night = night
	_refresh_layers(_config.night.fade_seconds)


func _refresh_layers(fade_seconds: float = 0.0) -> void:
	if _zone.is_empty():
		return
	var zone: Dictionary = _zone
	if _passage == Passage.BRIDGE:
		zone = _config.zones[_config.prelude_zone]
	var track: String = zone.music
	var environment: String = zone.ambience
	if _night and _passage == Passage.WORLD:
		track = _config.night.music.get(track, track)
		environment = _config.night.ambience.get(environment, environment)
	if _passage == Passage.OPENING:
		track = _config.get("opening_track", track)
		environment = ""
	var override: String = _story
	if not _battle_track.is_empty():
		override = _battle_track
		environment = ""
	var duration: float = fade_seconds if fade_seconds > 0.0 else _config.fade_seconds
	music.route(track, override, _config, duration)
	if not ambience.switch_to(environment, _config.ambience, duration):
		ambience.switch_to("", _config.ambience, duration)


func _on_battle_music_changed(encounter_id: String) -> void:
	if _config.is_empty():
		return
	_battle_track = "" if encounter_id.is_empty() else _config.encounters.get(encounter_id, _room_battle)
	if _battle_track.is_empty() and _victory_voice != null:
		if _victory_voice.playing and _victory_voice.stream == _stream_cache.get("victory"):
			var fade: Tween = create_tween()
			fade.tween_method(_fade_victory.bind(_victory_voice), _victory_voice.volume_linear, 0.0, 0.15)
		_on_voice_finished(_victory_voice)
	_refresh_layers()


func _on_voice_finished(voice: AudioStreamPlayer) -> void:
	if voice == _victory_voice:
		_victory_voice = null
		music.duck = db_to_linear(_config.duck_db) if _in_dialogue else 1.0


func _fade_victory(level: float, voice: AudioStreamPlayer) -> void:
	if voice.stream == _stream_cache.get("victory"):
		voice.volume_linear = minf(level, voice.volume_linear)
		if level <= 0.0:
			voice.stop()


func _on_footstep() -> void:
	if _zone.is_empty() or not _battle_track.is_empty():
		return
	var steps: Array = _zone.steps
	play_sfx(steps[_step % steps.size()], -15.0)
	_step += 1


func _on_save_completed(slot: int) -> void:
	if slot != GameConstants.AUTO_SLOT:
		_notification_frame = Engine.get_process_frames()
		play_sfx("save", -6.0)


func _on_dialogue_started(payload: Dictionary) -> void:
	if _config.is_empty():
		return
	_in_dialogue = true
	_story = _config.story.get(payload.get("meta", {}).get("dialogue_id", ""), "")
	_refresh_layers()
	music.duck = db_to_linear(_config.duck_db)
	ambience.duck = music.duck


func _on_dialogue_finished(_meta: Dictionary) -> void:
	_in_dialogue = false
	music.duck = 1.0
	ambience.duck = 1.0
	_story = ""
	_refresh_layers()


func _on_toast_requested() -> void:
	if _notification_frame == Engine.get_process_frames():
		return
	_notification_frame = Engine.get_process_frames()
	play_sfx("toast", -8.0)


func _on_target_changed(target_info: Dictionary) -> void:
	var id: String = target_info.get("id", "")
	if _config.is_empty() or _target_id == id:
		return
	_target_id = id
	_target_wait = 0.0 if id.is_empty() else float(_config.target_delay)


func _on_sfx_requested(key: String, volume_db: float) -> void:
	if _config.is_empty():
		return
	match key:
		"pipe_call", "pipe_last", "lid_reply":
			_play_taps(key, volume_db)
			return
		"bridge":
			_bridge_wait = _config.bridge_delay
			_bridge_db = volume_db
			return
		"wind_dial":
			_notification_frame = Engine.get_process_frames()
		"boost_up", "page_turn", "cursor", "scan", "quill":
			var frame: int = Engine.get_process_frames()
			if _cue_frames.get(key, -1) == frame:
				return
			_cue_frames[key] = frame
	play_sfx(key, volume_db)


func _play_taps(key: String, volume_db: float) -> void:
	if levels.effects == 0:
		return
	if _tap_wait > 0.0:
		_pending_taps.append({"key": key, "db": volume_db})
		return
	play_sfx(key, volume_db)
	var stream: AudioStream = _stream_cache.get(key)
	if stream != null:
		_tap_wait = stream.get_length()


func play_sfx(sfx_key: String, volume_db: float = -4.0) -> void:
	if _config.is_empty() or _players.is_empty() or not is_finite(volume_db):
		return
	var channel: String = "dialogue" if sfx_key.begins_with("type_") else "effects"
	if levels[channel] == 0:
		return
	if not _stream_cache.has(sfx_key):
		var stream: AudioStream = AudioLayer.read_stream(_config.sfx.get(sfx_key))
		if stream == null:
			return
		_stream_cache[sfx_key] = stream
	var chosen: int = _next_idx
	for offset: int in range(_players.size()):
		var candidate: int = (_next_idx + offset) % _players.size()
		if not _players[candidate].playing:
			chosen = candidate
			break
		if offset == _players.size() - 1 and channel == "dialogue":
			return
	var voice: AudioStreamPlayer = _players[chosen]
	if voice == _victory_voice:
		_on_voice_finished(voice)
	_next_idx = (chosen + 1) % _players.size()
	voice.stream = _stream_cache[sfx_key]
	if sfx_key in VARIED_CUES:
		voice.pitch_scale = PITCH_STEPS[_pitch_idx]
		_pitch_idx = (_pitch_idx + 1) % PITCH_STEPS.size()
	elif sfx_key.begins_with("type_"):
		voice.pitch_scale = 0.985 + 0.015 * float(_pitch_idx % 3)
		_pitch_idx = (_pitch_idx + 1) % PITCH_STEPS.size()
	else:
		voice.pitch_scale = 1.0
	voice.set_meta("channel", channel)
	voice.set_meta("gain", db_to_linear(volume_db))
	voice.volume_linear = db_to_linear(volume_db) * levels[channel] / 100.0
	if sfx_key == "victory" and not _battle_track.is_empty():
		_victory_voice = voice
		music.duck = db_to_linear(_config.victory_duck_db)
	if DisplayServer.get_name() != "headless":
		voice.play()
