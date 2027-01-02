class_name HudOverlay
extends Control

signal target_action_requested(action: String, target_id: String)
signal guide_requested()

@onready var trail: TrailGuide = $TrailGuide
@onready var room_name_label: Label = $TopBar/RoomPanel/RoomVBox/RoomName
@onready var room_sub_label: Label = $TopBar/RoomPanel/RoomVBox/RoomSubtitle
@onready var stats_label: Label = $TopBar/StatsPanel/StatsHBox/StatsLabel
@onready var journal_btn: Button = $TopBar/StatsPanel/StatsHBox/JournalButton
@onready var skit_btn: Button = $BottomBar/PartyPanel/SkitButton
@onready var prompt_panel: PanelContainer = $PromptPanel
@onready var _inspect: Button = $PromptPanel/Actions/Inspect
@onready var _split: Label = $PromptPanel/Actions/Split
@onready var _path: Button = $PromptPanel/Actions/Path
@onready var _leader_face: TextureRect = $BottomBar/PartyPanel/LeaderFace
@onready var _health: ProgressBar = $BottomBar/PartyPanel/Health/Meter
@onready var _spirit: ProgressBar = $BottomBar/PartyPanel/Spirit/Meter
@onready var _companion_divider: ColorRect = $BottomBar/PartyPanel/CompanionDivider
@onready var _companion_face: TextureRect = $BottomBar/PartyPanel/CompanionFace
@onready var _companion_bars: VBoxContainer = $BottomBar/PartyPanel/CompanionBars
@onready var _companion_name: Label = $BottomBar/PartyPanel/CompanionBars/Name
@onready var _companion_health: ProgressBar = $BottomBar/PartyPanel/CompanionBars/Health
@onready var _companion_spirit: ProgressBar = $BottomBar/PartyPanel/CompanionBars/Spirit
@onready var _extra_companions: Array[Dictionary] = [
	{
		"face": $BottomBar/PartyPanel/Companion2Face,
		"bars": $BottomBar/PartyPanel/Companion2Bars,
		"name": $BottomBar/PartyPanel/Companion2Bars/Name,
		"health": $BottomBar/PartyPanel/Companion2Bars/Health,
		"spirit": $BottomBar/PartyPanel/Companion2Bars/Spirit,
	},
	{
		"face": $BottomBar/PartyPanel/Companion3Face,
		"bars": $BottomBar/PartyPanel/Companion3Bars,
		"name": $BottomBar/PartyPanel/Companion3Bars/Name,
		"health": $BottomBar/PartyPanel/Companion3Bars/Health,
		"spirit": $BottomBar/PartyPanel/Companion3Bars/Spirit,
	},
]
@onready var toast_vbox: VBoxContainer = $ToastVBox
@onready var party_label: Label = $BottomBar/PartyPanel/PartyLabel

var _has_patrols: bool
var _room_title: String
var _room_subtitle: String
var _current_target: Dictionary = {}
var _pressed_target: String
var _save_tween: Tween
var _pending: Array[Dictionary] = []
var _loot: Dictionary = {}
var _cards: Array[Array] = []
var _toast_tween: Tween


