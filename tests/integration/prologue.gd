extends "res://tests/integration/replay.gd"

const RouteProbe := preload("res://tests/integration/route_probe.gd")
const MixRecorder := preload("res://tests/integration/mix_recorder.gd")

var recorder: MixRecorder

var main: Node
var player: Player
var start: int
var pages: int
var chars: int
var survey_ruin: bool = "--survey-ruin" in OS.get_cmdline_user_args()
var avoid_slimes: bool = "--avoid-slimes" in OS.get_cmdline_user_args()
var retry: bool = "--retry" in OS.get_cmdline_user_args()
var fast: bool = "--quick" in OS.get_cmdline_user_args()
var out: String = OS.get_environment("WALK_OUT")
var corrections: int
var _idle: float
var keys: Array[String] = [GameConstants.ACTION_MOVE_LEFT, GameConstants.ACTION_MOVE_RIGHT, GameConstants.ACTION_MOVE_UP, GameConstants.ACTION_MOVE_DOWN]


func _process(delta: float) -> void:
	if start > 0 and is_instance_valid(main):
		_idle += delta
		if _idle > 45.0:
			fail("No new input or dialogue in " + GameState.current_room_id)
			return
	if recorder != null and is_instance_valid(main):
		recorder.sample(main.sound)


func _exit_tree() -> void:
	release()
	if recorder != null:
		recorder.finish()
	super()


func log_event(msg: String) -> void:
	_idle = 0.0
	print("%.2fs  " % ((Time.get_ticks_msec() - start) / 1000.0), msg, "   ", GameState.current_room_id, " ", player.position, " pages=", pages, " chars=", chars)


func photo(tag: String) -> void:
	if recorder == null and out != "" and not fast and DisplayServer.get_name() != "headless":
		var frame: int = Engine.get_frames_drawn()
		await get_tree().process_frame
		if Engine.get_frames_drawn() == frame:
			RenderingServer.force_draw(false)
			if main.prelude.visible:
				RenderingServer.force_draw(false)
		var path: String = out.path_join(tag + ".png")
		if get_viewport().get_texture().get_image().save_png(path) != OK:
			fail("cannot save " + path)


