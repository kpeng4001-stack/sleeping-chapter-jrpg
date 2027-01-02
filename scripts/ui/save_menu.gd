class_name SaveMenu
extends Control

signal back_to_title

const CARD_SCENE: PackedScene = preload("res://scenes/ui/save_card.tscn")
const LOCKET: Material = preload("res://assets/themes/atlas_locket.tres")

@onready var _hint: Label = $Board/Hint
@onready var _action: Button = $Board/Action
@onready var _confirm: ColorRect = $Confirm

var _commands := MenuCommands.new(GameConstants.UIMode.SAVE_MENU)
var loading: bool = false
var startup: bool = false
var selected: int = 0
var busy: bool = false
var _entries: Array[Dictionary] = []
var _cards: Array[Button] = []
var _from_title: bool = false
var _prompt: GameConstants.SavePrompt = GameConstants.SavePrompt.NONE
var _yes: bool = false


func _ready() -> void:
	_commands.bind_button($Board/New, _new_prompt)
	_commands.bind_button($Board/Home, _title_prompt)
	_commands.bind_button($Board/Settings, func() -> void: EventBus.audio_menu_requested.emit())
	for i: int in range(GameConstants.MANUAL_SLOTS + 1):
		var card: Button = CARD_SCENE.instantiate() as Button
		$Board/Cards.add_child(card)
		_cards.append(card)
		_commands.bind_button(card, _select.bind(i))
	_commands.bind_button($Board/Save, _switch.bind(false))
	_commands.bind_button($Board/Load, _switch.bind(true))
	_commands.bind_button($Board/Close, _cancel)
	_commands.bind_button(_action, _activate)
	_commands.bind_button($Confirm/Box/No, _cancel)
	_commands.bind_button($Confirm/Box/Yes, _accept)
	EventBus.input_device_changed.connect(_refresh_prompts.unbind(1))
	_refresh_prompts()


func _refresh_prompts() -> void:
	var gp: bool = GameState.gamepad_mode
	var cancel_key: String = InputPrompts.key(GameConstants.ACTION_CANCEL, gp)
	$Board/Settings.text = "设置  " + InputPrompts.key(GameConstants.ACTION_AUDIO_MENU, gp)
	$Board/Close.text = ("回到标题  " if startup else "返回  ") + cancel_key
	if visible and not _entries.is_empty():
		_select(selected)


func open(entries: Array[Dictionary], load_mode: bool, on_start: bool = false) -> void:
	_from_title = false
	for panel: Control in [$Map, $Wash, $Title, $Board]:
		panel.show()
	startup = on_start
	busy = false
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	_dismiss_prompt()
	show()
	$Board/Heading.visible = startup
	$Board/New.visible = startup
	$Board/Home.visible = not startup
	$Title.text = "继续旅程" if startup else "旅途存档"
	$Board/Save.visible = not startup
	$Board/Load.visible = not startup
	_refresh_prompts()
	_entries = entries
	_render_cards()
	_switch(load_mode)


func confirm_new(entries: Array[Dictionary]) -> void:
	open(entries, true, true)
	_from_title = true
	for panel: Control in [$Map, $Wash, $Title, $Board]:
		panel.hide()
	_new_prompt()


func _title_prompt() -> void:
	if not visible or startup or busy or _confirm.visible or GameState.ui_mode != GameConstants.UIMode.SAVE_MENU:
		return
	_ask(GameConstants.SavePrompt.RETURN_TITLE, "回到标题画面？", "未保存的进度将会丢失。", "回到标题")


func leaving_journey() -> bool:
	return visible and not startup and busy and _confirm.visible and _prompt == GameConstants.SavePrompt.RETURN_TITLE


func _new_prompt() -> void:
	if not visible or not startup or busy or _confirm.visible:
		return
	var protected: bool = SaveRecord.write_protected(_entries[GameConstants.AUTO_SLOT])
	var note: String = "目前无法自动保存，请用手动存档。" if protected else "下次自动保存将更新自动存档。"
	_ask(GameConstants.SavePrompt.NEW_GAME, "开始新的旅程？", note, "开始新旅程")


