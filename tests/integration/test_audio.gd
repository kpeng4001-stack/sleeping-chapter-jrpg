extends "res://tests/integration/main_scene_suite.gd"

const SessionFiles := preload("res://tests/integration/session_files.gd")

var _check: Callable


func run(parent: Node, check: Callable, root: String) -> void:
	_check = check
	_check_streams()
	_check_missing_audio(parent, root)
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	DirAccess.make_dir_recursive_absolute(root)
	var path: String = root.path_join("audio.cfg")
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = SaveSystem.new(root)
	_main.audio_path = path
	parent.add_child(_main)
	await parent.get_tree().process_frame
	await parent.get_tree().process_frame
	var sound: SfxPlayer = _main.sound
	_check.call(sound.music.current_id == "town" and sound.ambience.current_id.is_empty(), "Start with indoor music only")
	_check_cues(sound)
	await parent.get_tree().process_frame
	_check_taps(sound)
	_check_feedback(sound)
	_check_reading(sound)
	_check_stage_turns()
	_check_menu(sound, path)
	_check_preferences(root)
	_check_setting_files(root)
	_check_volume_retry(path)
	_check_night(sound)
	_check_rooms(sound)
	_check_fades(sound.music)
	_check_score(sound)
	_check_battle_rooms(sound)
	_check_phases(sound)
	_main.queue_free()
	await parent.get_tree().process_frame
	GameState.reset_new_game()
	SessionFiles.check_replay(_check, "res://tests/integration/ui_reel.tscn", ["--pages"])


func _check_missing_audio(parent: Node, root: String) -> void:
	var sound := SfxPlayer.new()
	parent.add_child(sound)
	var config: Dictionary = DataManager.audio.duplicate(true)
	var music: MusicDirector = sound.music
	music.route("missing", "", config, 1.0)
	_check.call(music.current_id.is_empty() and music._region.is_empty() and music._length == 0.0, "Missing first track leaves a silent layer")
	var absent: String = root.path_join("no_music.ogg")
	config.sfx.confirm = GameConstants.DEFAULT_PORTRAIT_PATH
	config.tracks.guardian.path = absent
	sound.configure(config, "room_wheat_town", root.path_join("missing.cfg"), 600)
	music._process(1.0)
	sound.play_sfx("confirm")
	_check.call(sound._next_idx == 0 and sound._stream_cache.is_empty(), "No pool slot or null cache for a non-audio resource")
	config.sfx.confirm = DataManager.audio.sfx.confirm
	sound.play_sfx("confirm")
	_check.call(sound._next_idx == 1 and sound._players[0].stream != null, "A corrected cue is playable immediately")
	sound.play_sfx("confirm", NAN)
	_check.call(sound._next_idx == 1, "Invalid volume cannot pollute a reusable voice")
	var original: Dictionary = music._score
	var order: Array[String] = music._bag.duplicate()
	music.route("town", "guardian", config, 0.4)
	_check.call(music.current_id == "town" and music._return_track.is_empty(), "No pending restoration for a missing override")
	_check.call(music._score == original and music._bag == order, "Retain the old arrangement and the queued piece")
	music.route("town", "", config, 0.4)
	music.route("road", "", config, 0.0)
	music._process(0.0)
	_check.call(music._power.is_finite() and music._power[music._active] == 1.0 and music._fade == 1.0, "Zero transition duration cannot produce NaN")
	music.route("ruin", "", config, NAN)
	_check.call(music.current_id == "road" and music._region == "road", "Reject bad timing before committing the route")
	music.route("road", "", config, 0.5)
	var failed: String = music._bag.back()
	config.tracks[failed].path = absent
	music._advance(music._cue - 0.1)
	_check.call(music._prepared == null and failed not in music._bag, "Drop an unreadable alternate before starting it")
	music._advance(music._cue + 0.01)
	_check.call(music.current_id not in ["road", failed], "Skip the missing piece and continue with a valid alternate")
	for id: String in config.score.town.alternates:
		config.tracks.erase(id)
	music.route("town", "", config, 0.5)
	music._advance(music._cue - 0.1)
	music._advance(music._cue + 0.01)
	_check.call(music.current_id == "town" and music._bag.is_empty(), "Fallback to the main loop with no alternates")
	config.tracks.erase("march")
	music.progress({"flag_prologue_seal_obtained": true})
	music._advance(0.1)
	music._advance(music._beat * 4.1)
	_check.call(music._layers[0].current_id.is_empty(), "Skip an unavailable stem")
	music.route("road", "battle", config, 0.33)
	music.route("road", "", config, 0.33)
	_check.call(music.current_id == "road" and music._region == "road", "Valid override and return still work")
	sound.free()


func _check_streams() -> void:
	for library: Dictionary in [DataManager.audio.tracks, DataManager.audio.ambience]:
		for entry: Dictionary in library.values():
			var stream: AudioStreamOggVorbis = load(entry.path) as AudioStreamOggVorbis
			_check.call(stream != null and stream.loop and stream.get_length() > 0, "Loop enabled " + entry.path)
			var decoder: AudioStreamPlayback = stream.instantiate_playback()
			decoder.start()
			var frames: PackedVector2Array = decoder.mix_audio(1.0, 2048)
			_check.call(frames.size() == 2048 and decoder.is_playing(), "Decode audio " + entry.path)
			decoder.stop()
	for path: String in DataManager.audio.sfx.values():
		var cue: AudioStreamWAV = load(path) as AudioStreamWAV
		_check.call(cue != null and cue.get_length() > 0 and cue.loop_mode == AudioStreamWAV.LOOP_DISABLED, "One-shot " + path)


