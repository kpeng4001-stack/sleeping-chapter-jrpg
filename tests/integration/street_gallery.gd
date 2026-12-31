extends "res://tests/integration/replay.gd"

const TOWN := GameConstants.TOWN_ROOM_ID
const RIDGE := "room_old_windmill_ruin"
const PANORAMAS := ["commons/town", "ridge/full", "ridge/cellar"]
const NIGHT := 1250
const MORNING := 600

var _out: String = OS.get_environment("GALLERY_OUT")
var _failed: bool
var _shots: Dictionary
var _digests: Dictionary


func _ready() -> void:
	if _out.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Street gallery requires GALLERY_OUT and a graphics display")
		get_tree().quit(1)
		return
	AudioServer.set_bus_mute(0, true)
	await _streets()
	await _buildings()
	await _visits()
	await _countryside()
	await _frames(6)
	GameState.reset_new_game()
	print("Gallery: %d photos" % _shots.size())
	await _finish_replay(null, 1 if _failed else 0)


func _streets() -> void:
	await _shoot("commons/town")
	await _shoot("town/mail", TOWN, [388, 305])
	await _shoot("town/read", TOWN, [388, 305], MORNING, "town_mailbox")
	await _shoot("commons/notes", TOWN, [730, 343])
	await _shoot("town/windmill", TOWN, [1220, 348])
	await _shoot("town/pan", TOWN, [1204, 320])
	await _shoot("commons/east", TOWN, [1250, 624])
	await _shoot("commons/bridge", TOWN, [352, 656])
	await _shoot("town/night", TOWN, [352, 656], NIGHT)
	await _shoot("commons/night", TOWN, [440, 300], NIGHT)
	await _shoot("plaza/well", TOWN, [710, 564])
	await _shoot("plaza/dawn", TOWN, [710, 564], 390)
	await _shoot("plaza/noon", TOWN, [710, 564], 720)
	await _shoot("plaza/dusk", TOWN, [710, 564], 1080)
	await _shoot("plaza/late", TOWN, [710, 564], 1320)
	await _shoot("plaza/walk", TOWN, [740, 901])
	await _shoot("plaza/market", TOWN, [688, 1194])
	await _shoot("plaza/sunset", TOWN, [688, 1194], 1110)
	await _shoot("plaza/night", TOWN, [688, 1194], NIGHT)
	await _shoot("commons/south", TOWN, [742, 1710])
	await _shoot("commons/lane", TOWN, [742, 2150])
	await _shoot("commons/farm", TOWN, [285, 2150])
	await _shoot("commons/linen", TOWN, [1140, 2150])
	await _shoot("commons/evening", TOWN, [959, 2160], 1060)
	await _shoot("commons/harvest", TOWN, [367, 2150], 1120)
	await _shoot("commons/night_lane", TOWN, [1140, 2150], NIGHT)
	await _shoot("commons/visit", TOWN, [899, 2076], MORNING, "home_bird")


func _buildings() -> void:
	await _shoot("houses/home")
	await _shoot("houses/night_home", TOWN, [], NIGHT)
	await _shoot("houses/living", "room_raine_living")
	await _shoot("houses/moon", "room_raine_living", [], NIGHT)
	await _shoot("houses/attic", "room_raine_house")
	await _shoot("houses/inn", TOWN, [248, 595])
	await _shoot("houses/night_inn", TOWN, [248, 595], NIGHT)
	await _shoot("houses/lobby", "room_windbell_inn")
	await _shoot("houses/guestroom", "room_inn_upstairs")
	for door: Dictionary in DataManager.get_room(TOWN).portals:
		var room: String = door.target_room
		if DataManager.town.keeper(room).is_empty() or room == "room_windbell_inn":
			continue
		var shop: String = room.trim_prefix("room_")
		var point: Array = [door.pos[0], door.pos[1] + 59]
		await _shoot("guild/front_" + shop, TOWN, point, 690)
		await _shoot("guild/" + shop, room, [], 690)
		await _shoot("guild/night_" + shop, TOWN, point, NIGHT)


func _visits() -> void:
	await _shoot("family/post", "room_home_post", [], 1310)
	await _shoot("family/fisher", "room_home_fisher", [], NIGHT)
	await _shoot("family/farm", "room_home_farm", [], NIGHT)
	await _shoot("family/bird", "room_home_bird", [], 465)
	await _shoot("family/letters", "room_home_post", [84, 173], 1310, "keepsake_mail")
	await _shoot("family/reply", "room_home_post", [84, 173], 1310, "keepsake_mail")
	await _shoot("family/toy", "room_home_bird", [477, 375], 465, "keepsake_toys")
	await _shoot("family/closed")
	await _shoot("family/home", TOWN, [], NIGHT)
	await _shoot("family/roster", TOWN, [], NIGHT)
	await _shoot("family/market", TOWN, [688, 1194], 901)
	await _shoot("late_dinner", "room_windbell_inn", [], 1155)
	await _shoot("inn_stove", "room_windbell_inn", [164, 196], MORNING, "inn_stove_01")
	await _shoot("wait", TOWN, [848, 666], MORNING, "square_bench")
	await _shoot("road_day", "room_windbell_road", [323, 286], 600)
	await _shoot("road_night", "room_windbell_road", [323, 286], 1320)
	await _shoot("wake", "room_inn_upstairs", [160, 243], NIGHT, "inn_west_bed")
	await _shoot("roland_kerchief", TOWN, [1148, 777], 0, "npc_roland")


