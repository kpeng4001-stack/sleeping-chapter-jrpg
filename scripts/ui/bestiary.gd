class_name Bestiary
extends Control

signal closed

enum Filter { ALL, KNOWN, MISSING, STUDY }

const FILTERS := ["全部", "已收录", "待发现", "弱点未齐"]
const POSES := ["待机", "蓄势", "攻击", "破防"]

var _habitats: Dictionary = {}
var _records: Dictionary = {}
var _rows: Array[Button] = []
var _index: int = 0
var _selected: String = ""
var _filter: int = Filter.ALL
var _pose: int = 0


func _ready() -> void:
	$Close.pressed.connect(closed.emit)
	$Prev.pressed.connect(_cycle.bind(-1))
	$Next.pressed.connect(_cycle.bind(1))
	$Pose.pressed.connect(_turn)
	for room: Dictionary in DataManager.rooms.values():
		for spawn: Dictionary in room.get("encounters", []):
			var encounter: Dictionary = DataManager.encounters[spawn.id]
			for id: String in encounter.enemies:
				_habitats.get_or_add(id, [])
	for room: Dictionary in DataManager.rooms.values():
		_index_room(room)
	for id: String in _habitats:
		var entry := Button.new()
		entry.custom_minimum_size = Vector2(0, 44)
		entry.clip_text = true
		entry.focus_mode = Control.FOCUS_NONE
		entry.set_meta("id", id)
		entry.pressed.connect(_choose.bind(id))
		$Scroll/Rows.add_child(entry)
		_rows.append(entry)


func _index_room(room: Dictionary) -> void:
	var day: Array = []
	var night: Array = []
	for spawn: Dictionary in room.get("encounters", []):
		var encounter: Dictionary = DataManager.encounters[spawn.id]
		day.append_array(encounter.enemies)
		if not encounter.has("rotation"):
			night.append_array(encounter.enemies)
			continue
		for group: Array in encounter.rotation.day:
			day.append_array(group)
		for group: Array in encounter.rotation.night:
			night.append_array(group)
	for id: String in _habitats:
		if id in day or id in night:
			var period: String = "（夜）" if id not in day else ("（昼）" if id not in night else "")
			_habitats[id].append(room.name + period)


func refresh() -> void:
	var found: int = 0
	var first: String = ""
	for id: String in _habitats:
		var record: Dictionary = GameState.bestiary_entry(id)
		_records[id] = record
		if record.known:
			found += 1
			if first.is_empty():
				first = id
	$Collection.max_value = _rows.size()
	$Collection.value = found
	$Progress.text = "收录   %d / %d" % [found, _rows.size()]
	if not _records.has(_selected) or not _records[_selected].known:
		_selected = first
	if not _populate():
		_filter = Filter.ALL
		_populate()


func _matches(id: String) -> bool:
	var record: Dictionary = _records[id]
	match _filter:
		Filter.KNOWN:
			return record.known
		Filter.MISSING:
			return not record.known
		Filter.STUDY:
			return record.known and record.weaknesses.size() < DataManager.enemies[id].weaknesses.size()
	return true


func _populate() -> bool:
	var first: String = ""
	for row: Button in _rows:
		var id: String = row.get_meta("id")
		row.visible = _matches(id)
		if not row.visible:
			continue
		if first.is_empty():
			first = id
		var foe: Dictionary = DataManager.enemies[id]
		var known: bool = _records[id].known
		var title: String = foe.name if known else "？" + foe.trail_name
		row.text = "%02d   %s" % [row.get_index() + 1, title]
		row.add_theme_font_size_override("font_size", 19 if title.length() >= 7 else 21)
		row.tooltip_text = title
	if first.is_empty():
		return false
	$Filter.text = FILTERS[_filter]
	_choose(_selected if _records.has(_selected) and _matches(_selected) else first)
	return true


func _cycle(step: int) -> void:
	for offset: int in FILTERS.size():
		_filter = posmod(_filter + step, FILTERS.size())
		if _populate():
			break


