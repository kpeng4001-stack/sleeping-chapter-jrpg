class_name SfxPlayer
extends Node

var music: AudioLayer = AudioLayer.new()
var ambience: AudioLayer = AudioLayer.new()
var levels: Dictionary = {}
var _config: Dictionary = {}
var _zone: Dictionary = {}
var _path: String
var _step: int = 0
var _battle: String = ""
var _story: String = ""
var _pending_story: String = ""
var _resume_id: String = ""
var _resume_position: float = 0.0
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
	EventBus.dialogue_requested.connect(_on_dialogue_requested)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.toast_requested.connect(_on_toast_requested.unbind(2))
	EventBus.item_received.connect(_on_toast_requested.unbind(2))
	EventBus.path_action_menu_requested.connect(_on_path_action_menu_requested)
	EventBus.journal_toggle_requested.connect(_on_journal_toggle_requested)
	EventBus.interaction_target_changed.connect(_on_target_changed)
	EventBus.room_loaded.connect(_on_room_loaded)
	EventBus.footstep.connect(_on_footstep)
	EventBus.battle_music_changed.connect(_on_battle_music_changed)
	EventBus.save_completed.connect(_on_save_completed)


func configure(config: Dictionary, room: String, path: String = GameConstants.AUDIO_SETTINGS_PATH) -> void:
	_config = config
	_path = path
	var prefs: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(path) and prefs.load(path) != OK:
		prefs.clear()
	for channel: String in GameConstants.AUDIO_CHANNELS:
		var value: Variant = prefs.get_value("volume", channel, config.levels[channel])
		set_level(channel, int(value) if value is int or value is float else int(config.levels[channel]))
	_on_room_loaded(room)


func set_level(channel: String, value: int) -> void:
	if channel not in GameConstants.AUDIO_CHANNELS:
		return
	levels[channel] = clampi(value, 0, 100)
	if channel == "music":
		music.level = levels[channel] / 100.0
	elif channel == "ambience":
		ambience.level = levels[channel] / 100.0
	else:
		if channel == "effects" and levels[channel] == 0 and _victory_voice != null:
			_victory_voice.stop()
			_on_voice_finished(_victory_voice)
		for voice: AudioStreamPlayer in _players:
			if voice.get_meta("channel", "") == channel:
				voice.volume_linear = levels[channel] / 100.0 * float(voice.get_meta("gain"))


func _process(delta: float) -> void:
	if _target_wait > 0.0:
		_target_wait -= delta
		if _target_wait <= 0.0 and not _in_dialogue and _battle.is_empty():
			play_sfx("cursor", -17.0)
	if _bridge_wait > 0.0:
		_bridge_wait -= delta
		if _bridge_wait <= 0.0:
			play_sfx("bridge", _bridge_db)


func save_levels() -> Error:
	var prefs: ConfigFile = ConfigFile.new()
	for channel: String in levels:
		prefs.set_value("volume", channel, levels[channel])
	return prefs.save(_path)


func _exit_tree() -> void:
	for voice: AudioStreamPlayer in _players:
		voice.stop()
		voice.stream = null
	_stream_cache.clear()


func _on_room_loaded(room: String) -> void:
	if _config.is_empty():
		return
	_target_id = ""
	_target_wait = 0.0
	_bridge_wait = 0.0
	_zone = _config.zones.get(_config.rooms.get(room, ""), {})
	_step = 0
	_refresh_layers()


func _refresh_layers() -> void:
	if _zone.is_empty():
		return
	var track: String = _zone.music
	var environment: String = _zone.ambience
	if not _battle.is_empty():
		track = _config.encounters.get(_battle, _config.battle_default)
		environment = ""
	elif not _story.is_empty():
		track = _story
	var override: bool = not _battle.is_empty() or not _story.is_empty()
	if override and _resume_id.is_empty():
		_resume_id = music.current_id
		_resume_position = music.position_seconds()
	var resume: bool = not override and _resume_id == track
	music.switch_to(track, _config.tracks, _config.fade_seconds, _resume_position if resume else 0.0)
	ambience.switch_to(environment, _config.ambience, _config.fade_seconds)
	if not override:
		_resume_id = ""


func _on_battle_music_changed(encounter_id: String) -> void:
	_battle = encounter_id
	if _battle.is_empty() and _victory_voice != null:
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
	if _zone.is_empty() or not _battle.is_empty():
		return
	var steps: Array = _zone.steps
	play_sfx(steps[_step % steps.size()], -15.0)
	_step += 1


func _on_save_completed(slot: int) -> void:
	if slot != GameConstants.AUTO_SLOT:
		_notification_frame = Engine.get_process_frames()
		play_sfx("save", -6.0)


func _on_dialogue_requested(payload: Dictionary) -> void:
	if _config.is_empty():
		return
	_pending_story = _config.story.get(payload.get("meta", {}).get("dialogue_id", ""), "")


func _on_dialogue_started() -> void:
	if _config.is_empty():
		return
	_in_dialogue = true
	_story = _pending_story
	_pending_story = ""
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


func _on_path_action_menu_requested(_target_info: Dictionary) -> void:
	play_sfx("cursor", -5.0)


func _on_journal_toggle_requested(_tab: int) -> void:
	play_sfx("page_turn", -5.0)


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


func play_sfx(sfx_key: String, volume_db: float = -4.0) -> void:
	if _config.is_empty() or _players.is_empty():
		return
	var channel: String = "dialogue" if sfx_key.begins_with("type_") else "effects"
	if levels[channel] == 0:
		return
	if not _stream_cache.has(sfx_key):
		var path: String = _config.sfx.get(sfx_key, "")
		if path.is_empty() or not ResourceLoader.exists(path):
			return
		_stream_cache[sfx_key] = load(path) as AudioStream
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
	voice.set_meta("channel", channel)
	voice.set_meta("gain", db_to_linear(volume_db))
	voice.volume_linear = db_to_linear(volume_db) * levels[channel] / 100.0
	if sfx_key == "victory" and not _battle.is_empty():
		_victory_voice = voice
		music.duck = db_to_linear(_config.victory_duck_db)
	if DisplayServer.get_name() != "headless":
		voice.play()
