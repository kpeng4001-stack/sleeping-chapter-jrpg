class_name SaveMenu
extends Control

const CARD_SCENE: PackedScene = preload("res://scenes/ui/save_card.tscn")

@onready var _hint: Label = $Board/Hint
@onready var _action: Button = $Board/Action
@onready var _confirm: ColorRect = $Confirm

var loading: bool = false
var startup: bool = false
var selected: int = 0
var busy: bool = false
var _entries: Array[Dictionary] = []
var _cards: Array[Button] = []
var _prompt: GameConstants.SavePrompt = GameConstants.SavePrompt.NONE
var _yes: bool = false


func _ready() -> void:
	$Board/Settings.pressed.connect(func() -> void: EventBus.audio_menu_requested.emit())
	for i: int in range(GameConstants.MANUAL_SLOTS + 1):
		var card: Button = CARD_SCENE.instantiate() as Button
		$Board/Cards.add_child(card)
		_cards.append(card)
		card.pressed.connect(_select.bind(i))
	$Board/Save.pressed.connect(_switch.bind(false))
	$Board/Load.pressed.connect(_switch.bind(true))
	$Board/Close.pressed.connect(_cancel)
	_action.pressed.connect(_activate)
	$Confirm/Box/No.pressed.connect(_dismiss_prompt)
	$Confirm/Box/Yes.pressed.connect(_accept)


func open(entries: Array[Dictionary], load_mode: bool, on_start: bool = false) -> void:
	startup = on_start
	busy = false
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	_dismiss_prompt()
	show()
	$Board/Title.text = "继续旅程" if startup else "旅途存档"
	$Board/Save.visible = not startup
	$Board/Load.visible = not startup
	$Board/Close.text = "新的旅程 [N]" if startup else "返回 [X]"
	$Board/Help.text = "↑ ↓ 选择      Z 继续旅程      N 新的旅程" if startup else "↑ ↓ 选择      ← → 切换      Z 确认      X 返回"
	_entries = entries
	_render_cards()
	_switch(load_mode)


func _render_cards() -> void:
	for i: int in range(_cards.size()):
		var card: Button = _cards[i]
		var entry: Dictionary = _entries[i]
		var stamp: TextureRect = card.get_node("Stamp")
		stamp.visible = entry.status == GameConstants.SlotStatus.READY
		stamp.modulate = Color("ecba79") if entry.get("recovered", false) else Color.WHITE
		var auto: bool = i == GameConstants.AUTO_SLOT
		(card.get_node("Slot") as Label).text = "自动存档" if auto else "存档 %02d" % i
		(card.get_node("Kind") as Label).text = "切图 / 战后 / 剧情" if auto else "手动存档"
		var faces: HBoxContainer = card.get_node("Faces") as HBoxContainer
		for child: Node in faces.get_children():
			faces.remove_child(child)
			child.queue_free()
		var room: Label = card.get_node("Room") as Label
		var stats: Label = card.get_node("Stats") as Label
		var date: Label = card.get_node("Date") as Label
		stats.text = ""
		date.text = ""
		match entry.status:
			GameConstants.SlotStatus.EMPTY:
				room.text = "尚无记录"
				stats.text = "切图、战后或关键剧情结束后自动保存" if auto else "可在这里记录旅程"
			GameConstants.SlotStatus.DAMAGED:
				room.text = "存档损坏"
				stats.text = "未找到可读取的备份"
			GameConstants.SlotStatus.UNREADABLE:
				room.text = "无法访问存档文件"
			GameConstants.SlotStatus.FUTURE:
				room.text = "存档来自更新版本"
				stats.text = "请用较新版本的游戏打开"
			GameConstants.SlotStatus.READY:
				_show_record(entry, room, stats, date, faces)


func _show_record(entry: Dictionary, room: Label, stats: Label, date: Label, faces: HBoxContainer) -> void:
	var data: Dictionary = entry.data
	var area: Dictionary = DataManager.get_room(data.current_room_id)
	room.text = area.get("name", "原地图已移除，将返回起点")
	var party: Array[Dictionary] = []
	for id: String in data.party_ids:
		var hero: Dictionary = DataManager.get_character(id)
		if not hero.is_empty():
			party.append(hero)
	if party.is_empty():
		party.append(DataManager.get_character(DataManager.get_initial_party_ids()[0]))
	for hero: Dictionary in party:
		var face: TextureRect = TextureRect.new()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.texture = DataManager.load_texture(hero.portrait)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(84, 84)
		faces.add_child(face)
		if faces.get_child_count() >= 2:
			break
	var region: String = area.get("region", GameConstants.DEFAULT_REGION_ID)
	var progress: int = clampi(int(data.region_progress.get(region, 0)), 0, 100)
	var growth: Dictionary = HeroGrowth.progress(party[0], DataManager.battle_rules.growth, int(data.get("party_exp", 0)), data.flags)
	stats.text = "%s  Lv.%d     ·     %d G     ·     探索 %d%%" % [party[0].name, growth.stats.level, data.gold, progress]
	var seconds: int = int(data.get("played_seconds", 0))
	date.text = "%s    ·    游玩 %02d:%02d:%02d" % [data.get("saved_at", "旧版存档"), seconds / 3600, seconds / 60 % 60, seconds % 60]
	if entry.get("recovered", false):
		date.text += "    ·    备份"


