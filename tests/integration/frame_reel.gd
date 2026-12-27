extends "res://tests/integration/replay.gd"

const CIRCUIT := ["room_raine_living", "room_wheat_town", "room_windbell_road", "room_bell_meadow", "room_old_windmill_ruin"]
const PAGES := [-1, 4, 5, 7, 8, 9]
const AGAIN := ["room_inn_upstairs", "room_raine_house", "room_windbell_road"]
const BATTLES := ["windbell_slimes", "meadow_flock", "meadow_orchard", "meadow_nest", "meadow_mail", "ridge_watch", "cellar_grain", "windmill_guardian", "ember_colossus"]

var _main: Node
var _world: WorldMap
var _book: BookReaderUI
var _start: int
var _drawn: int
var _last: int
var _frame: int
var _pre: int
var _elapsed: PackedInt32Array
var _process_at: PackedInt32Array
var _render_at: PackedInt32Array
var _actions: Array[Dictionary] = []
var _quick: bool = "--quick" in OS.get_cmdline_user_args()
var _failed: bool = false
var _saves: int = 0
var _arrivals: int = 0
var _hidden: bool = false
var _interruptions: int = 0
var _checkpoint: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or "--fixed-fps" in OS.get_cmdline_args() or "--disable-render-loop" in OS.get_cmdline_args():
		push_error("Frame measurements require a visible desktop and a real-time rendering loop")
		await _finish_replay(null, 1)
		return
	get_window().title = "风信旅团 · 性能采样（保持窗口展开）"
	var refresh: float = DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	print("BENCH ", JSON.stringify({
		"display": DisplayServer.get_name(), "adapter": RenderingServer.get_video_adapter_name(),
		"render": RenderingServer.get_current_rendering_method(), "engine": Engine.get_version_info().string,
		"screen": refresh if is_finite(refresh) else 0.0, "vsync": DisplayServer.window_get_vsync_mode(),
		"limit": Engine.max_fps, "resolution": str(get_window().size), "cpu": OS.get_processor_name(),
		"quick": _quick, "rooms": DataManager.rooms.size(),
	}))
	RenderingServer.frame_pre_draw.connect(_before_draw)
	EventBus.save_completed.connect(_save)
	EventBus.room_loaded.connect(_arrived)
	_setup()
	await _settle(1.0)
	await _circuit()
	await _open_close()
	await _dash()
	if not _quick:
		await _rooms()
		await _interfaces()
		await _repeat_rooms()
		await _battles()
		await _opening()
	print("Autosaves ", _saves)
	await _finish_replay(_main, 1 if _failed else 0)


func _save(slot: int) -> void:
	if slot == GameConstants.AUTO_SLOT:
		_saves += 1


func _arrived(_id: String) -> void:
	_arrivals += 1


func _setup() -> void:
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_flag("flag_seen_pickle_seal")
	_main = _make_main()
	add_child(_main)
	_book = _main.book_reader_ui
	_world = _main.world_map


func _process(_delta: float) -> void:
	_frame = Time.get_ticks_usec()
	var minimized: bool = get_window().mode == Window.MODE_MINIMIZED
	if minimized and not _hidden:
		print("Drawing paused while minimized")
		_interruptions += 1
	_hidden = minimized


func _before_draw() -> void:
	_pre = Time.get_ticks_usec()


func _settle(seconds: float) -> void:
	var until: int = Time.get_ticks_usec() + roundi(seconds * 1000000)
	while Time.get_ticks_usec() < until:
		await RenderingServer.frame_post_draw


func _begin() -> void:
	_elapsed = []
	_process_at = []
	_render_at = []
	_actions = []
	_checkpoint = _interruptions
	_drawn = Engine.get_frames_drawn()
	_start = Time.get_ticks_usec()
	_last = _start


func _tick() -> void:
	var now: int = Time.get_ticks_usec()
	_elapsed.append(now - _last)
	_process_at.append(_frame - _last)
	_render_at.append(_pre - _last)
	_last = now