func _check_cues(sound: SfxPlayer) -> void:
	var index: int = sound._next_idx
	EventBus.save_completed.emit(GameConstants.AUTO_SLOT)
	sound.play_sfx("missing_optional_sound")
	_check.call(index == sound._next_idx, "Autosave and unknown cues are silent")
	EventBus.save_completed.emit(1)
	_check.call(sound._players[index].stream.resource_path == DataManager.audio.sfx.save, "Manual save chime")
	EventBus.toast_requested.emit("Saved", GameConstants.TOAST_INFO)
	_check.call(sound._next_idx == (index + 1) % sound._players.size(), "Manual save notification does not double the chime")
	for cue: String in ["step_wood", "step_wood_b"]:
		index = sound._next_idx
		EventBus.footstep.emit()
		_check.call(sound._players[index].stream.resource_path == DataManager.audio.sfx[cue], "Alternate wood footsteps")
	var step_pitches: Array[float] = []
	for step_i: int in 3:
		var slot_idx: int = sound._next_idx
		EventBus.footstep.emit()
		step_pitches.append(sound._players[slot_idx].pitch_scale)
	_check.call(not is_equal_approx(step_pitches[0], step_pitches[1]) and step_pitches[1] >= 0.95 and step_pitches[1] <= 1.05, "Footsteps apply subtle organic pitch variation")
	var ui_slot: int = sound._next_idx
	sound.play_sfx("confirm")
	_check.call(is_equal_approx(sound._players[ui_slot].pitch_scale, 1.0), "UI confirmation chimes keep exact pitch")
	sound.set_level("dialogue", 0)
	index = sound._next_idx
	sound.play_sfx("type_raine")
	_check.call(index == sound._next_idx, "Muted text skips the pool")
	sound.play_sfx("confirm")
	_check.call(index != sound._next_idx, "Text mute does not mute UI")
	sound.set_level("dialogue", int(DataManager.audio.levels.dialogue))


func _check_menu(sound: SfxPlayer, path: String) -> void:
	_press(GameConstants.ACTION_AUDIO_MENU)
	_check.call(not _main.audio_menu.has_node("Heading") and not _main.audio_menu.has_node("Center/Panel/Column/Guide"), "Settings do not repeat their heading")
	_check.call(not _main.audio_menu.has_node("Hint") and "静音" in _main.audio_menu._labels[0].tooltip_text, "Mute action stays with the channel")
	_check.call(_main.audio_menu.visible and not GameState.can_player_move(), "F6 opens a modal panel")
	_press(GameConstants.ACTION_SAVE_MENU)
	_check.call(not _main.save_menu.visible, "Audio panel consumes save shortcut")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(sound.music.level == 0.0, "Mute music")
	_check.call("恢复" in _main.audio_menu._labels[0].tooltip_text and _main.audio_menu._values[0].text == "静音", "Muted control offers restore")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_MOVE_LEFT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.can_player_move() and not _main.audio_menu.visible, "Return to exploration")
	var prefs: ConfigFile = ConfigFile.new()
	_check.call(prefs.load(path) == OK and prefs.get_value("volume", "ambience") == int(DataManager.audio.levels.ambience) - 5, "Independent preference file")
	prefs.set_value("volume", "effects", 300)
	prefs.set_value("volume", "dialogue", "invalid")
	prefs.save(path)
	sound.configure(DataManager.audio.duplicate(true), GameState.current_room_id, path)
	_check.call(sound.levels.effects == 100 and sound.levels.dialogue == DataManager.audio.levels.dialogue, "Clamp or default invalid preferences")
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_main.book_reader_ui.atlas.get_node("Audio").pressed.emit()
	_check.call(_main.audio_menu.visible, "Open audio from atlas")
	var menu: AudioMenu = _main.audio_menu
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2.RIGHT
	menu._speed.gui_input.emit(motion)
	_check.call(menu._selected == menu._sliders.size() and "速度" in menu._speed.text and "快速" in menu._speed.tooltip_text, "Hover speed explains the focused option")
	menu._sliders[0].gui_input.emit(motion)
	_check.call(menu._selected == 0 and menu._labels[0].theme_type_variation == &"OrderChosen", "Slider and label share the same selection")

	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_main.dialogue_box.text_speed == 3 and _main.world_map.player.run_by_default, "Apply instant dialogue and running")
	_check.call(_main._preferences.fullscreen and not _main.battle_ui.shake_enabled and not _main.world_map.shake_enabled and not _main.prelude.shake_enabled, "Apply display and screen shake toggles across systems")
	var travel: TravelPreferences = TravelPreferences.new()
	travel.read(path.get_base_dir().path_join("travel.cfg"))
	_check.call(travel.text_speed == 3 and travel.running and travel.fullscreen and not travel.screen_shake, "Persist controls, display and shake separately")
	_press(GameConstants.ACTION_FULLSCREEN)
	_check.call(not _main._preferences.fullscreen, "F11 toggles fullscreen preference immediately")
	_press(GameConstants.ACTION_AUDIO_MENU)
	_main.audio_menu.get_node("Center/Panel/Column/Buttons/Reset").pressed.emit()
	_press(GameConstants.ACTION_AUDIO_MENU)
	for channel: String in GameConstants.AUDIO_CHANNELS:
		_check.call(sound.levels[channel] == int(DataManager.audio.levels[channel]), "Reset default " + channel)
	_check.call(GameState.ui_mode == GameConstants.UIMode.JOURNAL, "Restore journal")
	_check.call(_main.dialogue_box.text_speed == GameConstants.NORMAL_TEXT_SPEED and not _main.world_map.player.run_by_default and not _main._preferences.fullscreen and _main.battle_ui.shake_enabled, "Restore controls and display defaults")
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_main.save_menu.open(_main.save_system.slots(), true, true)
	_main.save_menu.get_node("Board/Settings").pressed.emit()
	_check.call(_main.audio_menu.visible, "Settings on startup")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_main.save_menu.visible and GameState.ui_mode == GameConstants.UIMode.SAVE_MENU, "Preserve startup selector")
	_main.save_menu.close()