func _move(step: int) -> void:
	var index: int = _index
	for offset: int in _rows.size():
		index = posmod(index + step, _rows.size())
		if _rows[index].visible:
			_choose(_rows[index].get_meta("id"))
			return


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_move(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_move(1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
		_cycle(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
		_cycle(1)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_turn()


func _choose(id: String) -> void:
	_selected = id
	_pose = 0
	for row: Button in _rows:
		var active: bool = row.get_meta("id") == id
		row.theme_type_variation = &"IndexChosen" if active else &"IndexEntry"
		if active:
			_index = row.get_index()
			$Scroll.ensure_control_visible.call_deferred(row)
	var foe: Dictionary = DataManager.enemies[id]
	var record: Dictionary = _records[id]
	var known: bool = record.known
	$Portrait.texture = DataManager.load_texture(foe.sprite_path)
	$Portrait.modulate = Color.WHITE if known else Color(0.02, 0.01, 0.005, 0.96)
	$Pose.visible = known
	$Pose.text = "待机  [Z]"
	$Name.text = foe.name if known else foe.trail_name
	var places: Array = _habitats[id].duplicate()
	if places.size() > 1:
		for i: int in places.size():
			places[i] = String(places[i]).split(" · ")[-1]
	$Location.text = " / ".join(places)
	$Profile/Weak.clear()
	$Profile/Reward.clear()
	$Profile.visible = known
	$Track.visible = not known
	if not known:
		$Track/Trace.text = foe.trace
		return
	$Profile/Kind.text = "%s　Lv.%d" % [foe.family, foe.level]
	if foe.has("assist"):
		$Profile/Kind.text += "　" + GameConstants.FOE_ASSISTS[foe.assist.type]
	$Profile/Stats.text = "HP  %d      盾  %d      攻  %d      防  %d      速  %d" % [foe.max_hp, foe.max_shield, foe.atk, foe.def, foe.spd]
	var weak: RichTextLabel = $Profile/Weak
	for tag: String in foe.weaknesses:
		var revealed: bool = tag in record.weaknesses
		weak.add_image(get_theme_icon(tag, &"Combat") if revealed else get_theme_icon(&"locked", &"Technique"), 32, 32)
		weak.add_text(" %s   " % (GameConstants.BATTLE_TAGS[tag] if revealed else "？"))
	$Profile/Count.text = "讨伐 %d 只" % record.defeated
	$Profile/Note.text = foe.codex_note
	var reward: RichTextLabel = $Profile/Reward
	if record.defeated > 0:
		reward.add_image(get_theme_icon(&"exp", &"Reward"), 34, 34)
		reward.add_text(" %d EXP    " % foe.exp_reward)
		reward.add_image(get_theme_icon(&"gold", &"Reward"), 34, 34)
		reward.add_text(" %d G" % foe.gold_reward)
	else:
		reward.add_text("尚未讨伐")
	_show_moves(foe)
	_show_drops(foe, record.defeated > 0)


func _show_moves(foe: Dictionary) -> void:
	var moves: RichTextLabel = $Profile/Moves
	moves.clear()
	for id: String in foe.skills:
		var skill: Dictionary = DataManager.skills[id]
		moves.add_image(get_theme_icon(id, &"Technique"), 38, 38)
		var target: String = "全体" if skill.target == "all_allies" else "单体"
		var element: String = GameConstants.BATTLE_TAGS.get(skill.element, "")
		moves.add_text(" %s  %s%s×%d   " % [skill.name, element, target, skill.hits])


func _show_drops(foe: Dictionary, defeated: bool) -> void:
	var drops: RichTextLabel = $Profile/Drops
	drops.clear()
	if not defeated:
		drops.add_text("首次讨伐后记录掉落")
		return
	for drop: Dictionary in foe.drops:
		drops.add_image(get_theme_icon(drop.id, &"Item"), 38, 38)
		drops.add_text(" %s  %s   " % [DataManager.items[drop.id].name, String.num(drop.chance * 100.0, 1).trim_suffix(".0") + "%"])


func _turn() -> void:
	if not $Pose.visible:
		return
	_pose = (_pose + 1) % POSES.size()
	if _pose == 0:
		$Portrait.texture = DataManager.load_texture(DataManager.enemies[_selected].sprite_path)
	else:
		var cell := AtlasTexture.new()
		cell.atlas = DataManager.load_texture(GameConstants.FOE_POSES_PATH % _selected)
		var side: int = cell.atlas.get_height()
		cell.region = Rect2((_pose - 1) * side, 0, side, side)
		$Portrait.texture = cell
	$Pose.text = "%s  [Z]" % POSES[_pose]
