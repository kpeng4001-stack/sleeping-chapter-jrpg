class_name HudOverlay
extends Control

@onready var room_name_label: Label = $TopBar/RoomPanel/RoomVBox/RoomName
@onready var room_sub_label: Label = $TopBar/RoomPanel/RoomVBox/RoomSubtitle
@onready var stats_label: Label = $TopBar/StatsPanel/StatsHBox/StatsLabel
@onready var journal_btn: Button = $TopBar/StatsPanel/StatsHBox/JournalButton
@onready var skit_btn: Button = $BottomBar/PartyPanel/SkitButton
@onready var prompt_panel: PanelContainer = $PromptPanel
@onready var prompt_label: Label = $PromptPanel/PromptLabel
@onready var toast_vbox: VBoxContainer = $ToastVBox
@onready var party_label: Label = $BottomBar/PartyPanel/PartyLabel

var _room_title: String
var _room_subtitle: String
var _current_target: Dictionary = {}
var _save_tween: Tween
var _pending: Array[Dictionary] = []
var _loot: Dictionary = {}
var _cards: Array[Array] = []
var _toast_tween: Tween


func _ready() -> void:
	$TopBar/StatsPanel/StatsHBox/Wallet/Coin.texture = get_theme_icon(&"gold", &"Reward")
	prompt_panel.visible = false
	$BottomBar/PartyPanel/Settings.pressed.connect(func() -> void: EventBus.audio_menu_requested.emit())
	$BottomBar/PartyPanel/SaveButton.pressed.connect(func() -> void: EventBus.save_menu_requested.emit(false))
	journal_btn.focus_mode = Control.FOCUS_NONE
	skit_btn.focus_mode = Control.FOCUS_NONE
	journal_btn.pressed.connect(func() -> void: EventBus.journal_toggle_requested.emit(-1))
	skit_btn.pressed.connect(_on_skit_button_pressed)

	EventBus.state_changed.connect(_refresh_all)
	EventBus.town_minute_changed.connect(_refresh_clock)
	EventBus.room_loaded.connect(func(_id: String) -> void: _refresh_all())
	EventBus.interaction_target_changed.connect(_on_target_changed)
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.path_action_menu_requested.connect(func(_t: Dictionary) -> void: _refresh_prompt_visibility())
	EventBus.path_action_menu_closed.connect(_refresh_prompt_visibility)
	EventBus.toast_requested.connect(show_toast)
	EventBus.party_leveled.connect(_queue_levels)
	EventBus.item_received.connect(_receive_item)
	visibility_changed.connect(_toast_visibility)

	_refresh_all()


func _refresh_all() -> void:
	_refresh_room_info()
	_refresh_stats()
	_refresh_party_bar()


func _refresh_room_info() -> void:
	var room: Dictionary = DataManager.get_room(GameState.current_room_id)
	_room_title = String(room.get("name", "苍环大陆"))
	var goal: String = GameState.tracked_goal()
	_room_subtitle = GameState.room_hint() if goal.is_empty() else "◆ " + goal
	_refresh_clock(GameState.day_minute())


func _refresh_clock(minute: int) -> void:
	room_name_label.text = _room_title
	room_sub_label.text = _room_subtitle
	if not DataManager.town.applies(GameState.current_room_id):
		return
	room_name_label.text += "   %s  %s" % [DataManager.town.sky(minute).label, TownSchedule.clock(minute)]
	var keeper: String = DataManager.town.keeper(GameState.current_room_id)
	if not keeper.is_empty() and not GameState.shop_open(keeper):
		room_sub_label.text = "已打烊  ·  营业时间 " + DataManager.town.hours(keeper) + "  ·  南门离开"
	if not _current_target.is_empty() and DataManager.town.speed(_current_target.id) > 0:
		var shift: Dictionary = DataManager.town.period(_current_target.id, minute)
		_on_target_changed(GameState.get_interactable_summary(_current_target.id) if shift.get("room") == GameState.current_room_id else {})


func _refresh_stats() -> void:
	var room: Dictionary = DataManager.get_room(GameState.current_room_id)
	var region_id: String = String(room.get("region", GameConstants.DEFAULT_REGION_ID))
	var region_pct: int = GameState.get_region_progress(region_id)

	stats_label.text = "探索 %d%%  ·  藏书 %d/%d" % [
		region_pct,
		GameState.unlocked_books.size(),
		DataManager.books.size(),
	]
	$TopBar/StatsPanel/StatsHBox/Wallet/Gold.text = "%d G" % GameState.gold

	var unwatched: Array[String] = GameState.get_unwatched_skits()
	skit_btn.visible = not unwatched.is_empty()
	if not unwatched.is_empty():
		skit_btn.text = "[H] 剧场(%d)" % unwatched.size()