func pause(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func press(action: String = "interact") -> void:
	_idle = 0.0
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = true
	get_viewport().push_input(e, true)


func play_memory() -> void:
	var memory: Prelude = main.prelude
	if "--skip-prelude" in OS.get_cmdline_user_args():
		press("cancel")
		press()
		return
	const Beat = GameConstants.Memory
	for i: int in 16:
		if not memory.visible:
			return
		var current: int = memory.beat
		var key: String = Beat.keys()[current].to_lower()
		print("Prelude ", key)
		if current == Beat.FLASH:
			await pause(0.55)
			await photo("meteors")
			await pause(Starfall.READY - 0.45)
		await pause(0.04 if fast else 2.2)
		await photo(key)
		press()
	fail("stuck at " + Beat.keys()[memory.beat])


func read_pages(tag: String) -> void:
	var box: DialogueBox = main.dialogue_box
	var n: int = 0
	var previous: String = ""
	while box.is_dialogue_active():
		var line: String = box.text_label.get_parsed_text()
		var fresh: bool = line != previous
		if fresh:
			pages += 1
			chars += line.length()
			log_event(line)
			previous = line
		if not fast:
			await pause(maxf(1.6, line.length() / 7.0 + 0.45) if fresh else 1.0)
			if n == 0 or line.length() > 48 or box._lines[box._line_index].has("paper") or not box._sketch.is_empty() or (tag == "wake" and n == 3):
				await photo(tag + str(n))
		if box.register.visible:
			var page: int = box.register.page
			if page in [GameConstants.Register.TOWN, GameConstants.Register.KITCHEN]:
				press(GameConstants.ACTION_MOVE_RIGHT)
			if page == GameConstants.Register.TITLE:
				await pause(2.6)
			await photo("register" + str(page))
			press()
		elif box.exhibit.visible:
			await photo("exhibit_" + box.exhibit.mode + str(n))
			press()
		elif tag in ["letter", "breakfast"] and box.choices_panel.visible:
			await photo(tag + "_choice")
			if survey_ruin:
				press(GameConstants.ACTION_MOVE_DOWN)
			await pause(0.05 if fast else 1.0)
			press()
		elif tag == "ruin_survey_plate" and n == 0:
			if box.text_label.visible_characters >= 0:
				press()
			if not box.choice_detail.visible or not box.choices_panel.visible:
				fail("no survey close-up")
				return
			await photo("plate_detail")
			press(GameConstants.ACTION_MOVE_DOWN)
			await pause(0.05 if fast else 0.7)
			press()
		elif box.survey.selecting:
			await photo("survey")
			press(GameConstants.ACTION_MOVE_RIGHT)
			await pause(0.05 if fast else 0.55)
			press(GameConstants.ACTION_MOVE_RIGHT)
			await pause(0.05 if fast else 0.65)
			press()
			if box.survey.selecting:
				fail("survey did not connect the cart tracks")
				return
			log_event("bridge located")
		else:
			if box.survey.visible:
				await photo("survey_inked" if box.survey.drawing else "tracing" + str(box.survey.tracing))
			if box.text_label.visible_characters >= 0:
				press()
			if not box.choices_panel.visible:
				press()
		n += 1
		if n > 35:
			fail("dialogue")
			return
	log_event(tag + " closed")


func fail(msg: String) -> void:
	release()
	push_error("Prologue replay failed: " + msg)
	get_tree().quit(1)


func release() -> void:
	for key: String in keys:
		Input.action_release(key)


func walk(x: int, y: int) -> void:
	var dest: Vector2 = Vector2(x, y)
	var room: String = GameState.current_room_id
	var path: Array[Vector2] = RouteProbe.new(main.world_map).trace(dest)
	var last: Vector2 = player.position
	var stuck: int = 0
	log_event("go " + str(dest) + " steps " + str(path.size()))
	for i: int in range(1900):
		if room != GameState.current_room_id or not GameState.can_player_move() or player.position.distance_to(dest) < 6:
			break
		while not path.is_empty() and path[0].distance_to(player.position) < 8:
			path.pop_front()
		var target: Vector2 = dest if path.is_empty() else path[0]
		for pt: Vector2 in path:
			if pt.distance_to(player.position) > 24 or player.test_move(player.global_transform, pt - player.position):
				break
			target = pt
		var delta: Vector2 = target - player.position
		release()
		if absf(delta.x) > 3:
			Input.action_press(keys[1 if delta.x > 0 else 0])
		if absf(delta.y) > 3:
			Input.action_press(keys[3 if delta.y > 0 else 2])
		await get_tree().physics_frame
		stuck = stuck + 1 if player.position.distance_to(last) < 0.2 else 0
		last = player.position
		if stuck >= 8 or i % 100 == 99:
			if stuck >= 8:
				corrections += 1
				log_event("adjust " + str(dest))
			stuck = 0
			path = RouteProbe.new(main.world_map).trace(dest)
		if i == 1899:
			fail("stuck " + str(dest))
	release()
	await pause(0.35)
	if avoid_slimes and room == "room_windbell_road" and main.battle_ui.visible:
		fail("unexpected battle on the road at %s while heading to %s" % [player.position, dest])
		return
	log_event("arrived " + str(player.get_current_target_summary().get("id", "")))


func inspect_at(id: String, x: int, y: int, times: int = 1, tag: String = "") -> void:
	await walk(x, y)
	Input.action_press(GameConstants.ACTION_MOVE_UP)
	await get_tree().physics_frame
	await get_tree().physics_frame
	release()
	await pause(0.14)
	if player.get_current_target_summary().get("id", "") != id:
		await photo("miss")
		fail("target " + id)
		return
	for i: int in range(times):
		await photo(tag + "_near" if not tag.is_empty() else id + str(i))
		press()
		await read_pages(id if tag.is_empty() else tag)
		await pause(0.7)


func fight(tag: String) -> void:
	var ui: BattleUI = main.battle_ui
	log_event("battle " + tag)
	var turns: int = 0
	while ui.visible:
		while ui.menu == GameConstants.BattleMenu.RESOLVING:
			await get_tree().process_frame
		if ui.menu == GameConstants.BattleMenu.RESULT:
			log_event("result rounds %d units %s" % [ui.battle.round_number, str(ui.battle.result().units)])
			await photo(tag + "result")
			await pause(0.1 if fast else 3.0)
			press()
			break
		turns += 1
		var actor: Dictionary = ui.battle.unit(ui.battle.current_actor())
		log_event("turn %d  %s  HP %d  SP %d" % [ui.battle.round_number, actor.id, actor.hp, actor.sp])
		await pause(0.05 if fast else 1.3)
		if actor.sp >= ui.battle.skill_info(actor.skills[0]).sp_cost:
			press("move_down")
			press()
		if ui.battle.round_number >= 3:
			press("battle_boost_inc")
			press("battle_boost_inc")
		await pause(0.05 if fast else 1.0)
		press()
		await pause(0.05 if fast else 0.8)
		await photo(tag + str(turns))
		press()
		if turns > 17:
			fail("battle")
			return
	await pause(0.2)
	log_event("finished " + tag + " " + str(GameState.vitals))


func save_and_return() -> void:
	var here: Vector2 = player.position
	var journey: Dictionary = GameState.journey_progress()
	var inventory: Dictionary = GameState.inventory.duplicate(true)
	var flags: Dictionary = GameState.flags.duplicate(true)
	press(GameConstants.ACTION_SAVE_MENU)
	await photo("manual")
	press()
	await pause(0.2)
	await walk(416, 554)
	if player.position.distance_to(here) < 60.0:
		fail("did not leave save point")
		return
	press(GameConstants.ACTION_LOAD_MENU)
	press("move_down")
	press()
	await photo("load")
	press("move_right")
	press()
	await pause(0.4)
	if not GameState.can_player_move() or player.position.distance_to(here) > 1.0 or GameState.flags != flags or GameState.inventory != inventory or GameState.journey_progress() != journey:
		fail("manual reload lost progress")
		return
	log_event("manual reload OK")


func lose_and_return() -> void:
	var ui: BattleUI = main.battle_ui
	var gold: int = GameState.gold
	var exp_before: int = GameState.party_exp
	for i: int in 120:
		_idle = 0.0
		while ui.menu == GameConstants.BattleMenu.RESOLVING:
			await get_tree().process_frame
		if ui.menu == GameConstants.BattleMenu.RESULT:
			break
		for step: int in GameConstants.BATTLE_COMMANDS.find(GameConstants.BattleAction.DEFEND):
			press("move_down")
		press()
	if ui.battle.outcome != GameConstants.BattleOutcome.DEFEAT:
		fail("expected defeat")
		return
	log_event("defeat after defending %d rounds" % ui.battle.round_number)
	await photo("defeat")
	press()
	await pause(0.6)
	if GameState.current_room_id != GameConstants.TOWN_ROOM_ID or not GameState.has_flag("flag_roland_headed_to_ruin") or GameState.has_flag("flag_boss_windmill_defeated") or GameState.gold != gold - 10 or GameState.party_exp != exp_before:
		fail("unexpected loss settlement")
		return
	log_event("revived")
	await walk(1378, 624)
	if avoid_slimes and not await bypass_slimes("east"):
		return
	await walk(816, 190)
	await walk(416, 390)
	await walk(512, 202)
	if not ui.visible or main.dialogue_box.is_dialogue_active():
		fail("expected immediate retry")
		return
	log_event("retry OK")


func bypass_slimes(leg: String) -> bool:
	var exp_before: int = GameState.party_exp
	var points: Array[int] = [320, 492]
	if leg == "west":
		points.reverse()
	elif leg == "gate":
		points[1] = 424
	for x: int in points:
		await walk(x, 274)
		if GameState.current_room_id != "room_windbell_road" or not GameState.can_player_move() or GameState.party_exp != exp_before or GameState.has_flag("flag_road_slimes_defeated"):
			fail("north path interrupted heading %s at %s" % [leg, player.position])
			return false
	log_event("slimes bypassed " + leg)
	await photo("bypass_retry" if leg == "east" and GameState.has_flag("flag_roland_headed_to_ruin") else "bypass_" + leg)
	return true


func check_rewards(saved: Dictionary) -> bool:
	var gold: int = (130 if avoid_slimes else 162) - (10 if retry else 0)
	var battle_exp: int = 45 if avoid_slimes else 73
	if saved.gold != gold or saved.party_exp != battle_exp or saved.flags.get("flag_road_slimes_defeated", false) == avoid_slimes:
		return false
	for actor: String in GameState.party_ids:
		var growth: Dictionary = GameState.progression(actor)
		if growth.exp != battle_exp + 122 or growth.stats.level != 4 or growth.points != 4:
			return false
	log_event("rewards %d G, %d battle EXP, %d total EXP, Lv.4, 4 points each" % [gold, battle_exp, battle_exp + 122])
	return true


func play_morning() -> void:
	await read_pages("wake")
	await photo("first_steps")
	if GameState.party_ids != ["raine"] or main.world_map.follower.visible:
		fail("A companion appeared before breakfast")
		return
	await inspect_at("raine_window", 302, 114, 1, "window")
	await inspect_at("raine_map_poster", 218, 114, 1, "world_map")
	await inspect_at("raine_bookshelf", 382, 180, 1, "chronicle")
	await inspect_at("raine_compass", 154, 186, 1, "compass")
	if not fast:
		await pause(2.45)
	await photo("stairs")
	await walk(248, 396)
	await photo("living")
	await inspect_at("home_kettle", 200, 176, 1, "kettle")
	await inspect_at("home_door_chime", 132, 114, 1, "chime")
	await inspect_at("home_map_tube", 192, 384, 1, "map_tube")
	await walk(288, 428)
	await read_pages("town")
	await photo("postbox")
	await inspect_at("town_mailbox", 388, 301, 1, "letter")
	press("town_guide")
	await pause(0.2 if fast else 4.0)
	await photo("map")
	press("cancel")
	await photo("find_friend")
	await inspect_at("morning_hilda", 668, 542, 1, "breakfast")
	if not fast:
		await pause(0.68)
		await photo("joining")
	await pause(0.4 if fast else 3.2)
	await photo("together")
	if GameState.party_ids != ["raine", "hilda"] or not main.world_map.follower.visible or GameState.has_flag("flag_seen_pickle_seal"):
		fail("Hilda did not join cleanly at the stone well")
		return
	await inspect_at("pickle_jar_01", 1174, 326, 1, "yard_seal")
	await photo("bell")
	if not GameState.has_flag("flag_seen_pickle_seal"):
		fail("Inspecting the yard jar did not open the east gate")
		return
	log_event("friends joined and east gate opened")


func _ready() -> void:
	if "--record-mix" in OS.get_cmdline_user_args():
		recorder = MixRecorder.new()
		if not recorder.begin(out):
			fail("recording requires graphics and a writable WALK_OUT without prologue.wav")
			return
	get_tree().create_timer(600.0 if fast else 900.0).timeout.connect(fail.bind("timeout"))
	main = _make_main()
	add_child(main)
	player = main.world_map.player
	if not main.title_screen.visible:
		fail("Title missing")
		return
	await pause(0.05 if fast else 2.5)
	await photo("title")
	press()
	if not main.prelude.visible:
		fail("Prelude missing")
		return
	await play_memory()
	while not main.dialogue_box.is_dialogue_active():
		await get_tree().process_frame
	start = Time.get_ticks_msec()
	await play_morning()
	await walk(1378, 624)
	await inspect_at("road_signpost_01", 178, 283)
	if "--meadow" in OS.get_cmdline_user_args():
		var goal: String = GameState.journey_progress().goal
		await walk(320, 387)
		await inspect_at("npc_tov", 473, 242)
		await inspect_at("npc_lina", 385, 292)
		await walk(512, 88)
		if GameState.journey_progress().goal != goal or GameState.get_inspect_count("npc_lina") != 1:
			fail("meadow visit")
			return
		log_event("meadow visit OK")
	if avoid_slimes:
		if not await bypass_slimes("east"):
			return
	else:
		await walk(420, 332)
		await fight("slimes")
	await inspect_at("road_stone_pillar", 632, 250)
	await walk(816, 190)
	await inspect_at("ruin_mural_01", 416, 554)
	await inspect_at("ruin_wind_dial_l", 289, 534, 2)
	if survey_ruin:
		await inspect_at("ruin_survey_plate", 202, 529)
		await photo("plate_open")
	if GameState.has_flag("flag_ruin_dividers_found") != survey_ruin or GameState.get_item_count("hawk_dividers") != int(survey_ruin):
		fail("unexpected survey plate reward")
		return
	await inspect_at("ruin_wind_dial_r", 543, 534)
	if "--reload" in OS.get_cmdline_user_args():
		await save_and_return()
	await walk(416, 390)
	await walk(512, 202)
	await read_pages("guard")
	if retry:
		await lose_and_return()
	await fight("guardian")
	await read_pages("redraw")
	await pause(0.3)
	await walk(416, 390)
	await walk(416, 653)
	if avoid_slimes and not await bypass_slimes("west"):
		return
	await walk(46, 304)
	await read_pages("seal")
	await pause(0.3)
	await photo("upgrade")
	await walk(1378, 624)
	if avoid_slimes:
		if not await bypass_slimes("gate"):
			return
	else:
		await walk(495, 270)
	await walk(423, 193)
	await read_pages("farewell")
	press(GameConstants.ACTION_OPEN_JOURNAL)
	await pause(0.25)
	await photo("atlas")
	press(GameConstants.ACTION_MOVE_UP)
	press()
	await pause(0.25)
	await photo("journey")
	press(GameConstants.ACTION_MOVE_DOWN)
	await pause(0.25)
	await photo("report")
	if "第一条风信" not in main.book_reader_ui.detail_title.text:
		fail("missing report")
		return
	press(GameConstants.ACTION_OPEN_JOURNAL)
	if survey_ruin and (GameState.equipped.get("hawk_dividers") != "raine" or GameState.get_item_count("cartographer_goggles") != 1):
		fail("unexpected handoff equipment")
		return
	var saved: Dictionary = main.save_system.read_slot(GameConstants.AUTO_SLOT).data
	if not saved.flags.get("flag_prologue_completed", false) or saved.current_room_id != GameState.current_room_id or GameState.journey_progress().papers.size() != 9:
		fail("gate save or pages")
		return
	if not check_rewards(saved):
		fail("unexpected gate rewards")
		return
	log_event("END " + str(GameState.flags) + " corrections " + str(corrections) + " game " + str(GameState.played_seconds))
	await pause(0.1 if fast else 3.3)
	if recorder != null:
		var valid: bool = recorder.finish()
		recorder = null
		if not valid:
			fail("master capture silent, clipped, incomplete or unwritable")
			return
	var finished: bool = GameState.has_flag("flag_prologue_completed") and GameState.current_room_id == "room_west_border_gate"
	await _finish_replay(main, 0 if finished and GameState.progression("raine").stats.level == 4 else 1)