func _check_preferences(root: String) -> void:
	var control := TravelPreferences.new()
	var base: String = root.path_join("options")
	var file: String = base.path_join("travel.cfg")
	control.read(file)
	_check.call(control.update(2, true) != OK, "Report an unavailable settings folder")
	_check.call(control.text_speed == 2 and control.running, "Retain unsaved preferences during the session")
	_check.call(DirAccess.make_dir_recursive_absolute(base) == OK, "Enable settings writes")
	_check.call(control.update(2, true) == OK and FileAccess.file_exists(file), "Retry unchanged settings when storage recovers")
	var saved: String = FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
	for bad: int in [-1, GameConstants.TEXT_SPEED_FACTORS.size()]:
		_check.call(control.update(bad, false) == ERR_INVALID_PARAMETER and control.text_speed == 2 and control.running, "Reject invalid speed without mutating controls")
	control.read(base.path_join("absent.cfg"))
	_check.call(control.text_speed == GameConstants.NORMAL_TEXT_SPEED and not control.running, "Reading an empty profile resets all defaults")
	control.read(file)
	_check.call(DirAccess.make_dir_absolute(file + ".tmp") == OK, "Block preference staging")
	_check.call(control.update(3, false) != OK and FileAccess.get_file_as_string(file) == saved, "An incomplete control change preserves the last valid file")
	_check.call(DirAccess.remove_absolute(file + ".tmp") == OK and control.update(3, false) == OK, "Retry after removing the staging conflict")
	control.read(file)
	_check.call(control.text_speed == 3 and not control.running and not control.fullscreen and control.screen_shake, "Retry persists the intended changes")
	_check.call(control.update(1, true, true, false) == OK, "Persist fullscreen and disabled shake")
	control.read(file)
	_check.call(control.fullscreen and not control.screen_shake, "Reload display and shake settings")
	_check.call(control.set_fullscreen(false) == OK and not control.fullscreen and not control.screen_shake, "Toggle fullscreen without disturbing shake preference")
	var writer: FileAccess = FileAccess.open(file, FileAccess.WRITE)
	_check.call(writer.store_string("[travel]\ntext_speed=0\nrunning=[\n"), "Create malformed settings")
	writer.close()
	control.read(file)
	_check.call(control.text_speed == 0 and not control.running, "A damaged toggle must not suppress valid text speed")
	var volume: String = base.path_join("audio.cfg")
	writer = FileAccess.open(volume, FileAccess.WRITE)
	_check.call(writer.store_string("[volume]\nmusic=nan\ndialogue=82.0\nambience=-7\neffects=[\n"), "Create malformed volume settings")
	writer.close()
	var sound := SfxPlayer.new()
	_main.add_child(sound)
	sound.configure(DataManager.audio, GameState.current_room_id, volume)
	_check.call(sound.levels.music == DataManager.audio.levels.music and sound.levels.dialogue == 82 and sound.levels.ambience == 0, "Use finite settings per channel")
	_check.call(sound.levels.effects == DataManager.audio.levels.effects, "Bad channel uses the default")
	sound.free()


func _check_setting_files(root: String) -> void:
	var prefs := PreferenceFile.new()
	var path: String = root.path_join("test.cfg")
	var original: Dictionary = {"running": true, "text_speed": 3}
	_check.call(prefs.write(original) == ERR_UNCONFIGURED, "Writing requires an initialized preference path")
	_check.call(prefs.read(path, "controls").is_empty(), "New preference file")
	_check.call(prefs.write(original) == OK and prefs.read(path, "controls") == original, "Boolean and integer round trip")
	var before: String = FileAccess.get_file_as_string(path)
	for invalid: Dictionary in [{"music": INF}, {"effects": []}, {"run\nnext": true}, {"x".repeat(PreferenceFile.MAX_BYTES): 0}]:
		_check.call(prefs.write(invalid) == ERR_INVALID_DATA and FileAccess.get_file_as_string(path) == before, "Reject an unreadable preference file before replacing the original")
	var writer: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	_check.call(writer.store_buffer(PackedByteArray([255, 10])) and writer.store_string("[controls]\nrunning=true\n"), "Create unreadable bytes before a valid section")
	writer.close()
	_check.call(prefs.read(path, "controls") == {"running": true}, "Bad bytes outside the requested section cannot break startup")
	writer = FileAccess.open(path, FileAccess.WRITE)
	_check.call(writer.store_string("[controls]\nrunning=true\n" + " ".repeat(PreferenceFile.MAX_BYTES)), "Create oversized preferences")
	writer.close()
	_check.call(prefs.read(path, "controls").is_empty(), "Ignore oversized preferences")


func _check_volume_retry(path: String) -> void:
	var saved: String = FileAccess.get_file_as_string(path)
	_check.call(DirAccess.make_dir_absolute(path + ".tmp") == OK, "Block volume staging")
	_press(GameConstants.ACTION_AUDIO_MENU)
	_press(GameConstants.ACTION_MOVE_LEFT)
	_press(GameConstants.ACTION_CANCEL)
	var music: int = _main.sound.levels.music
	_check.call(music == int(DataManager.audio.levels.music) - 5 and FileAccess.get_file_as_string(path) == saved, "A failed volume save is local to the session")
	_check.call(DirAccess.remove_absolute(path + ".tmp") == OK, "Restore volume storage")
	_press(GameConstants.ACTION_AUDIO_MENU)
	_press(GameConstants.ACTION_CANCEL)
	var persisted := ConfigFile.new()
	_check.call(persisted.load(path) == OK and persisted.get_value("volume", "music") == music, "Reopening and closing retries unsaved volume even without another change")
	_press(GameConstants.ACTION_AUDIO_MENU)
	_press(GameConstants.ACTION_BOOST_DEC)
	_press(GameConstants.ACTION_CANCEL)