func _refresh_party_bar() -> void:
	var leader: Dictionary = DataManager.get_character(GameState.get_leader_id())
	var stats: Dictionary = GameState.progression(leader.id).stats
	var leader_name: String = String(leader.get("name", "莱恩"))
	var lv: int = int(stats.get("level", 1))
	var hp: int = int(stats.get("max_hp", 100))
	var sp: int = int(stats.get("max_sp", 30))
	var current: Dictionary = GameState.vitals.get(GameState.get_leader_id(), {})
	party_label.text = "%s  Lv.%d      HP  %d/%d      SP  %d/%d" % [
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

		prompt_label.text = "[Z] 调查：%s%s" % [obj_name, pa_hint]
	_refresh_prompt_visibility()


func _on_dialogue_started() -> void:
	$BottomBar.hide()
	$TopBar.hide()
	_refresh_prompt_visibility()


func _on_dialogue_finished(_metadata: Dictionary) -> void:
	$BottomBar.show()
	$TopBar.show()
	_refresh_prompt_visibility()


func _refresh_prompt_visibility() -> void:
	prompt_panel.visible = (not _current_target.is_empty()) and GameState.can_player_move()


func _receive_item(id: String, quantity: int) -> void:
	if _pending.is_empty() and _loot.is_empty():
		_flush_toast.call_deferred()
	_loot[id] = _loot.get(id, 0) + quantity


func show_toast(message: String, accent_type: String = GameConstants.TOAST_INFO) -> void:
	if _pending.is_empty() and _loot.is_empty():
		_flush_toast.call_deferred()
	var icon: Texture2D = get_theme_icon(accent_type, &"Reward") if has_theme_icon(accent_type, &"Reward") else null
	_pending.append({"text": message, "icon": icon})


func _flush_toast() -> void:
	for id: String in _loot:
		var icon: Texture2D = get_theme_icon(id, &"Item") if has_theme_icon(id, &"Item") else null
		var caption: String = "收入行囊    %s  ×%d" % [DataManager.get_item(id).get("name", id), _loot[id]]
		_pending.append({"text": caption, "icon": icon})
	_loot.clear()
	for start: int in range(0, _pending.size(), 3):
		_cards.append(_pending.slice(start, start + 3))
	_pending.clear()
	_toast_visibility()


func _toast_visibility() -> void:
	if not is_visible_in_tree():
		if _toast_tween and _toast_tween.is_valid():
			_toast_tween.pause()
	elif _toast_tween and _toast_tween.is_valid():
		_toast_tween.play()
	elif not _cards.is_empty():
		_show_card(_cards.pop_front())


func _queue_levels(changes: Array[Dictionary]) -> void:
	for start: int in range(0, changes.size(), 2):
		_cards.append([{"growth": changes.slice(start, start + 2)}])
	_toast_visibility.call_deferred()


func _show_card(entries: Array) -> void:
	if entries[0].has("growth"):
		var card := LevelCelebration.new()
		toast_vbox.add_child(card)
		_toast_tween = card.play(entries[0].growth)
		_toast_tween.finished.connect(_card_finished)
		return
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ToastPanel"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size.x = 464
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(stack)
	toast_vbox.add_child(panel)
	var motion: Tween = panel.create_tween()
	_toast_tween = motion
	motion.set_parallel()
	motion.tween_property(panel, "modulate:a", 1.0, 0.16).from(0.0)
	for entry: Dictionary in entries:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 9)
		stack.add_child(row)
		if entry.icon:
			var icon := TextureRect.new()
			icon.texture = entry.icon
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.custom_minimum_size = Vector2(38, 38)
			row.add_child(icon)
			icon.pivot_offset = Vector2(19, 19)
			motion.tween_property(icon, "scale", Vector2.ONE, 0.24).from(Vector2.ONE * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var label := Label.new()
		label.theme_type_variation = &"AccentLabel"
		label.text = entry.text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(label)
		if label.get_minimum_size().x > 415:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size.x = 415
	motion.chain().tween_interval(2.2 + 0.5 * (entries.size() - 1))
	motion.chain().tween_property(panel, "modulate:a", 0.0, 0.26)
	motion.chain().tween_callback(panel.queue_free)
	motion.finished.connect(_card_finished)


func _card_finished() -> void:
	_toast_tween = null
	_toast_visibility.call_deferred()


func clear_notifications() -> void:
	_pending.clear()
	_loot.clear()
	_cards.clear()
	if _toast_tween:
		_toast_tween.kill()
		_toast_tween = null
	for child: Node in toast_vbox.get_children():
		toast_vbox.remove_child(child)
		child.queue_free()


func show_autosave() -> void:
	if _save_tween != null:
		_save_tween.kill()
	$Autosave.show()
	$Autosave.modulate.a = 1.0
	_save_tween = create_tween()
	_save_tween.tween_interval(1.4)
	_save_tween.tween_property($Autosave, "modulate:a", 0.0, 0.35)
	_save_tween.tween_callback($Autosave.hide)