func _ready() -> void:
	if DataManager.town == null:
		return
	$TopBar/StatsPanel/StatsHBox/Wallet/Coin.texture = get_theme_icon(&"gold", &"Reward")
	prompt_panel.visible = false
	$BottomBar/PartyPanel/Settings.pressed.connect(func() -> void: EventBus.audio_menu_requested.emit())
	$BottomBar/PartyPanel/SaveButton.pressed.connect(func() -> void: EventBus.save_menu_requested.emit(false))
	$BottomBar/PartyPanel/LoadButton.pressed.connect(func() -> void: EventBus.save_menu_requested.emit(true))
	$BottomBar/PartyPanel/Guide.pressed.connect(guide_requested.emit)
	_inspect.gui_input.connect(_remember_target)
	_path.gui_input.connect(_remember_target)
	_inspect.pressed.connect(_request_target_action.bind(GameConstants.ACTION_INTERACT))
	_path.pressed.connect(_request_target_action.bind(GameConstants.ACTION_PATH_ACTION))
	journal_btn.pressed.connect(func() -> void: EventBus.journal_toggle_requested.emit(-1))
	skit_btn.pressed.connect(_on_skit_button_pressed)

	EventBus.state_changed.connect(_refresh_all)
	EventBus.town_minute_changed.connect(_refresh_clock)
	EventBus.interaction_target_changed.connect(_on_target_changed)
	EventBus.dialogue_started.connect(_on_dialogue_started.unbind(1))
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.path_action_menu_closed.connect(_refresh_prompt_visibility)
	EventBus.toast_requested.connect(show_toast)
	EventBus.party_leveled.connect(_queue_levels)
	EventBus.item_received.connect(_receive_item)
	EventBus.input_device_changed.connect(_refresh_prompts.unbind(1))
	visibility_changed.connect(_on_visibility_changed)

	_refresh_prompts()
	_refresh_all()


func _announce_lessons() -> void:
	if not is_visible_in_tree() or not $TopBar.visible or not GameState.can_player_move():
		trail.hide()
		return
	var lesson: Dictionary = GameState.field_lesson() if GameState.tracked_goal().is_empty() else {}
	var covered: bool = _toast_tween != null or not _cards.is_empty() or not _pending.is_empty() or not _loot.is_empty()
	trail.present(lesson, _current_target.get("id", ""), covered)
	var first: String = GameState.next_lesson_notice()
	if not covered and not first.is_empty() and lesson.is_empty():
		show_toast("手账新页　%s　 F1" % DataManager.tutorials[first].title)


func _refresh_all() -> void:
	_announce_lessons.call_deferred()
	_refresh_room_info()
	_refresh_stats()
	_refresh_party_bar()


func _refresh_room_info() -> void:
	var room: Dictionary = DataManager.rooms.get(GameState.current_room_id, {})
	_has_patrols = false
	for spawn: Dictionary in room.get("encounters", []):
		if spawn.has("patrol"):
			_has_patrols = true
			break
	if _has_patrols:
		room_name_label.add_theme_font_size_override("font_size", 19)
	else:
		room_name_label.remove_theme_font_size_override("font_size")
	_room_title = String(room.get("name", "苍环大陆"))
	var goal: String = GameState.tracked_goal()
	_room_subtitle = GameState.room_hint() if goal.is_empty() else "◆ " + goal
	_refresh_clock(GameState.day_minute())


func _refresh_clock(minute: int) -> void:
	var bonuses: PackedStringArray = []
	var timers: PackedStringArray = []
	for stat: String in GameConstants.MEAL_STATS:
		var remaining: int = GameState.meal_minutes(stat)
		if remaining > 0:
			bonuses.append(PartyPanel.bonus_text(stat, GameState.meal_bonus(stat)))
			timers.append("剩 " + PartyPanel.duration_text(remaining))
	$MealBonuses.visible = not bonuses.is_empty()
	$MealBonuses/Row/Effects.text = "\n".join(bonuses)
	$MealBonuses/Row/Timer.text = "\n".join(timers)
	$MealBonuses.reset_size()
	room_name_label.text = _room_title
	room_sub_label.text = _room_subtitle
	room_sub_label.theme_type_variation = &"AccentLabel" if _room_subtitle.begins_with("◆") else &"MutedLabel"
	var phase: String = DataManager.town.sky(minute).label
	if _has_patrols:
		phase += " · 敌强" if DataManager.town.time_of_day(minute) == "night" else " · 敌弱"
	room_name_label.text += "  ·  %s  %s" % [phase, TownSchedule.clock(minute)]
	var keeper: String = DataManager.town.keeper(GameState.current_room_id)
	if not keeper.is_empty() and not GameState.shop_open(keeper):
		room_sub_label.theme_type_variation = &"WarningLabel"
		room_sub_label.text = "已打烊　" + DataManager.town.hours(keeper) + " 营业　南门回镇"
	if not _current_target.is_empty() and DataManager.town.speed(_current_target.id) > 0:
		var shift: Dictionary = DataManager.town.period(_current_target.id, minute)
		_on_target_changed(GameState.get_interactable_summary(_current_target.id) if shift.get("room") == GameState.current_room_id else {})