func _countryside() -> void:
	await _shoot("copper_forge", "room_copper_forge")
	await _shoot("ridge/full", RIDGE)
	await _shoot("ridge/entry", RIDGE)
	await _shoot("ridge/marks", RIDGE, [205, 552])
	await _shoot("ridge/cellar", "room_wind_cellar")
	await _shoot("ridge/tusks", "room_bell_meadow", [633, 523])
	await _shoot("ridge/east", RIDGE, [521, 554])
	await _shoot("ridge/cross", RIDGE, [416, 350])
	await _shoot("ridge/north", RIDGE, [416, 239])
	await _shoot("ridge/scene", RIDGE, [416, 198])
	await _shoot("meadow", "room_bell_meadow", [380, 533])


func _prepare(key: String, room: String, minute: int) -> void:
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	var data: Dictionary = GameState.to_save_dict()
	data.world_minutes = minute
	if key == "ridge/cellar":
		data.flags.flag_prologue_seal_obtained = true
		data.lure_counts.cellar_star = 3
	data.current_room_id = room
	if key in ["town/pan", "roland_kerchief"]:
		data.flags.flag_prologue_seal_obtained = true
	if key == "roland_kerchief":
		data.inventory.roland_kerchief = 1
	if key == "family/reply":
		data.flags.flag_joe_letter_01_done = true
	if key in ["ridge/east", "ridge/cross", "ridge/north", "ridge/scene"]:
		data.flags.flag_ruin_hay_cleared = true
	if key in ["ridge/cross", "ridge/north", "ridge/scene"]:
		data.flags.flag_ruin_wind_puzzle_solved = true
	if key == "ridge/scene":
		data.flags.flag_roland_headed_to_ruin = true
	GameState.from_save_dict(data)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _pose(main: Node, key: String, point: Array, target: String) -> bool:
	var world: WorldMap = main.world_map
	await _frames(4)
	if not point.is_empty() and not world.restore_player(point, "down" if target.is_empty() else "up"):
		return false
	await _frames(7)
	if key in PANORAMAS:
		var room: Dictionary = DataManager.get_room(GameState.current_room_id)
		world.player.camera.enabled = false
		main.world_viewport_container.stretch = false
		main.world_viewport.size = Vector2i(room.width_tiles, room.height_tiles) * int(room.tile_size)
		main.world_viewport.canvas_transform = Transform2D.IDENTITY
	elif key in ["family/closed", "family/home", "family/market", "family/roster"]:
		main.town_guide.toggle(world.player.position)
		if key != "family/market":
			main.town_guide.switch_page(1 if key == "family/roster" else -1)
		await _frames(30)
		return main.town_guide.visible
	elif not target.is_empty():
		var dialogue: DialogueBox = main.dialogue_box
		dialogue.text_speed = GameConstants.TEXT_SPEED_FACTORS.find(0.0)
		if world.player.get_current_target_summary().get("id") != target or not world.player.try_interact():
			return false
		if key == "inn_stove":
			dialogue.click_text()
			dialogue.click_text()
		if key in ["wake", "wait"]:
			for i: int in 10:
				if not dialogue.is_dialogue_active():
					break
				dialogue.click_text()
			if not main.shop_menu.visible or main.shop_menu.action != GameConstants.ShopAction.REST:
				return false
			if key == "wait":
				if main.shop_menu.goods.size() < 3:
					return false
				main.shop_menu._pick(2)
			await _frames(30)
			return main.shop_menu.visible
		if key == "roland_kerchief":
			for i: int in 10:
				if dialogue.choices_panel.visible:
					return true
				dialogue.click_text()
			return false
		return dialogue.is_dialogue_active()
	return GameState.can_player_move()


func _shoot(key: String, room: String = TOWN, point: Array = [], minute: int = MORNING, target: String = "") -> void:
	_prepare(key, room, minute)
	var main: Node = _make_main()
	add_child(main)
	var ready_for_photo: bool = await _pose(main, key, point, target)
	await _frames(4)
	await RenderingServer.frame_post_draw
	var view: Viewport = main.world_viewport if key in PANORAMAS else get_viewport()
	var path: String = _out.path_join(key + ".png")
	var image: Image = view.get_texture().get_image()
	var expected := Vector2i(1080, 960)
	if key in PANORAMAS:
		var config: Dictionary = DataManager.get_room(room)
		expected = Vector2i(config.width_tiles, config.height_tiles) * int(config.tile_size)
	if not ready_for_photo or GameState.current_room_id != room or GameState.day_minute() != minute:
		push_error("Check camera or interaction: " + key)
		_failed = true
	elif _shots.has(key):
		push_error("Duplicate camera name: " + key)
		_failed = true
	elif image.get_size() != expected:
		push_error("Unexpected frame size: " + key)
		_failed = true
	elif DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK or image.save_png(path) != OK:
		push_error("Unable to save " + path)
		_failed = true
	else:
		var digest: String = FileAccess.get_sha256(path)
		if digest.is_empty() or _digests.has(digest):
			push_error("Duplicate or unreadable image: %s and %s" % [key, _digests.get(digest, "")])
			_failed = true
		_digests[digest] = key
		print(key, " ", main.world_map.player.position, " ", GameState.day_minute())
		_shots[key] = true
	await _release_scene(main)