func _check_night(sound: SfxPlayer) -> void:
	sound.enter_room("room_wheat_town", 1139)
	EventBus.town_minute_changed.emit(1140)
	var duration: float = DataManager.audio.night.fade_seconds
	_check.call(sound.music.current_id == "lamplight" and sound.music._duration == duration, "Scheduled change uses the slow fade")
	sound.music._process(duration * 0.5)
	EventBus.town_minute_changed.emit(1141)
	_check.call(is_equal_approx(sound.music._fade, 0.5), "Minute ticks do not restart the fade")
	sound.set_prelude(true)
	_check.call(sound.music.current_id == "memory" and sound.ambience.current_id == "river", "Prelude takes precedence over night")
	sound.set_prelude(false)
	EventBus.battle_music_changed.emit("windbell_slimes")
	_check.call(sound.music.current_id == "battle" and sound.ambience.current_id.is_empty(), "Battle overrides night")
	EventBus.battle_music_changed.emit("")
	_check.call(sound.music.current_id == "lamplight" and sound.ambience.current_id == "crickets", "Night resumes after the battle")
	sound.enter_room("room_copper_forge", 1250)
	_check.call(sound.music.current_id == "canyon" and sound.ambience.current_id == "furnace", "Town clock leaves the canyon alone")
	sound.enter_room("room_raine_house", 600)


func _check_rooms(sound: SfxPlayer) -> void:
	var index: int = sound.music._active
	sound.enter_room("room_wheat_town", 600)
	_check.call(sound.music._active == index and sound.ambience.current_id == "birds", "Same music continues outdoors")
	sound.enter_room("room_windbell_road", 600)
	index = sound.music._active
	sound.enter_room("room_bell_meadow", 600)
	_check.call(sound.music._active == index and sound.ambience.current_id == "water", "Meadow changes ambience only")
	sound.enter_room("room_old_windmill_ruin", 600)
	sound.enter_room("room_west_border_gate", 600)
	sound.music._process(float(DataManager.audio.fade_seconds))
	_check.call(sound.music._voices[1 - sound.music._active].stream == null and sound.music.current_id == "road", "Rapid transitions release the fading voice")


func _check_fades(layer: AudioLayer) -> void:
	var duration: float = DataManager.audio.fade_seconds
	var tracks: Dictionary = DataManager.audio.tracks
	var road: AudioStreamPlayer = layer._voices[layer._active]
	var ruin: AudioStreamPlayer = layer._voices[1 - layer._active]
	var full: float = road.volume_linear
	layer.switch_to("ruin", tracks, duration)
	layer._process(duration * 0.5)
	var road_mid: float = road.volume_linear
	var ruin_mid: float = ruin.volume_linear
	var ruin_full: float = layer.level * db_to_linear(tracks.ruin.gain_db)
	var power: float = pow(road_mid / full, 2) + pow(ruin_mid / ruin_full, 2)
	_check.call(is_equal_approx(power, 1.0), "Crossfade maintains normalized music power")
	layer.switch_to("road", tracks, duration)
	layer._process(0.0)
	_check.call(is_equal_approx(road.volume_linear, road_mid) and is_equal_approx(ruin.volume_linear, ruin_mid), "Backtracking preserves both current gains")
	layer._process(duration)
	_check.call(is_equal_approx(road.volume_linear, full) and ruin.stream == null, "Backtracking ends on the same player")
	layer.switch_to("", tracks, duration)
	layer._process(duration * 0.25)
	var before: float = road.volume_linear
	layer.switch_to("road", tracks, duration)
	layer._process(0.0)
	_check.call(before > 0.0 and is_equal_approx(road.volume_linear, before), "Reversing a fade to silence keeps the outgoing voice")
	layer._process(duration)


func _check_taps(sound: SfxPlayer) -> void:
	var index: int = sound._next_idx
	for key: String in ["pipe_call", "pipe_last", "lid_reply"]:
		EventBus.sfx_requested.emit(key, -6.0)
	for key: String in ["pipe_call", "pipe_last", "lid_reply"]:
		var voice: AudioStreamPlayer = sound._players[index]
		index = (index + 1) % sound._players.size()
		_check.call(sound._next_idx == index and voice.stream.resource_path == DataManager.audio.sfx[key], "Fast reading preserves tap order " + key)
		sound._process(voice.stream.get_length())
	for cancel: String in ["mute", "leave"]:
		EventBus.sfx_requested.emit("pipe_call", -6.0)
		EventBus.sfx_requested.emit("pipe_last", -5.0)
		index = sound._next_idx
		if cancel == "mute":
			sound.set_level("effects", 0)
			sound.set_level("effects", int(DataManager.audio.levels.effects))
		else:
			sound.enter_room("room_raine_house", 600)
		sound._process(2.0)
		_check.call(sound._next_idx == index, "No pending taps after " + cancel)


