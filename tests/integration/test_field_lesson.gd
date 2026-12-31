extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _tree: SceneTree
var _trail: Control


func run(parent: Node, check: Callable, directory: String) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = SaveSystem.new(directory)
	_main.audio_path = directory.path_join("audio.cfg")
	parent.add_child(_main)
	await _settle()
	_trail = _main.hud.get_node_or_null("TrailGuide")
	check.call(_trail != null, "Field guidance lives on the playable HUD")
	_key(KEY_ENTER)
	_key(KEY_X)
	_key(KEY_ENTER)
	await _settle()
	check.call(_main.dialogue_box.is_dialogue_active() and (_trail == null or not _trail.is_visible_in_tree()), "Skipping still waits for the last morning line")
	check.call(GameState.party_ids == ["raine"] and not _main.world_map.follower.visible, "Wake alone in the attic with only Raine playable")
	check.call(not _main.dialogue_box._lines.any(func(line: Dictionary) -> bool: return line.portrait == "hilda"), "No companion speaks from the bedroom")
	check.call(GameState.get_party_path_actions().size() == 1, "Cooking is unavailable before meeting the cook")
	_finish_chat()
	await _settle()
	check.call("Shift" not in _main.hud.room_sub_label.text, "The location tag has no permanent control help")
	check.call(_trail != null and _trail.is_visible_in_tree(), "Show the first objective as soon as control returns")
	if _trail != null:
		await _explore()
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _settle() -> void:
	for frame: int in 5:
		await _tree.process_frame


func _finish_chat() -> void:
	for i: int in 45:
		if not _main.dialogue_box.is_dialogue_active():
			break
		_key(KEY_ENTER)


func _settle_notifications() -> void:
	await _settle()
	for page: int in 6:
		if _main.hud._toast_tween == null:
			break
		_main.hud._toast_tween.custom_step(6.0)
		await _settle()
	_check.call(_main.hud._toast_tween == null, "The field hint comes back after all notification cards")
	await _settle()


func _stand(x: int, y: int) -> void:
	var walker: Player = _main.world_map.player
	walker.reset_trail(Vector2(x, y))
	walker.restore_facing(GameConstants.DIRECTION_UP)
	for frame: int in 6:
		await _tree.physics_frame


func _auto() -> Dictionary:
	return _main.save_system.read_slot(GameConstants.AUTO_SLOT).get("data", {})


func _check_solo() -> void:
	for id: String in DataManager.journey.morning.asides:
		var data: Dictionary = DataManager.interactables[id]
		var route := MorningRoute.new(DataManager.journey.morning, "attic")
		for entry: Dictionary in data.default:
			var adapted: Dictionary = route.alone(id, entry)
			_check.call(not adapted.lines.any(func(line: Dictionary) -> bool: return line.portrait == "hilda"), "No absent speaker at " + id)
			_check.call(entry.get("actions") == adapted.get("actions"), "Keep discovery rewards at " + id)
	var bad: Dictionary = DataManager.journey.morning.duplicate(true)
	bad.steps.breakfast.target = "npc_roland"
	_check.call(not MorningRoute.valid(bad, DataManager.rooms, DataManager.interactables, DataManager.characters), "Validate recruitment at the right character")
	bad = DataManager.journey.morning.duplicate(true)
	bad.steps.breakfast.lines[4].sketch = "roll"
	_check.call(MorningRoute.valid(bad, DataManager.rooms, DataManager.interactables, DataManager.characters), "A kept roll is a full illustration")
	bad.steps.breakfast.lines[4].paper = ["家", "井", "车"]
	_check.call(not MorningRoute.valid(bad, DataManager.rooms, DataManager.interactables, DataManager.characters), "A roll cannot cover a letter")
	bad = DataManager.journey.morning.duplicate(true)
	bad.steps.letter.lines = []
	_check.call(not MorningRoute.valid(bad, DataManager.rooms, DataManager.interactables, DataManager.characters), "Reject an unreadable letter")
	_check.call(not GameState.finish_morning_step("attic", "raine_desk") and not GameState.finish_morning_step("breakfast", "morning_hilda"), "Stale cues cannot advance a new journey")
	_check.call("0/3" in GameState.journey_progress().goal and "0/3" in GameState.room_hint(), "The diary and HUD agree on the attic clue count")
	var basics: Array = GameState.lesson_index().entries
	_check.call("map" not in basics and "forge" not in basics and "transfer" not in basics, "First steps do not explain unseen maps, smithing or party transfers")
	_check.call(GameState.get_party_path_actions().size() == 1 and not GameState.resolve_path_action("cat_dough", "treat").success, "Hilda cannot use her field action yet")