func _render_cards() -> void:
	for i: int in range(_cards.size()):
		var card: Button = _cards[i]
		var entry: Dictionary = _entries[i]
		var auto: bool = i == GameConstants.AUTO_SLOT
		(card.get_node("Slot") as Label).text = _slot_title(i)
		var kind: Label = card.get_node("Kind") as Label
		kind.text = "自动更新" if auto else "手动存档"
		if entry.get("recovered", false):
			kind.text = "可用备份"
		elif entry.get("legacy_directory", false):
			kind.text = "旧目录"
		var faces: HBoxContainer = card.get_node("Faces") as HBoxContainer
		for child: Node in faces.get_children():
			faces.remove_child(child)
			child.queue_free()
		var room: Label = card.get_node("Summary/Room") as Label
		var stats: Label = card.get_node("Summary/Stats") as Label
		var date: Label = card.get_node("Summary/Date") as Label
		stats.text = ""
		date.text = ""
		match entry.status:
			GameConstants.SlotStatus.EMPTY:
				room.text = "尚无记录"
				if auto:
					stats.text = "换地图、打完一场战斗或推进关键剧情时自动保存"
			GameConstants.SlotStatus.DAMAGED:
				room.text = "存档损坏"
				stats.text = "未找到可读取的备份"
			GameConstants.SlotStatus.UNREADABLE:
				room.text = "无法访问存档文件"
				stats.text = "请检查文件权限"
			GameConstants.SlotStatus.FUTURE:
				room.text = "存档来自更新版本"
				stats.text = "请用较新版本的游戏打开"
			GameConstants.SlotStatus.READY:
				_show_record(entry, room, stats, date, faces)
		stats.visible = not stats.text.is_empty()
		date.visible = not date.text.is_empty()
		room.theme_type_variation = &"MutedLabel" if entry.status == GameConstants.SlotStatus.EMPTY else &"AccentLabel"


func _slot_title(slot: int) -> String:
	return "自动存档" if slot == GameConstants.AUTO_SLOT else "存档 %02d" % slot


func _show_record(entry: Dictionary, room: Label, stats: Label, date: Label, faces: HBoxContainer) -> void:
	var data: Dictionary = entry.data
	var area: Dictionary = DataManager.get_room(data.current_room_id)
	room.text = area.get("name", "原地点已移除，读档后回到起点")
	var party: Array[String] = SaveRecord.party(data, DataManager.characters, DataManager.get_initial_party_ids())
	for id: String in party:
		var hero: Dictionary = DataManager.get_character(id)
		var face: TextureRect = TextureRect.new()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.material = LOCKET
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		face.texture = DataManager.load_texture(hero.portrait)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(78, 78)
		faces.add_child(face)
		if faces.get_child_count() >= 2:
			break
	var region: String = area.get("region", GameConstants.DEFAULT_REGION_ID)
	var progress: int = clampi(int(data.region_progress.get(region, 0)), 0, 100)
	var leader: Dictionary = DataManager.get_character(party[0])
	var growth: Dictionary = HeroGrowth.progress(leader, DataManager.battle_rules.growth, SaveRecord.experience(data), data.flags)
	stats.text = "%s  Lv.%d   ·   %d G   ·   探索 %d%%" % [leader.name, growth.stats.level, data.gold, progress]
	var seconds: int = SaveRecord.played_seconds(data)
	date.text = "%s    ·    游玩 %02d:%02d:%02d" % [_date(data), seconds / 3600, seconds / 60 % 60, seconds % 60]


func _date(data: Dictionary) -> String:
	if SaveRecord.integer(data.get("schema_version")) < GameConstants.POSITION_SAVE_VERSION:
		return "旧版存档"
	var stamp: Variant = data.get("saved_at")
	if not stamp is String or stamp.length() != 19 or "\n" in stamp or "\r" in stamp:
		return "日期不详"
	return stamp