func _refresh_stats() -> void:
	var room: Dictionary = DataManager.rooms.get(GameState.current_room_id, {})
	var region_id: String = String(room.get("region", GameConstants.DEFAULT_REGION_ID))
	var region_pct: int = GameState.get_region_progress(region_id)

	stats_label.text = "探索 %d%%" % region_pct
	$TopBar/StatsPanel/StatsHBox/Wallet/Gold.text = "%d G" % GameState.gold

	skit_btn.visible = not GameState.get_unwatched_skits().is_empty()


func _refresh_party_bar() -> void:
	var leader: Dictionary = DataManager.characters.get(GameState.get_leader_id(), {})
	var stats: Dictionary = GameState.progression(leader.id).stats
	var leader_name: String = String(leader.get("name", "莱恩"))
	var lv: int = int(stats.get("level", 1))
	var hp: int = int(stats.get("max_hp", 100))
	var sp: int = int(stats.get("max_sp", 30))
	var current: Dictionary = GameState.vitals.get(GameState.get_leader_id(), {})
	_leader_face.texture = DataManager.get_portrait_texture(String(leader.get("portrait", "")))
	party_label.text = "%s  Lv.%d" % [leader_name, lv]
	_health.max_value = hp
	_health.value = current.get("hp", hp)
	_spirit.max_value = sp
	_spirit.value = current.get("sp", sp)
	var critical: bool = _health.value * 4 <= hp
	_health.theme_type_variation = &"CriticalBar" if critical else &"HealthBar"
	$BottomBar/PartyPanel/Health/Value.theme_type_variation = &"WarningLabel" if critical else &"HealthValue"
	$BottomBar/PartyPanel/Spirit/Value.theme_type_variation = &"WarningLabel" if _spirit.value * 4 <= sp else &"SpiritValue"
	var hp_text: String = "HP %d/%d" if GameState.party_ids.size() >= 3 else "HP   %d / %d"
	var sp_text: String = "SP %d/%d" if GameState.party_ids.size() >= 3 else "SP   %d / %d"
	$BottomBar/PartyPanel/Health/Value.text = hp_text % [_health.value, hp]
	$BottomBar/PartyPanel/Spirit/Value.text = sp_text % [_spirit.value, sp]
	_sync_party_bar_density(GameState.party_ids.size() >= 3)
	_refresh_companion()


func _sync_party_bar_density(dense: bool) -> void:
	var strip: HBoxContainer = $BottomBar/PartyPanel as HBoxContainer
	strip.add_theme_constant_override("separation", 2 if dense else 4)
	_leader_face.custom_minimum_size = Vector2(36, 36) if dense else Vector2(44, 44)
	party_label.custom_minimum_size = Vector2(66, 0) if dense else Vector2(78, 0)
	party_label.add_theme_font_size_override("font_size", 15 if dense else 18)
	($BottomBar/PartyPanel/Health as Control).custom_minimum_size = Vector2(82, 0) if dense else Vector2(110, 0)
	($BottomBar/PartyPanel/Spirit as Control).custom_minimum_size = Vector2(78, 0) if dense else Vector2(106, 0)
	($BottomBar/PartyPanel/Health/Value as Label).add_theme_font_size_override("font_size", 14 if dense else 17)
	($BottomBar/PartyPanel/Spirit/Value as Label).add_theme_font_size_override("font_size", 14 if dense else 17)
	_companion_face.custom_minimum_size = Vector2(28, 28) if dense else Vector2(36, 36)
	_companion_bars.custom_minimum_size = Vector2(62, 0) if dense else Vector2(78, 0)
	_companion_name.add_theme_font_size_override("font_size", 12 if dense else 13)
	for slot: Dictionary in _extra_companions:
		(slot.face as Control).custom_minimum_size = Vector2(28, 28) if dense else Vector2(34, 34)
		(slot.bars as Control).custom_minimum_size = Vector2(56, 0) if dense else Vector2(64, 0)
	for btn_name: String in ["Settings", "SaveButton", "LoadButton"]:
		var btn: Button = strip.get_node(btn_name) as Button
		btn.custom_minimum_size = Vector2(75, 42) if dense else Vector2(78, 42)
		btn.add_theme_font_size_override("font_size", 15 if dense else 17)
	skit_btn.add_theme_font_size_override("font_size", 15 if dense else 17)
	(strip.get_node("Guide") as Button).add_theme_font_size_override("font_size", 15 if dense else 17)


