extends "res://tests/integration/replay.gd"

var _book: BookReaderUI
var _battle: BattleUI
var _sound: SfxPlayer
var _out: String = OS.get_environment("UI_OUT")


func _ready() -> void:
	var names: PackedStringArray = OS.get_cmdline_user_args()
	var party: Array[String] = ["miye", "eve"]
	if names.size() == 2 and names[0] != names[1] and DataManager.characters.has(names[0]) and DataManager.characters.has(names[1]):
		party.assign(names)
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_flag("flag_prologue_seal_obtained")
	var save: Dictionary = GameState.to_save_dict()
	save.party_ids = party
	save.party_exp = 3600
	save.inventory = {"herb_broth": 2, "sage_tea": 2}
	GameState.from_save_dict(save)
	for id: String in party:
		var profile: Dictionary = DataManager.get_character(id)
		if profile.has("advanced"):
			continue
		var ranks: Dictionary = {profile.study_skill: 1}
		for talent: String in profile.talents:
			ranks[talent] = 2
		if not GameState.set_study(id, ranks, profile.talents.keys()):
			get_tree().quit(1)
			return
	if not _out:
		_sound = SfxPlayer.new()
		add_child(_sound)
		_sound.configure(DataManager.audio, GameState.current_room_id, _files.root.path_join("audio.cfg"))
	_book = preload("res://scenes/ui/book_reader_ui.tscn").instantiate()
	_battle = preload("res://scenes/battle/battle_scene.tscn").instantiate()
	for panel: Control in [_book, _battle]:
		panel.theme = preload("res://assets/themes/jrpg_theme.tres")
		add_child(panel)
	_battle.hide()
	for button: String in ["SaveButton", "AudioButton"]:
		_book.get_node("CenterContainer/ModalPanel/MainVBox/HeaderHBox/" + button).hide()
	EventBus.battle_finished.connect(_done)
	_book.open_journal(5)
	if _out and DisplayServer.get_name() != "headless":
		await _record()
	else:
		await _book.visibility_changed
		await get_tree().process_frame
		_start()


func _start() -> void:
	GameState.set_ui_mode(GameConstants.UIMode.BATTLE)
	var encounter: String = "canyon_kiln"
	EventBus.battle_music_changed.emit(encounter)
	_battle.open(BattleEngine.new(GameState.get_battle_setup(encounter), 43))


func _record() -> void:
	for i: int in 2:
		_book.party_panel._choose(i)
		_book.party_panel._select(1)
		await _shot(GameState.party_ids[i])
	_book.close_journal()
	_start()
	while _battle.menu == GameConstants.BattleMenu.RESOLVING:
		await get_tree().process_frame
	_battle._click(1)
	await _shot(GameState.party_ids[0] + "_battle")
	await _finish_replay(_sound)


func _shot(id: String) -> void:
	for i: int in 24:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if get_viewport().get_texture().get_image().save_png(_out.path_join(id + ".png")) != OK:
		get_tree().quit(1)
	await get_tree().process_frame


func _done(_result: BattleEngine) -> void:
	await _finish_replay(_sound)


func _unhandled_input(event: InputEvent) -> void:
	if _book.is_journal_open():
		_book.handle_input(event)
	elif _battle.battle != null:
		_battle.handle_input(event)