func _check_feedback(sound: SfxPlayer) -> void:
	var index: int = sound._next_idx
	for i: int in range(4):
		EventBus.item_received.emit("slime_gel", 1)
	EventBus.toast_requested.emit("reward", GameConstants.TOAST_EXP)
	_check.call(sound._next_idx == (index + 1) % sound._players.size(), "One chime for a batch of rewards")
	for cue: String in ["boost_up", "page_turn", "cursor", "scan", "quill"]:
		index = sound._next_idx
		for i: int in 6:
			EventBus.sfx_requested.emit(cue, -5.0)
		_check.call(sound._next_idx == (index + 1) % sound._players.size(), "Simultaneous cues do not stack " + cue)
	index = sound._next_idx
	EventBus.sfx_requested.emit("bridge", -4.0)
	sound._process(float(DataManager.audio.bridge_delay) * 0.5)
	_check.call(sound._next_idx == index, "Bridge does not mask the dial")
	sound._process(float(DataManager.audio.bridge_delay))
	_check.call(sound._players[index].stream.resource_path == DataManager.audio.sfx.bridge, "Delayed bridge lands once")
	index = sound._next_idx
	EventBus.sfx_requested.emit("bridge", -4.0)
	sound.enter_room("room_raine_house", 600)
	sound._process(float(DataManager.audio.bridge_delay))
	_check.call(sound._next_idx == index, "Delayed effects do not leak into a new room")
	var delay: float = DataManager.audio.target_delay
	sound._on_target_changed({"id": "test"})
	sound._process(delay * 0.5)
	sound._on_target_changed({})
	sound._process(delay)
	_check.call(sound._next_idx == index, "Passing by a target is quiet")
	sound._on_target_changed({"id": "test"})
	sound._process(delay)
	sound._on_target_changed({"id": "test"})
	sound._process(delay)
	_check.call(sound._next_idx == (index + 1) % sound._players.size(), "Refreshing the same target is silent")
	sound._on_target_changed({})
	sound._on_battle_music_changed("windbell_slimes")
	sound.set_level("effects", 0)
	sound.play_sfx("victory")
	_check.call(sound.music.duck == 1.0, "Silent victory cue leaves music alone")
	sound.set_level("effects", int(DataManager.audio.levels.effects))
	sound.play_sfx("victory")
	_check.call(is_equal_approx(sound.music.duck, db_to_linear(DataManager.audio.victory_duck_db)), "Victory chime has room over battle music")
	sound.set_level("effects", 0)
	_check.call(sound.music.duck == 1.0, "Muting a playing fanfare releases the music")
	sound.set_level("effects", int(DataManager.audio.levels.effects))
	sound.play_sfx("victory")
	sound._victory_voice.finished.emit()
	_check.call(sound.music.duck == 1.0 and sound._victory_voice == null, "Fanfare ending releases the mix without closing results")
	sound.play_sfx("victory")
	sound._on_battle_music_changed("")
	_check.call(sound.music.duck == 1.0, "Closing results restores music level")