func _refresh_companion() -> void:
	var partner_id: String = GameState.get_follower_id()
	var present: bool = not partner_id.is_empty() and DataManager.characters.has(partner_id)
	_companion_divider.visible = present
	_fill_companion_badge(partner_id, _companion_face, _companion_bars, _companion_name, _companion_health, _companion_spirit)
	var extras: Array[String] = GameState.get_follower_ids()
	for i: int in _extra_companions.size():
		var slot: Dictionary = _extra_companions[i]
		var extra_id: String = extras[i + 1] if i + 1 < extras.size() else ""
		_fill_companion_badge(extra_id, slot.face as TextureRect, slot.bars as VBoxContainer, slot.name as Label, slot.health as ProgressBar, slot.spirit as ProgressBar)


func _fill_companion_badge(partner_id: String, face: TextureRect, bars: VBoxContainer, name_label: Label, health_bar: ProgressBar, spirit_bar: ProgressBar) -> void:
	var present: bool = not partner_id.is_empty() and DataManager.characters.has(partner_id)
	face.visible = present
	bars.visible = present
	if not present:
		return
	var partner: Dictionary = DataManager.characters[partner_id]
	var pstats: Dictionary = GameState.progression(partner_id).stats
	var plv: int = int(pstats.get("level", 1))
	var max_hp: int = int(pstats.get("max_hp", 100))
	var max_sp: int = int(pstats.get("max_sp", 30))
	var vitals: Dictionary = GameState.vitals.get(partner_id, {})
	var cur_hp: int = int(vitals.get("hp", max_hp))
	var cur_sp: int = int(vitals.get("sp", max_sp))
	face.texture = DataManager.get_portrait_texture(String(partner.get("portrait", "")))
	var fmt: String = "%s·%d" if GameState.party_ids.size() >= 3 else "%s  Lv.%d"
	name_label.text = fmt % [String(partner.get("name", "")), plv]
	health_bar.max_value = max_hp
	health_bar.value = cur_hp
	spirit_bar.max_value = maxi(1, max_sp)
	spirit_bar.value = cur_sp
	var low_hp: bool = cur_hp * 4 <= max_hp
	health_bar.theme_type_variation = &"CriticalBar" if low_hp else &"HealthBar"
	name_label.theme_type_variation = &"WarningLabel" if low_hp else &"AccentLabel"
	var tip: String = "%s Lv.%d  ·  HP %d/%d  ·  SP %d/%d" % [String(partner.get("name", "")), plv, cur_hp, max_hp, cur_sp, max_sp]
	face.tooltip_text = tip
	bars.tooltip_text = tip


func _on_skit_button_pressed() -> void:
	var unwatched: Array[String] = GameState.get_unwatched_skits()
	if not unwatched.is_empty():
		EventBus.skit_play_requested.emit(unwatched[0])


func _refresh_prompts() -> void:
	var gp: bool = GameState.gamepad_mode
	journal_btn.text = "菜单  " + InputPrompts.key(GameConstants.ACTION_OPEN_JOURNAL, gp)
	skit_btn.text = ("剧场 " + InputPrompts.key(GameConstants.ACTION_OPEN_SKIT, true)) if gp else (InputPrompts.bracket(GameConstants.ACTION_OPEN_SKIT, false) + " 剧场")
	$BottomBar/PartyPanel/Guide.text = ("地图 " if gp else "地图  ") + InputPrompts.key(GameConstants.ACTION_TOWN_GUIDE, gp)
	$BottomBar/PartyPanel/Settings.text = "设置 " + InputPrompts.key(GameConstants.ACTION_AUDIO_MENU, gp)
	$TrailGuide/Fold.text = "收起 " + InputPrompts.key(GameConstants.ACTION_CANCEL, gp)
	if not _current_target.is_empty():
		_update_target_buttons(_current_target)