func _switch(load_mode: bool) -> void:
	if busy or _confirm.visible or (startup and not load_mode):
		return
	loading = load_mode
	$Board/Save.theme_type_variation = &"" if loading else &"SelectedButton"
	$Board/Load.theme_type_variation = &"SelectedButton" if loading else &""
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
	AtlasMotion.focus(_cards[selected], _cards[slot])
	selected = slot
	for i: int in range(_cards.size()):
		_cards[i].theme_type_variation = &"SelectedButton" if i == slot else &""
	var entry: Dictionary = _entries[selected]
	var can_load: bool = entry.status == GameConstants.SlotStatus.READY
	_action.disabled = not can_load if loading else slot == GameConstants.AUTO_SLOT or entry.status in [
		GameConstants.SlotStatus.FUTURE, GameConstants.SlotStatus.UNREADABLE,
	]
	_action.text = "读取此存档" if loading else "保存到此槽"
	_hint.text = "选择一段旅程继续。" if loading else "请选择手动存档槽。自动存档由游戏更新。"
	if _action.disabled:
		_hint.text = "此槽暂无可读取的记录。" if loading else "此槽无法写入。"
	elif entry.get("recovered", false):
		_hint.text = "主文件不可用，已找到上一份有效备份。"
	elif entry.get("legacy_directory", false):
		_hint.text = "已找到旧目录的存档。下次保存将写入新目录，保留原文件。"
	elif not loading and entry.status != GameConstants.SlotStatus.EMPTY:
		_hint.text = "该槽已有记录，保存前需要确认覆盖。"


func _activate() -> void:
	if busy or _confirm.visible or _action.disabled:
		return
	if loading:
		if startup:
			_request_load()
		else:
			_ask(GameConstants.SavePrompt.LOAD, "读取这份存档？", "当前未保存的进度将丢失。")
	elif _entries[selected].status != GameConstants.SlotStatus.EMPTY:
		_ask(GameConstants.SavePrompt.OVERWRITE, "覆盖存档 %02d？" % selected, "该槽的记录将替换为当前旅程。")
	else:
		EventBus.save_slot_requested.emit(selected)


func _ask(kind: GameConstants.SavePrompt, title: String, note: String) -> void:
	_prompt = kind
	_confirm.show()
	$Confirm/Box/Title.text = title
	$Confirm/Box/Note.text = note
	_choose(false)


func _choose(yes: bool) -> void:
	_yes = yes
	$Confirm/Box/No.theme_type_variation = &"" if yes else &"SelectedButton"
	$Confirm/Box/Yes.theme_type_variation = &"SelectedButton" if yes else &""


func _dismiss_prompt() -> void:
	_prompt = GameConstants.SavePrompt.NONE
	_confirm.hide()


func _accept() -> void:
	var kind: GameConstants.SavePrompt = _prompt
	_dismiss_prompt()
	match kind:
		GameConstants.SavePrompt.OVERWRITE:
			EventBus.save_slot_requested.emit(selected)
		GameConstants.SavePrompt.LOAD:
			_request_load()
		GameConstants.SavePrompt.NEW_GAME:
			close()
			EventBus.new_journey_requested.emit()


func _request_load() -> void:
	busy = true
	EventBus.load_slot_requested.emit(selected)


func verify_selection(slot: int, current: Dictionary) -> bool:
	if slot != selected:
		return false
	if current == _entries[slot]:
		return true
	busy = false
	_entries[slot] = current
	_render_cards()
	_select(slot)
	show_error("存档已发生变化，请核对后重新选择。当前进度已保留。")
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
	if _confirm.visible:
		_dismiss_prompt()
	elif startup:
		_ask(GameConstants.SavePrompt.NEW_GAME, "开始新的旅程？", "手动存档会保留。下次自动保存将更新自动槽。")
	else:
		close()


func handle_input(event: InputEvent) -> void:
	if busy:
		return
	var left: bool = event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT)
	var right: bool = event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT)
	var accept: bool = event.is_action_pressed(GameConstants.ACTION_INTERACT)
	if event.is_action_pressed(GameConstants.ACTION_CANCEL):
		if not startup or _confirm.visible:
			_cancel()
	elif startup and not _confirm.visible and event.is_action_pressed(GameConstants.ACTION_NEW_GAME):
		_cancel()
	elif _confirm.visible:
		if left or right:
			_choose(right)
		elif accept:
			if _yes:
				_accept()
			else:
				_dismiss_prompt()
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
