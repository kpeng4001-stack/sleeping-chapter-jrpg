class_name AtlasIndex
extends Control

signal page_chosen(page: int)
signal closed

var _motion: Tween
var _selected: int = 0
var _entries: Array[Button] = []


func _ready() -> void:
	$Clock/Wallet/Coin.texture = get_theme_icon(&"gold", &"Reward")
	for child: Node in $Contents.get_children():
		var entry: Button = child as Button
		entry.pressed.connect(_open.bind(_entries.size()))
		entry.gui_input.connect(_hover.bind(_entries.size()))
		_entries.append(entry)
	visibility_changed.connect(_stop_marker)
	$Close.pressed.connect(closed.emit)
	$Lessons.pressed.connect(page_chosen.emit.bind(GameConstants.LESSON_PAGE))
	$Audio.pressed.connect(func() -> void: EventBus.audio_menu_requested.emit())
	$Save.pressed.connect(func() -> void: EventBus.save_menu_requested.emit(false))


func _stop_marker() -> void:
	if _motion:
		_motion.kill()
		_motion = null


func _open(index: int) -> void:
	_selected = index
	page_chosen.emit(_entries[index].get_meta("page"))


func _hover(event: InputEvent, index: int) -> void:
	if index != _selected and event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_select(index)


func _select(index: int) -> void:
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
	if event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_select(_selected - 1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_select(_selected + 1)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
		_open(_selected)


func refresh() -> void:
	var lessons: Dictionary = GameState.lesson_index()
	$Lessons.visible = not lessons.entries.is_empty()
	$Lessons.text = "◆ 教学  F1" if lessons.read.size() < lessons.entries.size() else "旅途教学  F1"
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
