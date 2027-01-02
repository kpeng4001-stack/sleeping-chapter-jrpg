class_name AtlasIndex
extends Control

signal page_chosen(page: int)
signal closed

var _motion: Tween
var _selected: int = 0
var _entries: Array[Button] = []
var _footer: Array[Button] = []
var _footer_idx: int = -1


func _ready() -> void:
	$Clock/Wallet/Coin.texture = get_theme_icon(&"gold", &"Reward")
	for child: Node in $Contents.get_children():
		var entry: Button = child as Button
		entry.pressed.connect(_open.bind(_entries.size()))
		entry.gui_input.connect(_hover.bind(_entries.size()))
		if int(entry.get_meta("page", -1)) in [3, 5]:
			entry.draw.connect(_draw_entry_badge.bind(entry))
		_entries.append(entry)
	visibility_changed.connect(_stop_marker)
	$Close.pressed.connect(closed.emit)
	$Lessons.pressed.connect(page_chosen.emit.bind(GameConstants.LESSON_PAGE))
	$Audio.pressed.connect(func() -> void: EventBus.audio_menu_requested.emit())
	$Save.pressed.connect(func() -> void: EventBus.save_menu_requested.emit(false))
	_footer = [$Lessons, $Audio, $Save, $Close]
	EventBus.input_device_changed.connect(_refresh_prompts.unbind(1))
	_refresh_prompts()


func _refresh_prompts() -> void:
	var gp: bool = GameState.gamepad_mode
	$Audio.text = "系统设置  " + InputPrompts.key(GameConstants.ACTION_AUDIO_MENU, gp)
	$Close.text = "合上  " + InputPrompts.key(GameConstants.ACTION_OPEN_JOURNAL, gp)
	var ok: String = InputPrompts.key(GameConstants.ACTION_INTERACT, gp)
	var tab_key: String = InputPrompts.key(GameConstants.ACTION_PATH_ACTION, gp)
	var cancel: String = InputPrompts.key(GameConstants.ACTION_CANCEL, gp)
	var close_key: String = InputPrompts.key(GameConstants.ACTION_OPEN_JOURNAL, gp)
	$GuideHint.text = "↑↓ 选栏  %s / → 进入\n← 底栏  %s 切页  %s / %s 关闭" % [ok, tab_key, cancel, close_key]


func _stop_marker() -> void:
	if _motion:
		_motion.kill()
		_motion = null


func _open(index: int) -> void:
	_clear_footer()
	_selected = index
	page_chosen.emit(_entries[index].get_meta("page"))


func _hover(event: InputEvent, index: int) -> void:
	if (index != _selected or _footer_idx >= 0) and event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_clear_footer()
		_select(index)


func _visible_footer() -> Array[Button]:
	var buttons: Array[Button] = []
	for button: Button in _footer:
		if button.visible:
			buttons.append(button)
	return buttons


func _clear_footer() -> void:
	_footer_idx = -1
	for button: Button in _footer:
		button.theme_type_variation = &"ParchmentAction"


func _focus_footer(index: int) -> void:
	var buttons: Array[Button] = _visible_footer()
	if buttons.is_empty():
		return
	_footer_idx = wrapi(index, 0, buttons.size())
	for i: int in buttons.size():
		buttons[i].theme_type_variation = &"OrderChosen" if i == _footer_idx else &"ParchmentAction"
	for entry: Button in _entries:
		entry.theme_type_variation = &"IndexEntry"
	EventBus.sfx_requested.emit("cursor", -10.0)