func _switch(load_mode: bool) -> void:
	if busy or _confirm.visible or (startup and not load_mode):
		return
	loading = load_mode
	$Board/Save.theme_type_variation = &"" if loading else &"OrderChosen"
	$Board/Load.theme_type_variation = &"OrderChosen" if loading else &""
	_cards[GameConstants.AUTO_SLOT].disabled = not loading
	var first: int = 0 if loading else 1
	for i: int in range(first, _entries.size()):
		var wanted: GameConstants.SlotStatus = GameConstants.SlotStatus.READY if loading else GameConstants.SlotStatus.EMPTY
		if _entries[i].status == wanted:
			first = i
			break
	_select(first)


func _select(slot: int) -> void:
	if busy or _confirm.visible:
		return
	_commands.invalidate()
	AtlasMotion.focus(_cards[selected], _cards[slot])
	selected = slot
	for i: int in range(_cards.size()):
		_cards[i].get_node("Stamp").visible = i == slot
		_cards[i].theme_type_variation = &"SaveCardSelected" if i == slot else &"SaveCardNormal"
	var entry: Dictionary = _entries[selected]
	var ok_key: String = InputPrompts.key(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)
	if loading:
		_action.disabled = entry.status != GameConstants.SlotStatus.READY
		_action.text = ("继续旅程  " if startup else "读取存档  ") + ok_key
	else:
		_action.disabled = slot == GameConstants.AUTO_SLOT or SaveRecord.write_protected(entry)
		_action.text = ("保存旅程  " if entry.status == GameConstants.SlotStatus.EMPTY else "覆盖存档  ") + ok_key
	if _action.disabled:
		_action.text = "无法读取" if loading else "无法写入"
	_hint.text = _selection_hint(entry)


func _selection_hint(entry: Dictionary) -> String:
	if entry.get("protected_backup", false):
		return "备份受保护，当前存档只能读取。" if loading else "备份版本过高或无法访问，请另选存档。"
	match entry.status:
		GameConstants.SlotStatus.EMPTY:
			if loading:
				return "空存档"
		GameConstants.SlotStatus.FUTURE:
			return "这份存档来自更新的版本。请先更新游戏。"
		GameConstants.SlotStatus.UNREADABLE:
			return "无法访问这份存档，请检查文件权限。"
		GameConstants.SlotStatus.DAMAGED:
			return "存档损坏，未找到可读取的备份。" if loading else "存档已损坏。确认后会用当前进度覆盖它。"
	if entry.get("recovered", false):
		return "原存档无法读取，目前显示的是上一份备份。"
	if entry.get("legacy_directory", false):
		return "存档来自旧目录。再次保存时会保留原文件。"
	if GameState.gamepad_mode:
		return "↑↓ 选槽  ·  A 读取  ·  B 返回" if startup else "↑↓ 选槽  ·  ←→ 存/读  ·  A 确认  ·  B 返回"
	return "↑↓ 选槽  ·  Z 读取  ·  N 新旅程  ·  X 返回" if startup else "↑↓ 选槽  ·  ←→ 存/读  ·  Z 确认  ·  T 标题  ·  X 返回"


func _activate() -> void:
	if busy or _confirm.visible or _action.disabled:
		return
	if loading:
		if startup:
			_request_slot()
		else:
			_ask(GameConstants.SavePrompt.LOAD, "读取%s？" % _slot_title(selected), "读档后，本次还没保存的进度会丢失。", "读取存档")
	elif _entries[selected].status != GameConstants.SlotStatus.EMPTY:
		var note: String = "保存后，上面这条记录会被当前进度替换。"
		if _entries[selected].get("recovered", false):
			note = "当前显示的是备份。将用本次旅程更新主文件。"
		elif _entries[selected].get("legacy_directory", false):
			note = "将在新目录保存当前旅程，旧目录的原文件会保留。"
		_ask(GameConstants.SavePrompt.OVERWRITE, "覆盖%s？" % _slot_title(selected), note, "确认覆盖")
	else:
		_request_slot()