func _check_reading(sound: SfxPlayer) -> void:
	var box: DialogueBox = _main.dialogue_box
	var cues: Array[String] = []
	var listen: Callable = func(key: String, _db: float) -> void:
		cues.append(key)
	EventBus.sfx_requested.connect(listen)
	var line: Dictionary = {"speaker": "希尔达", "portrait": "hilda", "mood": "happy", "text": "罗盘，轻轻一响。", "emphasis": "罗盘", "sfx": "seal_resonance", "sfx_at": "轻轻", "sfx_db": -9.0}
	var payload: Dictionary = {"lines": [line], "meta": {"type": GameConstants.META_TYPE_DIALOGUE}}
	var index: int = sound._next_idx
	EventBus.dialogue_requested.emit(payload)
	_check.call(box.text_label.get_parsed_text() == line.text and "[color=" in box.text_label.text, "Emphasis preserves the cue character offsets")
	_check.call(box.speaker_label.text == "希尔达" and box.portrait_rect.texture == DataManager.get_portrait_texture("hilda", "happy"), "Portrait still conveys mood")
	_check.call(box.portrait_rect.material is ShaderMaterial and box.portrait_rect.get_rect().end.y > box.get_node("SpeakerPanel").position.y, "Paper silhouette meets the speaker plate")
	_check.call(box.portrait_rect.visible and not box.portrait_rect.flip_h and box.portrait_rect.position.x < box.size.x * 0.5, "Party faces right from the left")
	_check.call(not box.has_node("SpeakerPanel/SpeakerHBox/MoodLabel") and box.stage_badge.text.is_empty(), "No mood caption or invented scene title")
	_check.call(sound._next_idx == index, "Scripted scene starts without menu confirmation")
	box._process(3.1 / GameConstants.DIALOGUE_CHARS_PER_SEC)
	box._process(float(DataManager.audio.clause_pause) * 0.5)
	_check.call(box.text_label.visible_characters == 3 and cues.is_empty(), "Pause on comma before the cue")
	box._process(float(DataManager.audio.clause_pause) + 0.03)
	_check.call(cues == ["seal_resonance"], "Cue starts with the appropriate phrase")
	box.click_text()
	box.click_text()
	_check.call(cues.size() == 1 and not box.is_dialogue_active(), "Skip does not repeat an already played cue")
	EventBus.dialogue_requested.emit(payload)
	box.click_text()
	box.click_text()
	_check.call(cues.size() == 2, "Early skip still plays the story cue once")
	box.text_speed = GameConstants.TEXT_SPEED_FACTORS.size() - 1
	EventBus.dialogue_requested.emit(payload)
	box.click_text()
	_check.call(cues.size() == 3 and not box.is_dialogue_active(), "Instant text plays the cue without typing noise")
	box.start_dialogue({"lines": [{"portrait": "mayor_barton", "mood": "happy", "text": "去看看吗？"}], "choices": [{"label": "好"}, {"label": "下次再去"}]})
	_check.call(box.portrait_rect.flip_h and box.portrait_rect.position.x > box.size.x * 0.5, "Resident faces left from the right")
	_check.call(box.choices_panel.visible and box.choices_panel.get_rect().end.y <= box.portrait_rect.position.y, "Choices leave the face visible")
	_check.call(box.continue_label.text.is_empty(), "Choices never compete with a second key legend below the dialogue")
	_check.call(box.choices_panel.theme_type_variation == &"BookPagePanel" and box._choice_buttons[1].theme_type_variation == &"IconOrder", "Choices use dark ink on paper")
	var row: Button = box._choice_buttons[1]
	var label: String = row.text
	row.mouse_entered.emit()
	_check.call(box._selected_choice_idx == 0, "Opening choices below a stationary mouse keeps keyboard selection")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2.DOWN
	row.gui_input.emit(motion)
	_check.call(box._selected_choice_idx == 1 and row.text == label and row.theme_type_variation == &"IconChosen", "Hover changes ribbon without shifting choice text")
	_press(GameConstants.ACTION_MOVE_UP)
	row.gui_input.emit(InputEventMouseMotion.new())
	_check.call(box._selected_choice_idx == 0 and box._waiting_for_choice, "Keyboard takes over until actual pointer movement")
	var cancel := InputEventMouseButton.new()
	cancel.button_index = MOUSE_BUTTON_RIGHT
	cancel.pressed = true
	_main.get_viewport().push_input(cancel, true)
	_check.call(box._waiting_for_choice, "Right click cannot skip a plot choice")
	cancel.pressed = false
	_main.get_viewport().push_input(cancel, true)
	box._select_choice(0)
	cancel.pressed = true
	box.start_dialogue({"lines": [{"text": "查看"}], "choice_detail": box.get_theme_icon(&"book", &"Reward"), "choices": [{"label": "合上"}]})
	_main.get_viewport().push_input(cancel, true)
	_check.call(not box.is_dialogue_active(), "Right click closes an inspection with a safe exit")
	cancel.pressed = false
	_main.get_viewport().push_input(cancel, true)
	cues.clear()
	box.text_speed = 2
	box.start_dialogue({"lines": [
		{"text": "走".repeat(100)},
		{"speaker": "牧童", "portrait": "", "text": "我的羊往哪儿赶？"},
		{"speaker": "希尔达", "portrait": "hilda", "mood": "happy", "text": "交给我们。"},
	]})
	_check.call(not box.portrait_rect.visible and not box.speaker_panel.visible and box.speaker_label.text.is_empty(), "Narration hides portrait and speaker nameplate")
	_check.call(not box.has_node("BoxPanel/ContentHBox/PortraitPanel") and box.text_label.theme_type_variation == &"NarrationBodyText", "Narration removes compass slot and uses sepia prose style")
	_check.call(box.box_panel.offset_left > 40.0 and box.box_panel.offset_top > -258.0, "Narration uses a calmer, slimmer parchment card")
	var elapsed: float = 0.0
	var last: float = 0.0
	for frame: int in range(60):
		var count: int = cues.size()
		box._process(1.0 / 60.0)
		elapsed += 1.0 / 60.0
		if cues.size() != count:
			_check.call(elapsed - last + 0.0001 >= float(DataManager.audio.typing_interval), "Fast text respects the sound interval")
			last = elapsed
	_check.call(not cues.is_empty() and cues[0] == "type_narrator", "Regular text still makes sound")
	box.click_text()
	box.click_text()
	_check.call(not box.portrait_rect.visible and box.speaker_panel.visible and box.speaker_label.text == "牧童", "Portraitless speaker keeps nameplate without a compass bust")
	_check.call(box.text_label.theme_type_variation == &"DialogueBodyText", "Portraitless speech uses normal dialogue ink")
	box.click_text()
	box.click_text()
	_check.call(box.portrait_rect.visible and box.speaker_panel.visible and box.speaker_label.text == "希尔达" and is_equal_approx(box.box_panel.offset_left, 40.0), "Returning to a party speaker restores bust and full card")
	box.click_text()
	box.click_text()
	box.text_speed = GameConstants.NORMAL_TEXT_SPEED
	var stage_cues: Array[Dictionary] = []
	var cue_listen: Callable = func(cue: Dictionary) -> void:
		stage_cues.append(cue)
	EventBus.stage_cue.connect(cue_listen)
	box.start_dialogue({"lines": [
		{"speaker": "莱恩", "portrait": "raine", "mood": "surprise", "text": "等等，先看窗外。", "emote": {"raine": "!"}, "face": {"raine": "up"}, "shake": 2.0, "pause": 0.2},
		{"speaker": "莱恩", "portrait": "raine", "mood": "neutral", "text": "没事。"},
	]})
	_check.call(stage_cues.size() == 1 and stage_cues[0].get("emote", {}).get("raine") == "!", "Dialogue emits overhead emote cue")
	_check.call(_main.world_map._bubbles.size() == 1 and _main.world_map.player.facing_dir == "up" and _main.world_map._shake_time > 0.0, "WorldMap applies bubble, turn, and camera shake")
	box._process(0.1)
	_check.call(box.text_label.visible_characters == 0, "Line pause holds typing before the first glyph")
	box._process(0.15)
	_check.call(box.text_label.visible_characters > 0 and box._is_typing, "Typing resumes cleanly after line pause")
	box.click_text()
	box.click_text()
	_check.call(_main.world_map._bubbles.is_empty(), "Advancing to a line without emote clears previous bubbles")
	box.click_text()
	box.click_text()
	_check.call(is_zero_approx(_main.world_map.player.camera.offset.length()), "Closing dialogue resets camera shake offset")
	EventBus.stage_cue.disconnect(cue_listen)
	cues.clear()
	box.register.open("sign")
	box.register.confirm()
	box.register.confirm()
	box.register.confirm()
	_check.call(cues == ["quill", "quill", "quill"], "Writing the party and two names uses pen strokes")
	box.register.dismiss()
	EventBus.sfx_requested.disconnect(listen)