func _visit_attic_clues() -> void:
	var world: WorldMap = _main.world_map
	await _stand(302, 114)
	_key(KEY_Z)
	_check.call(_main.dialogue_box.exhibit.visible and _main.dialogue_box.exhibit.mode == "window", "Window opens the dawn sky exhibit")
	_finish_chat()
	await _settle()
	_check.call(GameState.get_inspect_count("raine_window") == 1 and "1/3" in GameState.room_hint(), "Tracing the window updates attic count to 1/3")
	await _stand(218, 114)
	_key(KEY_Z)
	_check.call(_main.dialogue_box.exhibit.visible and _main.dialogue_box.exhibit.mode == "world_map", "Wall map opens interactive Caelring pins")
	_finish_chat()
	await _settle()
	_check.call(GameState.get_inspect_count("raine_map_poster") == 1 and "2/3" in GameState.room_hint(), "Checking the wall map updates attic count to 2/3")
	await _stand(154, 186)
	_key(KEY_Z)
	_check.call(not _main.hud.toast_vbox.is_visible_in_tree(), "Put away the previous reminder while reading a story")
	_check.call(_main.dialogue_box.is_dialogue_active() and _main.dialogue_box.exhibit.visible and _main.dialogue_box.exhibit.mode == "compass", "Compass opens the rotating cover exhibit")
	_check.call(GameState.get_inspect_count("raine_compass") == 0, "Inspect before putting the compass away")
	_finish_chat()
	await _settle()
	_check.call(_main.hud.toast_vbox.is_visible_in_tree() and _main.hud._toast_tween != null, "Resume interrupted notifications after the last line")
	await _settle_notifications()
	_check.call("codex_raine_compass" in GameState.unlocked_codex and GameState.get_inspect_count("raine_compass") == 1, "Keep the normal compass reward once")
	_check.call(_auto().get("morning") == "letter" and _auto().get("party_ids") == ["raine"], "Save the solo journey after completing all three attic clues")
	_check.call(not GameState.finish_morning_step("attic", "raine_compass"), "Cannot finish attic clues twice")
	_check.call(GameState.departure_reminder("room_raine_living").is_empty() and not world.follower.visible, "Free to leave the bedroom alone")


func _choose_reply() -> void:
	for attempt: int in 24:
		if _main.dialogue_box.choices_panel.visible:
			break
		_key(KEY_Z)
	_check.call(_main.dialogue_box.choices_panel.visible and GameState.party_ids == ["raine"], "Listen to the whole conversation before choosing a reply")
	_check.call(_main.dialogue_box.choices_panel.get_rect().end.y < 260.0, "Morning choices leave the actors and basket unobstructed")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check.call(not _main.world_map.follower.visible and GameState.party_ids == ["raine"], "The reply must finish before joining")
	_finish_chat()


