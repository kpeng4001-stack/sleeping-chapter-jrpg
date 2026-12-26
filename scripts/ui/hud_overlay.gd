class_name HudOverlay
extends Control

@onready var room_name_label: Label = $TopBar/RoomPanel/RoomVBox/RoomName
@onready var room_sub_label: Label = $TopBar/RoomPanel/RoomVBox/RoomSubtitle
@onready var stats_label: Label = $TopBar/StatsPanel/StatsHBox/StatsLabel
@onready var journal_btn: Button = $TopBar/StatsPanel/StatsHBox/JournalButton
@onready var skit_btn: Button = $TopBar/StatsPanel/StatsHBox/SkitButton
@onready var prompt_panel: PanelContainer = $PromptPanel
@onready var prompt_label: Label = $PromptPanel/PromptLabel
@onready var toast_vbox: VBoxContainer = $ToastVBox
@onready var party_label: Label = $BottomBar/PartyPanel/PartyLabel

var _current_target: Dictionary = {}
var _save_tween: Tween


func _ready() -> void:
	prompt_panel.visible = false
	$BottomBar/SaveButton.pressed.connect(func() -> void: EventBus.save_menu_requested.emit(false))
	journal_btn.focus_mode = Control.FOCUS_NONE
	skit_btn.focus_mode = Control.FOCUS_NONE
	journal_btn.pressed.connect(func() -> void: EventBus.journal_toggle_requested.emit(0))
	skit_btn.pressed.connect(_on_skit_button_pressed)

	EventBus.state_changed.connect(_refresh_all)
	EventBus.room_loaded.connect(func(_id: String) -> void: _refresh_all())
	EventBus.interaction_target_changed.connect(_on_target_changed)
	EventBus.dialogue_started.connect(_refresh_prompt_visibility)
	EventBus.dialogue_finished.connect(func(_m: Dictionary) -> void: _refresh_prompt_visibility())
	EventBus.path_action_menu_requested.connect(func(_t: Dictionary) -> void: _refresh_prompt_visibility())
	EventBus.path_action_menu_closed.connect(_refresh_prompt_visibility)
	EventBus.toast_requested.connect(show_toast)

	_refresh_all()


func _refresh_all() -> void:
	_refresh_room_info()
	_refresh_stats()
	_refresh_party_bar()


func _refresh_room_info() -> void:
	var room: Dictionary = DataManager.get_room(GameState.current_room_id)
	room_name_label.text = String(room.get("name", "苍环大陆"))
	room_sub_label.text = String(room.get("subtitle", ""))


func _refresh_stats() -> void:
	var room: Dictionary = DataManager.get_room(GameState.current_room_id)
	var region_id: String = String(room.get("region", GameConstants.DEFAULT_REGION_ID))
	var region_pct: int = GameState.get_region_progress(region_id)

	stats_label.text = "◆ 探索 %d%%   ·   藏书 %d/%d   ·   %d G" % [
		region_pct,
		GameState.unlocked_books.size(),
		DataManager.books.size(),
		GameState.gold,
	]

	var unwatched: Array[String] = GameState.get_unwatched_skits()
	skit_btn.visible = not unwatched.is_empty()
	if not unwatched.is_empty():
		skit_btn.text = "[H] 剧场(%d)" % unwatched.size()


func _refresh_party_bar() -> void:
	var leader: Dictionary = DataManager.get_character(GameState.get_leader_id())
	var stats: Dictionary = leader.get("stats", {})
	var leader_name: String = String(leader.get("name", "莱恩"))
	var lv: int = int(stats.get("level", 1))
	var hp: int = int(stats.get("max_hp", 100))
	var sp: int = int(stats.get("max_sp", 30))
	var current: Dictionary = GameState.vitals.get(GameState.get_leader_id(), {})
	party_label.text = "领队：%s Lv.%d   HP %d/%d   SP %d/%d   |   WASD 移动 · Z 调查 · Tab 地图指令 · B 书架" % [
		leader_name, lv, current.get("hp", hp), hp, current.get("sp", sp), sp
	]


func _on_skit_button_pressed() -> void:
	var unwatched: Array[String] = GameState.get_unwatched_skits()
	if not unwatched.is_empty():
		EventBus.skit_play_requested.emit(unwatched[0])


func _on_target_changed(target_info: Dictionary) -> void:
	_current_target = target_info
	if not target_info.is_empty():
		var obj_name: String = String(target_info.get("display_name", ""))
		var pa_names: Array = target_info.get("path_action_names", [])
		var pa_hint: String = ""
		if not pa_names.is_empty():
			pa_hint = "   |   [Tab] 指令：%s" % "/".join(pa_names)
		else:
			pa_hint = "   |   [Tab] 地图指令"
		prompt_label.text = "[Z] 调查：%s%s" % [obj_name, pa_hint]
	_refresh_prompt_visibility()


func _refresh_prompt_visibility() -> void:
	prompt_panel.visible = (not _current_target.is_empty()) and GameState.can_player_move()


func show_toast(message: String, _accent_type: String = GameConstants.TOAST_INFO) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ToastPanel"
	var lbl := Label.new()
	lbl.theme_type_variation = &"AccentLabel"
	lbl.text = "★ " + message
	panel.add_child(lbl)
	toast_vbox.add_child(panel)

	panel.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	tw.tween_interval(2.4)
	tw.tween_property(panel, "modulate:a", 0.0, 0.35)
	tw.tween_callback(panel.queue_free)


func show_autosave() -> void:
	if _save_tween != null:
		_save_tween.kill()
	$Autosave.show()
	$Autosave.modulate.a = 1.0
	_save_tween = create_tween()
	_save_tween.tween_interval(1.4)
	_save_tween.tween_property($Autosave, "modulate:a", 0.0, 0.35)
	_save_tween.tween_callback($Autosave.hide)