func _end(group: String, title: String) -> void:
	var count: int = Engine.get_frames_drawn() - _drawn
	_check(_interruptions == _checkpoint, "Window minimized during " + title)
	_check(count == _elapsed.size() and count > 0, group + "/" + title + " draw count")
	print("DONE ", group, "/", title, " ", count, " ", _last - _start)
	print("FRAMES ", JSON.stringify({"group": group, "name": title, "start": _start, "frames": count, "us": _elapsed, "process": _process_at, "render": _render_at, "actions": _actions}))


func _check(valid: bool, reason: String) -> void:
	if not valid:
		push_error("Benchmark failed: " + reason)
		_failed = true


func _mark(action: String, since: int) -> void:
	_actions.append({"frame": _elapsed.size(), "action": action, "us": Time.get_ticks_usec() - since})


func _sample(group: String, title: String, seconds: float = 4.0) -> void:
	for retry: int in 3:
		await _settle(0.65)
		_begin()
		while _last - _start < roundi(seconds * 1000000.0):
			await RenderingServer.frame_post_draw
			_tick()
		if _interruptions == _checkpoint:
			_end(group, title)
			return
		print("Repeat minimized window ", title)
	_check(false, "Repeated interruptions during " + title)


func _circuit() -> void:
	for lap: int in 2:
		for room: String in CIRCUIT:
			for i: int in 25:
				await RenderingServer.frame_post_draw
			var saved: int = _saves
			_begin()
			_world.load_room(room)
			_mark("load", _start)
			for i: int in 14:
				await RenderingServer.frame_post_draw
				_tick()
			_end("load%d" % lap, room)
			_check(GameState.current_room_id == room and _saves == saved + 1, room + " arrival and save")


func _open_close() -> void:
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	await _settle(0.65)
	_begin()
	for lap: int in 2:
		for index: int in PAGES:
			var since: int = _last
			_book.open_journal(index)
			_mark("open%d" % index, since)
			_check(_book.visible and _book.is_journal_open() and _book._active_tab == index, "open page %d" % index)
			while _last - since < 350000:
				await RenderingServer.frame_post_draw
				_tick()
			since = _last
			_book.close_journal()
			_mark("close", since)
			_check(not _book.visible and GameState.can_player_move(), "return to map")
			while _last - since < 150000:
				await RenderingServer.frame_post_draw
				_tick()
	_end("journal", "open_close")


func _dash() -> void:
	_world.load_room(GameConstants.TOWN_ROOM_ID, "from_road")
	await _settle(0.65)
	var count: int = _saves
	var departures: int = _arrivals
	var previous: String = ""
	_begin()
	Input.action_press(GameConstants.ACTION_SPRINT)
	while _last - _start < 16000000:
		if GameState.current_room_id != previous:
			previous = GameState.current_room_id
			_mark(previous, _last)
			_check(previous in [GameConstants.TOWN_ROOM_ID, "room_windbell_road"], "east gate route")
			Input.action_release(GameConstants.ACTION_MOVE_LEFT)
			Input.action_release(GameConstants.ACTION_MOVE_RIGHT)
		var direction: String = GameConstants.ACTION_MOVE_RIGHT if previous == GameConstants.TOWN_ROOM_ID else GameConstants.ACTION_MOVE_LEFT
		if not Input.is_action_pressed(direction):
			Input.action_press(direction)
		if not Input.is_action_pressed(GameConstants.ACTION_SPRINT):
			Input.action_press(GameConstants.ACTION_SPRINT)
		await RenderingServer.frame_post_draw
		_tick()
	_end("run", "east_gate")
	Input.action_release(GameConstants.ACTION_MOVE_LEFT)
	Input.action_release(GameConstants.ACTION_MOVE_RIGHT)
	Input.action_release(GameConstants.ACTION_SPRINT)
	_check(_saves - count >= 10 and _saves - count == _arrivals - departures, "save on each east gate crossing")
	await _settle(0.2)