func _select(index: int) -> void:
	_clear_footer()
	var previous: int = _selected
	_selected = wrapi(index, 0, _entries.size())
	AtlasMotion.focus(_entries[previous], _entries[_selected])
	for i: int in _entries.size():
		_entries[i].theme_type_variation = &"IndexChosen" if i == _selected else &"IndexEntry"
	var y: float = $Contents.position.y + _selected * (_entries[0].custom_minimum_size.y + $Contents.get_theme_constant("separation")) + 4
	_stop_marker()
	if previous != _selected and absi(previous - _selected) == 1:
		_motion = create_tween()
		_motion.tween_property($Marker, "position:y", y, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		$Marker.position.y = y


func handle_input(event: InputEvent) -> void:
	if _footer_idx >= 0:
		if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
			_focus_footer(_footer_idx - 1)
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
			_focus_footer(_footer_idx + 1)
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP) or event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
			_select(_selected)
		elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
			var buttons: Array[Button] = _visible_footer()
			if _footer_idx < buttons.size():
				buttons[_footer_idx].pressed.emit()
		return
	if event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_select(_selected - 1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_select(_selected + 1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
		_focus_footer(0)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
		_open(_selected)


func refresh() -> void:
	var lessons: Dictionary = GameState.lesson_index()
	$Lessons.visible = not lessons.entries.is_empty()
	$Lessons.text = "◆ 教学  F1" if lessons.read.size() < lessons.entries.size() else "旅途教学  F1"
	for entry: Button in _entries:
		if int(entry.get_meta("page", -1)) in [3, 5]:
			entry.queue_redraw()
	_select(_selected)
	var room: Dictionary = DataManager.get_room(GameState.current_room_id)
	$Location.text = room.name
	var goal: String = GameState.tracked_goal()
	$Objective.text = GameState.journey_progress().goal if goal.is_empty() else "◆ " + goal
	$Clock/Time.text = TownSchedule.clock(GameState.day_minute())
	$Clock/Wallet/Gold.text = "%d G" % GameState.gold
	$Clock/Region.text = "探索 %d%%" % GameState.get_region_progress(room.region)
	$Solo.visible = GameState.party_ids.size() == 1
	for i: int in range(2):
		var row: Control = get_node("Hero%d" % i) as Control
		row.visible = i < GameState.party_ids.size()
		if row.visible:
			var actor: String = GameState.party_ids[i]
			var hero: Dictionary = DataManager.get_character(actor)
			var growth: Dictionary = GameState.progression(actor)
			var vitals: Dictionary = GameState.vitals.get(actor, {})
			var stats: Dictionary = growth.stats
			row.get_node("Face").texture = DataManager.get_portrait_texture(hero.portrait)
			row.get_node("Name").text = "%s   Lv.%d" % [hero.name, stats.level]
			row.get_node("Body").text = "HP %d/%d    SP %d/%d" % [vitals.get("hp", stats.max_hp), stats.max_hp, vitals.get("sp", stats.max_sp), stats.max_sp]
			if $Solo.visible:
				var action: Dictionary = DataManager.get_path_action(hero.path_action_id)
				$Solo/Title.text = hero.title
				$Solo/Ability.text = "%s / %s属性　　地图指令 · %s" % [GameConstants.BATTLE_TAGS[hero.weapon_type], GameConstants.BATTLE_TAGS[hero.element], action.name]


func _draw_entry_badge(entry: Button) -> void:
	var page: int = int(entry.get_meta("page", -1))
	var count: int = GameState.unspent_study_points() if page == 5 else GameState.get_unwatched_skits().size()
	if count <= 0:
		return
	var chosen: bool = entry.theme_type_variation == &"IndexChosen"
	var center := Vector2(entry.size.x - 36.0, entry.size.y * 0.5)
	var badge := Rect2(center - Vector2(18.0, 10.0), Vector2(36.0, 20.0))
	entry.draw_rect(badge, Color("ffe28a") if chosen else Color("922e14"))
	entry.draw_rect(badge, Color("4a2011") if chosen else Color("e5b96d"), false, 1.2)
	var label: String = "+%d" % count if page == 5 else "新"
	var font: Font = entry.get_theme_font("font")
	var ink: Color = Color("3a190d") if chosen else Color("fff2cd")
	entry.draw_string(font, Vector2(badge.position.x, badge.position.y + 15.0), label, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 14, ink)