func _rotate(music: MusicDirector) -> void:
	var old: String = music.current_id
	var boundary: float = music._cue
	var duration: float = music._length
	music._advance(minf(boundary, duration) - 0.02)
	_check.call(music.current_id == old and music._prepared != null, "Hold until the phrase ends and preload the next track")
	if boundary > duration + 0.05:
		music._advance(0.01)
		_check.call(music.current_id == old, "Wait through the pickup for the downbeat")
	music._advance(fposmod(boundary + 0.012, duration))
	var expected: float = DataManager.audio.tracks[music.current_id].get("downbeat", 0.0)
	_check.call(music.current_id != old and absf(music._last - expected - 0.012) < 0.001, "Align the incoming downbeat despite frame overshoot")
	_check.call(is_equal_approx(music._duration, 2.0 * music._beat), "Two beats of overlap")


func _check_score(sound: SfxPlayer) -> void:
	var music: MusicDirector = sound.music
	music._rng.seed = 117
	for sample: Array in [["room_wheat_town", 600, "town", "birds"], ["room_wheat_town", 1200, "lamplight", "crickets"],
			["room_windbell_road", 600, "road", "wind"], ["room_wind_cellar", 600, "ruin", "mill"], ["room_red_shift", 600, "canyon", "pipes"],
			["room_frost_springs", 600, "frost_springs", "snow_wind"], ["room_cold_bell_abbey", 600, "frost_abbey", ""],
			["room_coral_harbor", 600, "coral_harbor", "harbor_waves"], ["room_tide_auction", 600, "coral_auction", "harbor_waves"],
			["room_canopy_village", 600, "forest_canopy", "forest_breeze"], ["room_marsh_boardwalk", 600, "forest_marsh", "forest_breeze"],
			["room_sundial_oasis", 600, "sand_oasis", "desert_wind"], ["room_sunken_library", 600, "sand_library", "desert_wind"],
			["room_star_pier", 600, "star_island", "star_aether"], ["room_wind_eye_tower", 600, "star_tower", "star_aether"]]:
		sound.enter_room(sample[0], sample[1])
		var lead: String = sample[2]
		var score: Dictionary = DataManager.audio.score[lead]
		_check.call(music.current_id == lead and sound.ambience.current_id == sample[3], "Regional theme and ambience " + lead)
		for cycle: int in 3:
			var played: Array[String] = []
			for i: int in score.alternates.size() + 1:
				if i > 0 or cycle > 0:
					_rotate(music)
				var id: String = music.current_id
				_check.call((id == lead or id in score.alternates) and id not in played, "Every regional track plays once per bag")
				played.append(id)
				var bars: float = music._length / music._beat / float(score.bar)
				_check.call(bars >= 4 and absf(bars - roundf(bars)) < 0.01, "Grid matches Ogg duration " + id)
		var track: String = music.current_id
		sound.enter_room(sample[0], sample[1])
		_check.call(music.current_id == track, "Zone refresh keeps the shuffled selection")
	sound.enter_room("room_wheat_town", 600)
	_rotate(music)
	var saved: String = music.current_id
	sound.enter_room("room_golden_loaf", 600)
	_check.call(music.current_id == saved and sound.ambience.current_id == "hearth", "Bakery keeps the alternate")
	GameState.set_flag("flag_prologue_seal_obtained")
	music._advance(music._beat * 3.9)
	_check.call(music._stage == 0 and music._wanted == 1, "Story arrangement waits for the bar")
	music._advance(music._beat * 4.01)
	_check.call(music._layers[0].current_id == "march" and music.current_id == saved, "Add percussion without restarting the piece")
	EventBus.battle_music_changed.emit("windbell_slimes")
	EventBus.battle_music_changed.emit("")
	_check.call(music.current_id == saved and music._stage == 1, "Restore alternate and arrangement after battle")
	GameState.set_flag("flag_prologue_seal_obtained", false)
	music._advance(music._beat * 8.01)
	_check.call(music._stage == 0, "Earlier progress removes the arrangement")


func _check_battle_rooms(sound: SfxPlayer) -> void:
	var regional: Dictionary = {
		"room_windbell_road": "battle",
		"room_bell_meadow": "meadow_skirmish",
		"room_old_windmill_ruin": "ridge_skirmish",
		"room_wind_cellar": "cellar_skirmish",
		"room_ember_hall": "forge_skirmish",
		"room_ice_corridor": "frost_skirmish",
		"room_frost_sanctum": "frost_skirmish",
		"room_coral_lighthouse": "coral_skirmish",
		"room_marsh_boardwalk": "forest_skirmish",
		"room_root_sanctum": "forest_skirmish",
		"room_dry_riverbed": "sand_skirmish",
		"room_wind_eye_tower": "star_skirmish",
		"room_astrolabe_summit": "star_skirmish",
	}
	var featured: Dictionary = {
		"windmill_guardian": "guardian", "ember_colossus": "colossus", "cellar_star": "star_chase",
		"frost_sanctum_boss": "frost_boss", "coral_lighthouse_boss": "coral_boss",
		"forest_root_boss": "forest_boss", "sand_riverbed_boss": "sand_boss",
		"star_august_boss": "august_boss", "star_final_boss": "final_astrolabe",
	}
	for room: String in regional:
		sound.enter_room(room, 1200)
		var theme: String = sound.music.current_id
		for entry: Dictionary in DataManager.get_room(room).encounters:
			EventBus.battle_music_changed.emit(entry.id)
			_check.call(sound.music.current_id == featured.get(entry.id, regional[room]), "Battle route " + entry.id)
			_check.call(sound.ambience.current_id.is_empty(), "Battle suspends regional ambience")
			EventBus.battle_music_changed.emit("")
			_check.call(sound.music.current_id == theme, "Resume after " + entry.id)
	sound.enter_room("room_bell_meadow", 600)
	EventBus.battle_music_changed.emit("meadow_nest")
	sound.enter_room("room_raine_house", 600)
	_check.call(sound.music.current_id == "meadow_skirmish", "A defeat warp keeps the battle theme until settlement")
	EventBus.battle_music_changed.emit("")
	_check.call(sound.music.current_id == "town", "Defeat restores the destination theme")