func _meet_friend() -> void:
	var world: WorldMap = _main.world_map
	var friend: Interactable = world.entities_layer.get_node_or_null("Npc_morning_hilda") as Interactable
	_check.call(friend != null and not world.follower.visible, "Only one Hilda waits by the well")
	_check.call(_trail.visible and _trail.lesson_id == "inspect" and _trail.target == Vector2(388, 272), "The blue postbox is the first stop in town")
	_key(KEY_M)
	_check.call("map" in GameState.lesson_index().entries and "townmap" in GameState.lesson_index().entries, "The first map opens both useful pages")
	_check.call(_main.town_guide.destination == "town_mailbox" and _main.town_guide._pins.any(func(pin: Dictionary) -> bool: return pin.id == "town_mailbox"), "Pin the right mailbox on M")
	_key(KEY_M)
	var jar: Interactable = world.entities_layer.get_node("Obj_pickle_jar_01") as Interactable
	jar.interact()
	_finish_chat()
	_check.call(not GameState.has_explored("pickle_jar_01") and not GameState.has_flag("flag_seen_pickle_seal"), "An early shortcut to the jar cannot open the road")
	if friend == null:
		return
	friend.interact()
	_finish_chat()
	_check.call(_auto().get("morning") == "letter" and not GameState.waiting_friend().is_empty(), "A detour to the well keeps the letter objective")
	GameState.record_default_inspection("cat_dough")
	_check.call("skit_cat" in GameState.unlocked_skits and GameState.get_unwatched_skits().is_empty(), "Collect a skit without making the absent cook speak")
	var before_errand: Dictionary = GameState.to_save_dict()
	_check.call(GameState.open_commissions("notice_board_01") and GameState.accept_commission("daily_well"), "Accept a town errand before recruiting Hilda")
	_key(KEY_X)
	await _settle()
	var errand: Array = GameState.resolve_default_interaction("town_well").entry.lines
	_check.call("眨眼" in str(errand) and not errand.any(func(line: Dictionary) -> bool: return line.portrait == "hilda"), "The commission gives its clue without a missing companion")
	GameState.from_save_dict(before_errand)
	await _settle()
	var alone: Array = GameState.lesson_index().entries
	_check.call("treat" not in alone and "camp" not in alone and "forge" not in alone and "pay" not in alone, "Arrival and a solo skit do not teach actions that cannot yet be taken")
	EventBus.skit_play_requested.emit("skit_cat")
	_check.call(not _main.dialogue_box.is_dialogue_active(), "No stale skit shortcut before forming the party")
	world.entities_layer.get_node("Obj_town_mailbox").interact()
	await _settle()
	_check.call(world._stage != null and world._stage.has_node("npc_postman_joe") and world._stage.has_node("raine"), "Stage Joe and Raine together at the blue mailbox")
	_choose_reply()
	await _settle()
	_check.call(_trail.visible and _trail.target == friend.position and "希尔达" in GameState.room_hint(), "F1 and the map lead to a real person")
	_key(KEY_M)
	_check.call(_main.town_guide.destination == "morning_hilda" and _main.town_guide._pins.any(func(pin: Dictionary) -> bool: return pin.id == "morning_hilda" and pin.pos == friend.position), "The guide pin follows Hilda at the well")
	_key(KEY_M)
	await _stand(668, 542)
	_check.call(friend.is_targeted() and friend.indicator.is_visible_in_tree(), "The basket is easy to find")
	_key(KEY_Z)
	await _settle()
	_check.call(not friend.indicator.is_visible_in_tree() and not world.player.anim_sprite.visible, "No floating prompt or duplicate player during breakfast")
	if world._stage != null:
		var cook: AnimatedSprite2D = world._stage.get_node("hilda")
		var artist: AnimatedSprite2D = world._stage.get_node("raine")
		_check.call(cook.position.x < artist.position.x and cook.animation == "idle_right" and artist.animation == "idle_left", "Old friends face each other across the basket")
	else:
		_check.call(false, "Stage the conversation at the well")
	var box: DialogueBox = _main.dialogue_box
	for page: int in 8:
		box._finish_typing_current_line()
		_check.call((box._sketch == "roll") == (page in [4, 5, 6]), "Keep the bite in view only while the friends talk about it " + str(page))
		await _settle()
		var age: float = box._sketch_age
		_key(KEY_ENTER)
		if page in [4, 5]:
			_check.call(age > 0.0 and box._sketch_age >= age, "Turning the page must not restart the close-up")
	_choose_reply()
	await _settle()
	_check.call(_trail.visible and _trail.lesson_id == "talk" and not _trail.body.visible, "Point at the yard jar while the joining notification is visible, without overlaying two messages")
	await _settle_notifications()
	_check.call(world.follower.visible and not world.entities_layer.has_node("Npc_morning_hilda"), "Hilda leaves her stall and joins right after breakfast")
	_check.call(_auto().get("party_ids") == ["raine", "hilda"] and not _auto().has("morning") and not GameState.has_flag("flag_seen_pickle_seal"), "Save both friends at the well before inspecting the jar")
	var joined: Array = GameState.lesson_index().entries
	_check.call("treat" in joined and "camp" in joined and "study" not in joined, "Teach cooking and skits as soon as Hilda joins")
	_check.call(GameState.get_party_path_actions().size() == 2 and "skit_cat" in GameState.get_unwatched_skits() and "skit_shield_egg" in GameState.get_unwatched_skits(), "Cooking and camp skits work for free town exploration")
	_check.call(_trail.visible and _trail.lesson_id == "talk" and _trail.target == Vector2(1174, 294), "Lead both friends to the northeast yard jar")
	_key(KEY_F9)
	_key(KEY_ENTER)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	for frame: int in 10:
		await _tree.physics_frame
	await _settle_notifications()
	_check.call(GameState.can_player_move() and not GameState.has_flag("flag_seen_pickle_seal") and world.follower.visible and not world.entities_layer.has_node("Npc_morning_hilda"), "Reloading after well join keeps dual party cleanly")
	await _stand(1174, 326)
	_check.call(_main.hud.prompt_panel.visible and "Z" in _trail.body.text and "圆盘" in _trail.body.text, "Teach jar interaction when the jar is in reach")
	_check.call(world.entities_layer.has_node("Npc_npc_roland"), "Roland is on duty before the road bell")
	_key(KEY_Z)
	await _settle()
	_check.call(world._stage != null and world._stage.has_node("npc_uncle_ba") and world._stage.has_node("npc_roland") and world._stage.has_node("hilda"), "Stage the live seal and road bell scene in Uncle Ba's yard")
	_finish_chat()
	await _settle()
	await _settle_notifications()
	_check.call(not world.entities_layer.has_node("Npc_npc_roland"), "Roland leaves patrol immediately to stop the carts")
	world.load_room(GameConstants.TOWN_ROOM_ID, "from_house")
	await _settle()
	_check.call(not world.entities_layer.has_node("Npc_npc_roland"), "Revisiting the square before the guardian fight cannot recall Roland")
	_check.call(GameState.has_flag("flag_seen_pickle_seal") and _auto().inspect_counts.get("pickle_jar_01") == 1, "Inspecting the jar together opens the east gate directly")
	_check.call(not GameState.finish_morning_step("breakfast", "morning_hilda") and GameState.resolve_default_interaction("pickle_jar_01").stage_index == 1, "No repeated seal or second follower")