func _update_target_buttons(target_info: Dictionary) -> void:
	var gp: bool = GameState.gamepad_mode
	var id: String = target_info.id
	var verb: String = "交谈" if DataManager.npcs.has(id) or target_info.get("person", false) else "调查"
	if DataManager.interactables.get(id, {}).has("wind_dial"):
		verb = "转动"
	_inspect.text = "%s %s   %s" % [InputPrompts.bracket(GameConstants.ACTION_INTERACT, gp), verb, target_info.display_name]
	var actions: Array = target_info.path_action_names
	_path.visible = not actions.is_empty()
	_split.visible = _path.visible
	_path.text = InputPrompts.bracket(GameConstants.ACTION_PATH_ACTION, gp) + " " + " · ".join(actions)


func _on_target_changed(target_info: Dictionary) -> void:
	if _current_target.get("id") != target_info.get("id"):
		_pressed_target = ""
	_current_target = target_info
	trail.update_target(target_info.get("id", ""))
	if not target_info.is_empty():
		_update_target_buttons(target_info)
	_refresh_prompt_visibility()


func _remember_target(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	_pressed_target = _current_target.get("id", "")


func _request_target_action(action: String) -> void:
	if not _pressed_target.is_empty() and prompt_panel.is_visible_in_tree():
		target_action_requested.emit(action, _pressed_target)
	_pressed_target = ""


func _on_dialogue_started() -> void:
	trail.hide()
	$BottomBar.hide()
	$TopBar.hide()
	_clear_autosave()
	_toast_visibility()
	_refresh_prompt_visibility()


func _on_dialogue_finished(_metadata: Dictionary) -> void:
	$BottomBar.show()
	$TopBar.show()
	_toast_visibility()
	_announce_lessons.call_deferred()
	_refresh_prompt_visibility()


func _refresh_prompt_visibility() -> void:
	prompt_panel.visible = not _current_target.is_empty() and GameState.can_player_move()
	if not prompt_panel.visible:
		_pressed_target = ""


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
		var caption: String = "放进行囊　%s  ×%d" % [DataManager.get_item(id).get("name", id), _loot[id]]
		_pending.append({"text": caption, "icon": icon})
	_loot.clear()
	for start: int in range(0, _pending.size(), 3):
		_cards.append(_pending.slice(start, start + 3))
	_pending.clear()
	_toast_visibility()


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_announce_lessons.call_deferred()
	if not is_visible_in_tree():
		_pressed_target = ""
	_toast_visibility()


func _toast_visibility() -> void:
	if not is_node_ready():
		return
	toast_vbox.visible = $TopBar.visible
	if not is_visible_in_tree() or not toast_vbox.visible:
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
	_announce_lessons.call_deferred()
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
	_announce_lessons.call_deferred()


func clear_notifications() -> void:
	_clear_autosave()
	_pending.clear()
	_loot.clear()
	_cards.clear()
	if _toast_tween:
		_toast_tween.kill()
		_toast_tween = null
	for child: Node in toast_vbox.get_children():
		toast_vbox.remove_child(child)
		child.queue_free()


func _clear_autosave() -> void:
	if _save_tween != null:
		_save_tween.kill()
		_save_tween = null
	$Autosave.hide()


func show_autosave() -> void:
	_clear_autosave()
	$Autosave.show()
	$Autosave.modulate.a = 1.0
	_save_tween = create_tween()
	_save_tween.tween_interval(1.4)
	_save_tween.tween_property($Autosave, "modulate:a", 0.0, 0.35)
	_save_tween.tween_callback($Autosave.hide)