func _rooms() -> void:
	for room: String in DataManager.rooms:
		_world.load_room(room)
		await _sample("room", room)
		_check(GameState.current_room_id == room and GameState.can_player_move(), "room " + room)
	var morning: Dictionary = GameState.to_save_dict()
	var night: Dictionary = morning.duplicate(true)
	night.world_minutes = 1280
	GameState.from_save_dict(night)
	for room: String in CIRCUIT.slice(1):
		_world.load_room(room)
		await _sample("night", room)
	GameState.from_save_dict(morning)


func _interfaces() -> void:
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	for tab: int in range(-1, 10):
		_book.open_journal(tab)
		await _sample("interface", "page%d" % tab)
		_check(_book.is_journal_open() and _book._active_tab == tab, "page %d" % tab)
		_book.close_journal()
	_main.town_guide.toggle(_world.player.position)
	await _sample("interface", "map")
	_check(_main.town_guide.visible, "open town guide")
	_main.town_guide.switch_page()
	await _sample("interface", "roster")
	_main.town_guide.toggle(_world.player.position)
	EventBus.audio_menu_requested.emit()
	await _sample("interface", "settings")
	_check(_main.audio_menu.visible, "audio settings")
	_main.audio_menu.close()
	for loading: bool in [false, true]:
		EventBus.save_menu_requested.emit(loading)
		await _sample("stress" if loading else "interface", "load" if loading else "save")
		_check(_main.save_menu.visible and _main.save_menu.loading == loading, "save slots")
		_main.save_menu.close()
	var snapshot: Dictionary = GameState.to_save_dict()
	var full: Dictionary = snapshot.duplicate(true)
	for id: String in DataManager.items:
		full.inventory[id] = 1
	full.unlocked_skits.assign(DataManager.skits.keys())
	full.unlocked_books.assign(DataManager.books.keys())
	full.unlocked_codex.assign(DataManager.codex_entries.keys())
	GameState.from_save_dict(full)
	for tab: int in [0, 1, 2, 3, 8]:
		_book.open_journal(tab)
		await _sample("stress", "all%d" % tab)
		_check(_book.is_journal_open() and _book._active_tab == tab, "filled page %d" % tab)
		_book.close_journal()
	GameState.from_save_dict(snapshot)


func _repeat_rooms() -> void:
	for lap: int in 2:
		for room: String in AGAIN:
			_world.load_room(room)
			await _sample("warm%d" % lap, room)


static func prepare_fight(world: WorldMap, encounter: String) -> bool:
	var data: Dictionary = DataManager.get_encounter(encounter)
	for room: Dictionary in DataManager.rooms.values():
		for marker: Dictionary in room.get("encounters", []):
			if marker.id != encounter:
				continue
			if marker.has("requires_flag"):
				GameState.set_flag(marker.requires_flag)
			if room.has("arrival"):
				GameState.set_flag(room.arrival.complete_flag)
			if data.has("story"):
				GameState.set_flag(data.story.intro_flag)
			world.load_room(room.id)
			return GameState.current_room_id == room.id and GameState.can_player_move()
	return false


func _battles() -> void:
	var before: Dictionary = GameState.to_save_dict()
	for encounter: String in BATTLES:
		_check(prepare_fight(_world, encounter), "arrive before " + encounter)
		var battle: BattleEngine = GameState.begin_battle(encounter, 42)
		_check(battle != null, "fight " + encounter)
		if battle == null:
			continue
		_main.hud.hide()
		_main.world_viewport_container.hide()
		EventBus.battle_music_changed.emit(encounter)
		_main.battle_ui.open(battle)
		await _sample("battle", encounter)
		_check(_main.battle_ui.visible and GameState.ui_mode == GameConstants.UIMode.BATTLE, "battle menu")
		_main.battle_ui.hide()
		_main.world_viewport_container.show()
		_main.hud.show()
		EventBus.battle_music_changed.emit("")
		GameState.from_save_dict(before)


func _opening() -> void:
	_world.load_room(GameConstants.DEFAULT_ROOM_ID)
	EventBus.dialogue_id_requested.emit(GameConstants.INTRO_DIALOGUE_ID)
	await _sample("dialogue", "opening", 6.0)
	_check(_main.dialogue_box.visible, "intro")