func _explore() -> void:
	_check_solo()
	var hud: HudOverlay = _main.hud
	_check.call(_trail.lesson_id == "walk" and "WASD" in _trail.body.text and _trail.target == Vector2(302, 76), "Lead the player to the attic clues without locking the room")
	_check.call(hud.toast_vbox.get_child_count() == 0, "No lesson toast on top of the field strip")
	var walker: Player = _main.world_map.player
	walker.reset_trail(Vector2(420, 128))
	walker.camera.force_update_scroll()
	await _settle()
	_check.call(not _trail.body.is_visible_in_tree() and not _trail.get_node("Read").is_visible_in_tree(), "Leave the top-right attic area and player uncovered")
	walker.reset_trail(Vector2(200, 256))
	walker.camera.force_update_scroll()
	await _settle()
	_check.call(_trail.body.is_visible_in_tree(), "Restore the direction when the player moves clear")
	_key(KEY_M)
	_check.call(_main.town_guide.visible and not _trail.is_visible_in_tree(), "Get out of the way of the atlas")
	_key(KEY_M)
	await _settle()
	_check.call(_trail.is_visible_in_tree(), "Return from map")
	var save: Dictionary = GameState.to_save_dict()
	var bad_page: Dictionary = DataManager.tutorials.walk.duplicate(true)
	bad_page.trail.heading = "宽".repeat(45)
	_check.call(not LessonBook.valid("walk", bad_page), "Malformed field strips do not overflow")
	_key(KEY_X)
	await _settle()
	_check.call(not _trail.visible and "walk" in GameState.lesson_index().guided and "walk" not in GameState.lesson_index().read, "A dismissal is not a reading")
	_key(KEY_F1)
	_check.call(_main.book_reader_ui.lessons._id == "walk" and "walk" in GameState.lesson_index().read, "Read a dismissed hint in the illustrated book")
	_key(KEY_B)
	await _settle()
	await _visit_attic_clues()
	_main.world_map.load_room("room_raine_living", "from_attic")
	await _settle()
	_check.call(_trail.visible and _trail.lesson_id == "doors", "A new control at the front door")
	_pointer_button(MOUSE_BUTTON_LEFT, _trail.get_node("Read").get_global_rect().get_center())
	await _settle()
	_check.call(_main.book_reader_ui.lessons.is_visible_in_tree() and _main.book_reader_ui.lessons._id == "doors", "Open the matching diagrams instead of the previous bookmark")
	_key(KEY_B)
	await _settle()
	_check.call(not _trail.visible and "doors" in GameState.lesson_index().read, "A page already read needs no hint")
	_main.world_map.load_room(GameConstants.TOWN_ROOM_ID, "from_house")
	await _settle()
	_check.call(_main.dialogue_box.is_dialogue_active() and not _trail.visible, "No guidance over a town scene")
	_finish_chat()
	await _settle()
	await _meet_friend()
	_check.call(_trail.lesson_id == "run" and _trail.target == Vector2(1378, 624), "Campaign progress points to the east gate")
	_pointer_button(MOUSE_BUTTON_LEFT, _trail.get_node("Fold").get_global_rect().get_center())
	await _settle()
	_check.call(not _trail.visible and "run" in GameState.lesson_index().guided, "Fold the guide by mouse")
	var folded: Dictionary = GameState.to_save_dict()
	_main.world_map.load_room("room_windbell_road", "from_town")
	await _settle()
	_check.call(_trail.visible and _trail.lesson_id == "encounter", "Describe visible enemies before contact")
	_main.world_map.load_room("room_old_windmill_ruin")
	await _settle()
	_check.call(_trail.visible and _trail.lesson_id == "dial" and "encounter" in GameState.lesson_index().guided, "Do not require an optional encounter to continue teaching")
	_main.world_map.load_room("room_windbell_road")
	await _settle()
	_check.call(not _trail.visible, "Do not repeat route hints after departure")
	var leaving: Dictionary = save.duplicate(true)
	leaving.morning = "letter"
	GameState.from_save_dict(leaving)
	_main.world_map.load_room("room_raine_living", "from_attic")
	await _settle()
	_key(KEY_F1)
	_check.call(_main.book_reader_ui.lessons._id == "doors", "Before any bookmark F1 explains the current step")
	_key(KEY_B)
	await _settle()
	var legacy: Dictionary = save.duplicate(true)
	legacy.erase("morning")
	legacy.party_ids = ["raine", "hilda"]
	GameState.from_save_dict(legacy)
	_check.call(GameState.get_follower_id() == "hilda" and not GameState.to_save_dict().has("morning"), "Legacy saves retain their original team and do not start over")
	for bad: Variant in ["", "unknown", 4, [], {}]:
		var broken: Dictionary = save.duplicate(true)
		broken.morning = bad
		_check.call(_main.save_system.write_slot(2, broken) != OK, "Do not write invalid morning progress")
		GameState.from_save_dict(broken)
		_check.call(GameState.get_follower_id() == "hilda" and not GameState.to_save_dict().has("morning"), "Invalid new progress safely falls back to the legacy group")
	var returning: Dictionary = folded.duplicate(true)
	returning.flags.flag_prologue_seal_obtained = true
	returning.current_room_id = "room_windbell_road"
	GameState.from_save_dict(returning)
	_check.call(GameState.field_lesson().is_empty(), "Returning from the guardian should not point back to the ruin")
	GameState.from_save_dict(folded)
	_check.call("run" in GameState.lesson_index().guided and GameState.field_lesson().is_empty(), "Remember dismissals in this save")
	GameState.from_save_dict(save)
	_check.call("walk" not in GameState.lesson_index().guided and not GameState.field_lesson().is_empty(), "Each run keeps its own progress")
	save.tutorials.guided = [null, [], "unknown", "walk"]
	GameState.from_save_dict(save)
	_check.call(GameState.lesson_index().guided == ["walk"], "Normalize old hint ids")
	save.tutorials.erase("guided")
	GameState.from_save_dict(save)
	_check.call(GameState.field_lesson().is_empty() and "walk" not in GameState.lesson_index().read, "Existing saves get quiet tips and keep unread pages")
	save.erase("tutorials")
	GameState.from_save_dict(save)
	_check.call(GameState.field_lesson().is_empty(), "Legacy saves never replay the guided route")