func _check_phases(sound: SfxPlayer) -> void:
	var music: MusicDirector = sound.music
	for sample: Array in [["room_windbell_road", "windbell_slimes"], ["room_bell_meadow", "meadow_nest"],
			["room_old_windmill_ruin", "ridge_watch"], ["room_old_windmill_ruin", "windmill_guardian"],
			["room_wind_cellar", "cellar_lion"], ["room_wind_cellar", "cellar_star"],
			["room_ember_hall", "canyon_kiln"], ["room_ember_hall", "ember_colossus"],
			["room_ice_corridor", "frost_patrol_west"], ["room_frost_sanctum", "frost_sanctum_boss"],
			["room_coral_lighthouse", "coral_patrol_dock"], ["room_coral_lighthouse", "coral_lighthouse_boss"],
			["room_marsh_boardwalk", "forest_patrol_marsh"], ["room_root_sanctum", "forest_root_boss"],
			["room_dry_riverbed", "sand_patrol_dunes"], ["room_dry_riverbed", "sand_riverbed_boss"],
			["room_wind_eye_tower", "star_patrol_west"], ["room_astrolabe_summit", "star_august_boss"],
			["room_astrolabe_summit", "star_final_boss"]]:
		sound.enter_room(sample[0], 600)
		EventBus.battle_music_changed.emit(sample[1])
		var id: String = music.current_id
		var parts: Array = DataManager.audio.score[id].parts
		var bars: float = music._length / music._beat / 4.0
		_check.call(absf(bars - roundf(bars)) < 0.01, "Whole bars for battle loop " + id)
		var beat: float = music._beat
		var start: float = DataManager.audio.tracks[id].get("downbeat", 0.0)
		music._advance(start + beat * 0.2)
		_main.battle_ui.pressure_changed.emit(0.9, true)
		music._advance(start + beat * 0.9)
		_check.call(music._stage == 0, "Do not accent before the beat")
		music._advance(start + beat * 1.01)
		_check.call(music._stage == 1 and music._layers[0].current_id == parts[0], "Break adds drums " + id)
		var drums: AudioLayer = music._layers[0]
		var tempo: float = drums._voices[drums._active].pitch_scale * float(DataManager.audio.tracks[parts[0]].bpm)
		_check.call(is_equal_approx(tempo, float(DataManager.audio.score[id].bpm)), "Drum tempo follows the encounter")
		_main.battle_ui.pressure_changed.emit(0.3, false)
		_main.battle_ui.pressure_changed.emit(0.7, false)
		music._advance(start + beat * 2.02)
		_check.call(music.current_id == id and music._layers[1].current_id == parts[1], "Low health adds a second layer and healing never rewinds the stage")
		sound.set_level("music", 0)
		music._process(0.1)
		_check.call(music._layers[0].level == 0.0 and music._layers[1].level == 0.0, "Music mute covers both stems")
		sound.set_level("music", int(DataManager.audio.levels.music))
		_main.battle_ui.pressure_changed.emit(0.0, false)
		_check.call(music._stage == 0 and music._wanted == 0, "Results clear pending and sounding accents")
		EventBus.battle_music_changed.emit("")
	sound.enter_room("room_windbell_road", 600)
	EventBus.battle_music_changed.emit("windbell_slimes")
	music.pressure(0.65, false)
	_check.call(music._wanted == 1, "Enemy health can trigger drums without a break")
	EventBus.battle_music_changed.emit("")
	_check.call(music._stage == 0 and music._wanted == 0, "Exiting before the beat cancels the accent")


func _check_stage_turns() -> void:
	var world: WorldMap = _main.world_map
	var box: DialogueBox = _main.dialogue_box
	box.text_speed = GameConstants.TEXT_SPEED_FACTORS.find(0.0)
	var stage := {"focus": [250, 220], "actors": [{"id": "raine", "pos": [250, 220], "facing": "down"}]}
	box.start_dialogue({"staging": stage, "lines": [
		{"text": "走。", "motion": {"raine": [280, 220]}, "face": {"raine": "up"}},
		{"text": "回来！", "face": {"player": "left"}, "emote": {"player": "!"}},
		{"text": "再走两步。", "motion": {"raine": [280, 250]}},
		{"text": "回头看。", "motion": {"raine": [305, 250]}, "face": {"raine": "up"}},
	]})
	var actor: AnimatedSprite2D = world._stage.get_node("raine")
	world._stage_moves[0].custom_step(0.1)
	box.click_text()
	_check.call(world._bubbles[0].get_parent() == actor, "The emote follows the moving actor")
	world._stage_moves[0].custom_step(1.0)
	_check.call(actor.position == Vector2(280, 220) and actor.animation == &"idle_left", "A rapid page turn retains the newest facing after travel")
	box.click_text()
	world._stage_moves[0].custom_step(1.0)
	_check.call(actor.animation == &"idle_down", "An earlier turn does not affect a fresh move")
	box.click_text()
	world._stage_moves[0].custom_step(1.0)
	_check.call(actor.position == Vector2(305, 250) and actor.animation == &"idle_up", "A face cue on a movement line is the arrival direction")
	box.click_text()
	_check.call(world._stage == null and world._stage_moves.is_empty() and world._arrival_facing.is_empty(), "Close the stage after fast forwarding")
	box.text_speed = GameConstants.NORMAL_TEXT_SPEED
