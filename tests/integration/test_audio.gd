extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable


func run(parent: Node, check: Callable, root: String) -> void:
	_check = check
	_check_streams()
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
	_check_feedback(sound)
	_check_reading(sound)
	_check_menu(sound, path)
	_check_rooms(sound)
	_check_fades(sound.music)
	_main.queue_free()
	await parent.get_tree().process_frame
	GameState.reset_new_game()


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
	sound.set_level("dialogue", 0)
	index = sound._next_idx
	sound.play_sfx("type_raine")
	_check.call(index == sound._next_idx, "Muted text skips the pool")
	sound.play_sfx("confirm")
	_check.call(index != sound._next_idx, "Text mute does not mute UI")
	sound.set_level("dialogue", int(DataManager.audio.levels.dialogue))


func _check_menu(sound: SfxPlayer, path: String) -> void:
	_press(GameConstants.ACTION_AUDIO_MENU)
	_check.call(not _main.audio_menu.has_node("Heading") and not _main.audio_menu.has_node("Center/Panel/Column/Guide"), "Settings use a single contextual footer")
	_check.call("静音" in _main.audio_menu.get_node("Hint").text, "Volume hints describe the selected control")
	_check.call(_main.audio_menu.visible and not GameState.can_player_move(), "F6 opens a modal panel")
	_press(GameConstants.ACTION_SAVE_MENU)
	_check.call(not _main.save_menu.visible, "Audio panel consumes save shortcut")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(sound.music.level == 0.0, "Mute music")
	_check.call("恢复" in _main.audio_menu.get_node("Hint").text, "Muted control offers restore")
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
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_main.dialogue_box.text_speed == 3 and _main.world_map.player.run_by_default, "Apply instant dialogue and running")
	var travel: TravelPreferences = TravelPreferences.new()
	travel.read(path.get_base_dir().path_join("travel.cfg"))
	_check.call(travel.text_speed == 3 and travel.running, "Persist controls separately")
	_press(GameConstants.ACTION_AUDIO_MENU)
	_main.audio_menu.get_node("Center/Panel/Column/Buttons/Reset").pressed.emit()
	_press(GameConstants.ACTION_AUDIO_MENU)
	for channel: String in GameConstants.AUDIO_CHANNELS:
		_check.call(sound.levels[channel] == int(DataManager.audio.levels[channel]), "Reset default " + channel)
	_check.call(GameState.ui_mode == GameConstants.UIMode.JOURNAL, "Restore journal")
	_check.call(_main.dialogue_box.text_speed == GameConstants.NORMAL_TEXT_SPEED and not _main.world_map.player.run_by_default, "Restore controls")
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_main.save_menu.open(_main.save_system.slots(), true, true)
	_main.save_menu.get_node("Board/Settings").pressed.emit()
	_check.call(_main.audio_menu.visible, "Settings on startup")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_main.save_menu.visible and GameState.ui_mode == GameConstants.UIMode.SAVE_MENU, "Preserve startup selector")
	_main.save_menu.close()


func _check_rooms(sound: SfxPlayer) -> void:
	var index: int = sound.music._active
	sound._on_room_loaded("room_wheat_town")
	_check.call(sound.music._active == index and sound.ambience.current_id == "birds", "Same music continues outdoors")
	sound._on_room_loaded("room_windbell_road")
	index = sound.music._active
	sound._on_room_loaded("room_bell_meadow")
	_check.call(sound.music._active == index and sound.ambience.current_id == "water", "Meadow changes ambience only")
	sound._on_room_loaded("room_old_windmill_ruin")
	sound._on_room_loaded("room_west_border_gate")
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
	sound._on_room_loaded("room_raine_house")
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
	var line: Dictionary = {"speaker": "希尔达", "portrait": "hilda", "mood": "happy", "text": "罗盘，轻轻一响。", "sfx": "seal_resonance", "sfx_at": "轻轻", "sfx_db": -9.0}
	var payload: Dictionary = {"lines": [line], "meta": {"type": GameConstants.META_TYPE_DIALOGUE}}
	var index: int = sound._next_idx
	EventBus.dialogue_requested.emit(payload)
	_check.call(box.speaker_label.text == "希尔达" and box.portrait_rect.texture == DataManager.get_portrait_texture("hilda", "happy"), "Portrait still conveys mood")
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
	box.start_dialogue({"lines": [{"portrait": "mayor_barton", "mood": "happy", "text": "去看看吗？"}], "choices": [{"label": "好"}]})
	_check.call(box.portrait_rect.flip_h and box.portrait_rect.position.x > box.size.x * 0.5, "Resident faces left from the right")
	_check.call(box.choices_panel.visible and box.choices_panel.get_rect().end.y <= box.portrait_rect.position.y, "Choices leave the face visible")
	box._select_choice(0)
	cues.clear()
	box.text_speed = 2
	box.start_dialogue({"lines": [{"text": "走".repeat(100)}]})
	_check.call(not box.portrait_rect.visible and box.get_node("BoxPanel/ContentHBox/PortraitPanel").visible, "Compass returns on narration")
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
	box.text_speed = GameConstants.NORMAL_TEXT_SPEED
	cues.clear()
	box.register.open("sign")
	box.register.confirm()
	box.register.confirm()
	box.register.confirm()
	_check.call(cues == ["quill", "quill", "quill"], "Writing the party and two names uses pen strokes")
	box.register.dismiss()
	EventBus.sfx_requested.disconnect(listen)
