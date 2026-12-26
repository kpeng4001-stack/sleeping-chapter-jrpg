class_name SfxPlayer
extends Node

const SFX_PATHS: Dictionary = {
	"cursor": "res://assets/audio/sfx/sfx_cursor.wav",
	"confirm": "res://assets/audio/sfx/sfx_confirm.wav",
	"cancel": "res://assets/audio/sfx/sfx_cancel.wav",
	"page_turn": "res://assets/audio/sfx/sfx_page_turn.wav",
	"toast": "res://assets/audio/sfx/sfx_toast.wav",
	"type_raine": "res://assets/audio/sfx/sfx_type_raine.wav",
	"type_hilda": "res://assets/audio/sfx/sfx_type_hilda.wav",
	"type_narrator": "res://assets/audio/sfx/sfx_type_narrator.wav",
	"shield_hit": "res://assets/audio/sfx/sfx_shield_hit.wav",
	"shield_break": "res://assets/audio/sfx/sfx_shield_break.wav",
	"boost_up": "res://assets/audio/sfx/sfx_boost_up.wav",
}

var _stream_cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0


func _ready() -> void:
	for _i in range(6):
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		_players.append(ap)

	EventBus.sfx_requested.connect(play_sfx)
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.toast_requested.connect(_on_toast_requested)
	EventBus.path_action_menu_requested.connect(_on_path_action_menu_requested)
	EventBus.journal_toggle_requested.connect(_on_journal_toggle_requested)
	EventBus.interaction_target_changed.connect(_on_target_changed)


func _exit_tree() -> void:
	if EventBus.sfx_requested.is_connected(play_sfx):
		EventBus.sfx_requested.disconnect(play_sfx)
	if EventBus.dialogue_started.is_connected(_on_dialogue_started):
		EventBus.dialogue_started.disconnect(_on_dialogue_started)
	if EventBus.toast_requested.is_connected(_on_toast_requested):
		EventBus.toast_requested.disconnect(_on_toast_requested)
	if EventBus.path_action_menu_requested.is_connected(_on_path_action_menu_requested):
		EventBus.path_action_menu_requested.disconnect(_on_path_action_menu_requested)
	if EventBus.journal_toggle_requested.is_connected(_on_journal_toggle_requested):
		EventBus.journal_toggle_requested.disconnect(_on_journal_toggle_requested)
	if EventBus.interaction_target_changed.is_connected(_on_target_changed):
		EventBus.interaction_target_changed.disconnect(_on_target_changed)
	for ap in _players:
		if is_instance_valid(ap):
			ap.stop()
			ap.stream = null
	_players.clear()
	_stream_cache.clear()


func _on_dialogue_started() -> void:
	play_sfx("confirm", -6.0)


func _on_toast_requested(_message: String, _accent: String) -> void:
	play_sfx("toast", -4.0)


func _on_path_action_menu_requested(_target_info: Dictionary) -> void:
	play_sfx("cursor", -5.0)


func _on_journal_toggle_requested(_tab: int) -> void:
	play_sfx("page_turn", -5.0)


func _on_target_changed(target_info: Dictionary) -> void:
	if not target_info.is_empty():
		play_sfx("cursor", -14.0)


func play_sfx(sfx_key: String, volume_db: float = -4.0) -> void:
	if _players.is_empty():
		return
	var stream: AudioStream = _get_stream(sfx_key)
	if stream == null:
		return
	if DisplayServer.get_name() == "headless":
		return
	var ap: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	ap.stream = stream
	ap.volume_db = volume_db
	ap.play()


func _get_stream(sfx_key: String) -> AudioStream:
	if _stream_cache.has(sfx_key):
		return _stream_cache[sfx_key] as AudioStream
	var path: String = String(SFX_PATHS.get(sfx_key, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var st: AudioStream = load(path) as AudioStream
	_stream_cache[sfx_key] = st
	return st