func _ask(kind: GameConstants.SavePrompt, title: String, note: String, action: String) -> void:
	_prompt = kind
	_confirm.show()
	$Confirm/Box/Title.text = title
	$Confirm/Box/Note.text = note
	$Confirm/Box/Yes.text = action
	var record: Label = $Confirm/Box/Record
	if kind == GameConstants.SavePrompt.RETURN_TITLE:
		record.text = "当前位置　·　" + DataManager.get_room(GameState.current_room_id).name
	elif kind == GameConstants.SavePrompt.NEW_GAME:
		record.text = "手动存档会保留。"
	else:
		var entry: Dictionary = _entries[selected]
		record.text = _cards[selected].get_node("Summary/Room").text
		if entry.status == GameConstants.SlotStatus.READY:
			record.text += "    ·    " + _date(entry.data)
			if entry.get("recovered", false):
				record.text += "    ·    备份"
	_choose(false)


func _choose(yes: bool) -> void:
	_commands.invalidate()
	_yes = yes
	$Confirm/Box/No.theme_type_variation = &"" if yes else &"OrderChosen"
	$Confirm/Box/Yes.theme_type_variation = &"OrderChosen" if yes else &""


func _dismiss_prompt() -> void:
	_commands.invalidate()
	_prompt = GameConstants.SavePrompt.NONE
	_confirm.hide()


func _accept() -> void:
	if busy or not visible or not _confirm.visible or GameState.ui_mode != GameConstants.UIMode.SAVE_MENU:
		return
	if _prompt == GameConstants.SavePrompt.RETURN_TITLE:
		busy = true
		back_to_title.emit()
		return
	var kind: GameConstants.SavePrompt = _prompt
	_dismiss_prompt()
	match kind:
		GameConstants.SavePrompt.OVERWRITE, GameConstants.SavePrompt.LOAD:
			_request_slot()
		GameConstants.SavePrompt.NEW_GAME:
			close()
			EventBus.new_journey_requested.emit()


func _request_slot() -> void:
	if busy or not visible or GameState.ui_mode != GameConstants.UIMode.SAVE_MENU or _confirm.visible or _action.disabled:
		return
	busy = true
	if loading:
		EventBus.load_slot_requested.emit(selected)
	else:
		EventBus.save_slot_requested.emit(selected)


func verify_selection(slot: int, current: Dictionary) -> bool:
	if slot != selected:
		return false
	if current == _entries[slot]:
		return true
	busy = false
	_entries[slot] = current
	_render_cards()
	_select(slot)
	show_error("存档有变化，请重新选择。当前进度已保留。")
	return false


func show_error(message: String) -> void:
	busy = false
	_hint.text = message


func close() -> void:
	hide()
	busy = false
	_dismiss_prompt()
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)


func _cancel() -> void:
	if busy:
		return
	if _confirm.visible and not _from_title:
		_dismiss_prompt()
	elif startup:
		close()
		back_to_title.emit()
	else:
		close()


func handle_input(event: InputEvent) -> void:
	if busy:
		return
	var left: bool = event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT)
	var right: bool = event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT)
	var accept: bool = event.is_action_pressed(GameConstants.ACTION_INTERACT)
	if event.is_action_pressed(GameConstants.ACTION_CANCEL):
		_cancel()
	elif not startup and not _confirm.visible and event.is_action_pressed(GameConstants.ACTION_RETURN_TITLE):
		_title_prompt()
	elif startup and not _confirm.visible and event.is_action_pressed(GameConstants.ACTION_NEW_GAME):
		_new_prompt()
	elif _confirm.visible:
		if left or right:
			_choose(right)
		elif accept:
			if _yes:
				_accept()
			else:
				_cancel()
	elif accept:
		_activate()
	elif left or event.is_action_pressed(GameConstants.ACTION_SAVE_MENU):
		_switch(false)
	elif right or event.is_action_pressed(GameConstants.ACTION_LOAD_MENU):
		_switch(true)
	else:
		var step: int = int(event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN)) - int(event.is_action_pressed(GameConstants.ACTION_MOVE_UP))
		if step != 0:
			var first: int = 0 if loading else 1
			_select(wrapi(selected + step, first, _entries.size()))
			EventBus.sfx_requested.emit("cursor", -7.0)
