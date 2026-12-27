class_name BookReaderUI
extends Control

@onready var _heading: Label = $CenterContainer/ModalPanel/MainVBox/HeaderHBox/TitleLabel
@onready var _journal_title: String = _heading.text
@onready var close_btn: Button = $CenterContainer/ModalPanel/MainVBox/HeaderHBox/CloseButton
@onready var tab_books_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabBooks
@onready var tab_codex_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabCodex
@onready var tab_items_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabItems
@onready var tab_skits_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabSkits
@onready var journey_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabJourney
@onready var list_vbox: VBoxContainer = $CenterContainer/ModalPanel/MainVBox/BodyHBox/ListPanel/ListScroll/ListVBox

@onready var book_spread: VBoxContainer = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread
@onready var _leaf: BookLeaf = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/Leaf
@onready var _tabs: HBoxContainer = $CenterContainer/ModalPanel/MainVBox/TabHBox
@onready var book_title_label: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/BookTitle
@onready var book_meta_label: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/BookMeta
@onready var left_page_body: RichTextLabel = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/LeftPage/LeftVBox/LeftBody
@onready var left_page_foot: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/LeftPage/LeftVBox/LeftFootnote
@onready var right_page_body: RichTextLabel = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/RightPage/RightVBox/RightBody
@onready var right_page_foot: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/RightPage/RightVBox/RightFootnote
@onready var prev_page_btn: Button = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PageBar/PrevPageButton
@onready var page_label: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PageBar/PageLabel
@onready var next_page_btn: Button = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PageBar/NextPageButton

@onready var generic_detail: VBoxContainer = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail
@onready var detail_title: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail/DetailTitle
@onready var detail_meta: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail/DetailMeta
@onready var detail_body: RichTextLabel = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail/DetailBody
@onready var action_btn: Button = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail/ActionButton

@onready var party_panel: PartyPanel = $CenterContainer/ModalPanel/MainVBox/Party
@onready var gear_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabGear
@onready var study_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabStudy

@onready var _status: HeroStatus = $HeroStatus
@onready var bestiary: Bestiary = $Bestiary
@onready var atlas: AtlasIndex = $Atlas

@onready var tasks_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabTasks

var _selected_task: String = ""
var _row: int = -1
var _is_open: bool = false
var _active_tab: int = 0
var _selected_book_id: String = ""
var _current_spread_idx: int = 0
var _selected_skit_id: String = ""
var _selected_item_id: String = ""


func _ready() -> void:
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/Wallet/Coin.texture = get_theme_icon(&"gold", &"Reward")
	visible = false
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/AudioButton.pressed.connect(func() -> void: EventBus.audio_menu_requested.emit())
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/SaveButton.pressed.connect(func() -> void: EventBus.save_menu_requested.emit(false))
	_status.closed.connect(_switch_tab.bind(-1))
	bestiary.closed.connect(_switch_tab.bind(-1))
	atlas.page_chosen.connect(_switch_tab)
	atlas.closed.connect(close_journal)
	close_btn.pressed.connect(_switch_tab.bind(-1))
	tasks_btn.pressed.connect(_switch_tab.bind(GameConstants.QUEST_TAB))
	journey_btn.pressed.connect(_switch_tab.bind(6))
	gear_btn.pressed.connect(_switch_tab.bind(4))
	study_btn.pressed.connect(_switch_tab.bind(5))
	tab_books_btn.pressed.connect(func() -> void: _switch_tab(0))
	tab_codex_btn.pressed.connect(func() -> void: _switch_tab(1))
	tab_items_btn.pressed.connect(func() -> void: _switch_tab(2))
	tab_skits_btn.pressed.connect(func() -> void: _switch_tab(3))
	prev_page_btn.pressed.connect(_on_prev_spread)
	next_page_btn.pressed.connect(_on_next_spread)
	action_btn.pressed.connect(_on_detail_action)

	EventBus.journal_toggle_requested.connect(toggle_journal)
	EventBus.state_changed.connect(_on_state_changed)


func is_journal_open() -> bool:
	return _is_open


func toggle_journal(default_tab: int = -1) -> void:
	if _is_open:
		close_journal()
	elif GameState.can_player_move():
		open_journal(default_tab)


func open_journal(tab_idx: int = -1) -> void:
	_is_open = true
	visible = true
	GameState.set_ui_mode(GameConstants.UIMode.JOURNAL)
	_active_tab = tab_idx
	var board: bool = GameState.at_commission_board()
	_tabs.visible = not board
	_heading.text = "麦穗镇委托 · 第 %d 日" % (GameState.commission_day() + 1) if board else _journal_title
	close_btn.text = "离开 [X]" if board else "目录 [X]"
	_selected_task = ""
	_switch_tab(tab_idx)


func close_journal() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)


func _on_state_changed() -> void:
	if _is_open:
		_render_current_tab()


func _switch_tab(tab_idx: int) -> void:
	if GameState.at_commission_board() and tab_idx != GameConstants.QUEST_TAB:
		if tab_idx == -1:
			close_journal()
		return
	var previous: int = _active_tab
	_active_tab = tab_idx
	tab_books_btn.text = "风物书架 (%d/%d)" % [GameState.unlocked_books.size(), DataManager.books.size()]
	tab_codex_btn.text = "见闻录 (%d/%d)" % [GameState.unlocked_codex.size(), DataManager.codex_entries.size()]
	tab_skits_btn.text = "营火剧场 (%d/%d)" % [GameState.unlocked_skits.size(), DataManager.skits.size()]

	tasks_btn.theme_type_variation = &"SelectedButton" if tab_idx == GameConstants.QUEST_TAB else &""
	journey_btn.theme_type_variation = &"SelectedButton" if tab_idx == 6 else &""
	tab_books_btn.theme_type_variation = &"SelectedButton" if tab_idx == 0 else &""
	tab_codex_btn.theme_type_variation = &"SelectedButton" if tab_idx == 1 else &""
	tab_items_btn.theme_type_variation = &"SelectedButton" if tab_idx == 2 else &""
	tab_skits_btn.theme_type_variation = &"SelectedButton" if tab_idx == 3 else &""
	_render_current_tab()
	if previous != tab_idx and tab_idx >= 0 and not bestiary.visible and not _status.visible:
		AtlasMotion.on(_tabs).bookmark(-1 if previous in [GameConstants.BESTIARY_PAGE, GameConstants.STATUS_PAGE] else previous, tab_idx)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_CANCEL):
		if party_panel.is_visible_in_tree() and party_panel.back():
			return
		if atlas.visible:
			close_journal()
		else:
			_switch_tab(-1)
	elif event.is_action_pressed(GameConstants.ACTION_PATH_ACTION):
		var reverse: bool = event is InputEventKey and event.shift_pressed
		var step: int = -1 if reverse else 1
		var start: int = _active_tab
		if atlas.visible or bestiary.visible or _status.visible:
			start = 0 if reverse else -1
		_switch_tab(posmod(start + step, _tabs.get_child_count()))
	elif _status.visible:
		_status.handle_input(event)
	elif bestiary.visible:
		bestiary.handle_input(event)
	elif atlas.visible:
		atlas.handle_input(event)
	elif _active_tab in [4, 5]:
		party_panel.handle_input(event)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_move_row(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_move_row(1)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT) and action_btn.visible:
		_on_detail_action()
	elif _active_tab == 0 and event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) and not prev_page_btn.disabled:
		_on_prev_spread()
	elif _active_tab == 0 and event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT) and not next_page_btn.disabled:
		_on_next_spread()


func _move_row(delta: int) -> void:
	var count: int = list_vbox.get_child_count()
	for i: int in count:
		var candidate: Button = list_vbox.get_child(posmod(_row + (i + 1) * delta, count)) as Button
		if not candidate.disabled:
			candidate.pressed.emit()
			return


func _highlight(id: String) -> void:
	for node: Node in list_vbox.get_children():
		var button: Button = node as Button
		var selected: bool = button.get_meta("id") == id
		button.theme_type_variation = &"IconChosen" if selected else &"GearEntry"
		if selected:
			if _row >= 0:
				AtlasMotion.focus(list_vbox.get_child(_row) as Button, button)
			_row = button.get_index()
			_scroll_to.call_deferred()


func _scroll_to() -> void:
	if list_vbox.is_visible_in_tree() and _row >= 0 and _row < list_vbox.get_child_count():
		(list_vbox.get_parent() as ScrollContainer).ensure_control_visible(list_vbox.get_child(_row))


func _clear_list() -> void:
	_row = -1
	for child: Node in list_vbox.get_children():
		list_vbox.remove_child(child)
		child.queue_free()


func _render_current_tab() -> void:
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/Wallet/Gold.text = "%d G" % GameState.gold
	_clear_list()
	atlas.visible = _active_tab == -1
	bestiary.visible = _active_tab == GameConstants.BESTIARY_PAGE
	_status.visible = _active_tab == GameConstants.STATUS_PAGE
	$CenterContainer.visible = not atlas.visible and not bestiary.visible and not _status.visible
	if _status.visible:
		_status.refresh()
		return
	if bestiary.visible:
		bestiary.refresh()
		return
	if atlas.visible:
		atlas.refresh()
		return
	action_btn.visible = false
	gear_btn.theme_type_variation = &"SelectedButton" if _active_tab == 4 else &""
	study_btn.theme_type_variation = &"SelectedButton" if _active_tab == 5 else &""
	$CenterContainer/ModalPanel/MainVBox/BodyHBox.visible = _active_tab not in [4, 5]
	party_panel.visible = _active_tab in [4, 5]
	if party_panel.visible:
		party_panel.render(_active_tab == 5)
		return
	book_spread.visible = _active_tab == 0
	list_vbox.custom_minimum_size.x = 326 if _active_tab == 2 else 0
	generic_detail.visible = _active_tab != 0
	match _active_tab:
		0:
			_render_books_tab()
		1:
			_render_codex_tab()
		2:
			_render_items_tab()
		3:
			_render_skits_tab()
		6:
			_render_journey()
		GameConstants.QUEST_TAB:
			_render_tasks()


func _render_tasks() -> void:
	var tasks: Dictionary = GameState.quest_log(GameState.at_commission_board())
	if not tasks.has(_selected_task):
		_selected_task = tasks.keys()[0]
		for key: String in tasks:
			if tasks[key].tracked:
				_selected_task = key
	for key: String in tasks:
		var task: Dictionary = tasks[key]
		var mark: String = "✓" if task.done else ("◆" if task.tracked else "◇")
		if task.get("ready", false):
			mark = "！"
		elif task.get("offered", false):
			mark = "＋"
		_add_entry(key, "%s  %s" % [mark, task.title], _show_task.bind(key, task))
	_show_task(_selected_task, tasks[_selected_task])


func _show_task(id: String, task: Dictionary) -> void:
	_selected_task = id
	_highlight(id)
	detail_title.text = task.title
	var status: String = "已完成" if task.done else ("追踪中" if task.tracked else "进行中")
	if task.get("offered", false):
		status = "可接取"
	elif task.get("ready", false):
		status = "待交付" if task.delivery else "可领奖"
		if task.tracked:
			status += " · 追踪中"
	detail_meta.text = "%s    ·    %s    ·    %s" % [task.kind, status, task.progress]
	detail_body.clear()
	if task.has("issuer"):
		var issuer: String = DataManager.get_npc(task.issuer).name
		detail_body.append_text("[b]委托人　%s[/b]\n%s" % [issuer, task.note])
		if task.done:
			detail_body.append_text("\n\n[b]交差后的回信[/b]\n" + task.reply)
		else:
			detail_body.append_text("\n\n[b]下一步[/b]\n" + task.goal)
	else:
		detail_body.append_text("[b]%s[/b]\n%s\n\n%s" % ["记录" if task.done else "下一步", task.goal, task.note])
	if not task.reward.is_empty():
		_show_rewards(task)
	if task.has("offered") and not task.done:
		detail_body.append_text("\n\n接取后不限时。告示牌按 Z，驿站账簿或街上的乔按 Tab。")
	detail_body.scroll_to_line(0)
	action_btn.visible = not task.done
	action_btn.text = "取消追踪" if task.tracked else "追踪任务"
	if task.get("offered", false):
		action_btn.text = "接取委托"
	elif task.get("ready", false) and GameState.at_commission_board():
		action_btn.text = "交付物品并领取报酬" if task.delivery else "领取报酬"


func _show_rewards(task: Dictionary) -> void:
	detail_body.append_text("\n\n[b]任务报酬[/b]")
	var icons: Array = task.get("reward_icons", [])
	var entries: PackedStringArray = task.reward.split("、") if icons.size() > 1 else PackedStringArray([task.reward])
	for i: int in entries.size():
		var key: String = icons[i] if i < icons.size() else ""
		var group: StringName = &"Reward"
		if DataManager.items.has(key):
			group = &"Item"
		elif DataManager.skills.has(key):
			group = &"Technique"
		detail_body.newline()
		if not key.is_empty() and has_theme_icon(key, group):
			detail_body.add_image(get_theme_icon(key, group), 36, 36)
			detail_body.add_text("  ")
		detail_body.add_text(entries[i])


func _render_journey() -> void:
	var journey: Dictionary = GameState.journey_progress()
	_add_entry("goal", "◆  当前目标", _show_goal.bind(journey))
	var papers: Array = journey.papers
	papers.reverse()
	for paper: Dictionary in papers:
		_add_entry(paper.id, paper.title, _show_paper.bind(paper))
	_show_goal(journey)


func _show_goal(journey: Dictionary) -> void:
	_highlight("goal")
	detail_title.text = journey.title
	detail_meta.text = "已走过的里程碑　%d　·　夹页　%d" % [journey.completed.size(), journey.papers.size()]
	var body: String = "[b]下一步[/b]\n%s\n\n[b]这里是%s[/b]\n%s" % [journey.goal, DataManager.get_room(GameState.current_room_id).name, GameState.room_hint()]
	for id: String in journey.completed:
		body += "\n\n◆  " + String(DataManager.journey.milestones[id].title)
	detail_body.text = body


func _show_paper(paper: Dictionary) -> void:
	_highlight(paper.id)
	detail_title.text = paper.title
	detail_meta.text = paper.chapter
	detail_body.text = "%s\n\n[b]页边的字[/b]\n%s" % [paper.note, paper.waiting]


func _add_entry(id: String, caption: String, select: Callable = Callable()) -> Button:
	var btn := Button.new()
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0.0, 46.0)
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.text = caption
	btn.tooltip_text = caption
	btn.set_meta("id", id)
	btn.disabled = not select.is_valid()
	if not btn.disabled:
		btn.pressed.connect(select)
	list_vbox.add_child(btn)
	return btn


func _render_books_tab() -> void:
	var first_unlocked: String = ""
	for bid: String in DataManager.books:
		if bid not in GameState.unlocked_books:
			_add_entry(bid, "—  未收录藏书")
			continue
		var book: Dictionary = DataManager.get_book(bid)
		_add_entry(bid, "◆ " + String(book.get("title", bid)), _show_book_spread.bind(bid, 0))
		if first_unlocked == "":
			first_unlocked = bid

	if first_unlocked != "":
		var target: String = _selected_book_id if _selected_book_id in GameState.unlocked_books else first_unlocked
		_show_book_spread(target, 0)
	else:
		book_title_label.text = "《风物书架》尚为空白"
		book_meta_label.text = "提示：多次调查莱恩阁楼的松木书架，或使用【勘察】搜寻藏书。"
		left_page_body.text = "每一本旅途藏书都保留了双页排版、作者署名、出版社备注与搞笑脚注。"
		left_page_foot.text = ""
		right_page_body.text = "部分典籍里还藏着苍环大陆历史真相与 Boss 弱点提示。"
		right_page_foot.text = ""
		page_label.text = "第 0 / 0 页"
		prev_page_btn.disabled = true
		next_page_btn.disabled = true


func _show_book_spread(book_id: String, spread_idx: int) -> void:
	var previous: int = _row
	_highlight(book_id)
	var book: Dictionary = DataManager.get_book(book_id)
	var pages: Array = book.get("pages", [])
	var max_spread: int = maxi((pages.size() - 1) / 2, 0)
	var next: int = clampi(spread_idx, 0, max_spread)
	var turning: bool = previous >= 0 and (previous != _row or next != _current_spread_idx)
	if turning:
		AtlasMotion.clear(_tabs)
		_leaf.capture(_row < previous if _row != previous else next < _current_spread_idx)
		EventBus.sfx_requested.emit("page_turn", -5.0)
	_selected_book_id = book_id
	_current_spread_idx = next

	book_title_label.text = "《%s》" % String(book.get("title", book_id))
	book_meta_label.text = "作者：%s  |  出版：%s" % [
		String(book.get("author", "佚名")),
		String(book.get("publisher", "未知出版社")),
	]

	var left_idx: int = _current_spread_idx * 2
	var right_idx: int = left_idx + 1
	_fill_page(left_page_body, left_page_foot, pages, left_idx)
	_fill_page(right_page_body, right_page_foot, pages, right_idx)
	if turning:
		_leaf.turn()

	var end_page: int = mini(right_idx + 1, pages.size())
	page_label.text = "第 %d-%d 页 / 共 %d 页" % [left_idx + 1, maxi(end_page, 1), pages.size()]
	prev_page_btn.disabled = _current_spread_idx <= 0
	next_page_btn.disabled = _current_spread_idx >= max_spread


func _fill_page(body_lbl: RichTextLabel, foot_lbl: Label, pages: Array, idx: int) -> void:
	if idx < 0 or idx >= pages.size():
		body_lbl.text = ""
		foot_lbl.text = ""
		return
	var page: Dictionary = pages[idx]
	body_lbl.text = String(page.get("body", ""))
	var footnotes: Array = page.get("footnotes", [])
	if footnotes.is_empty():
		foot_lbl.text = ""
	else:
		var joined: PackedStringArray = PackedStringArray()
		for fn: String in footnotes:
			joined.append(String(fn))
		foot_lbl.text = "【脚注】\n" + "\n".join(joined)


func _on_prev_spread() -> void:
	if not prev_page_btn.disabled:
		_show_book_spread(_selected_book_id, _current_spread_idx - 1)


func _on_next_spread() -> void:
	if not next_page_btn.disabled:
		_show_book_spread(_selected_book_id, _current_spread_idx + 1)


func _render_codex_tab() -> void:
	var first_unlocked: String = ""
	for cid: String in DataManager.codex_entries:
		if cid not in GameState.unlocked_codex:
			_add_entry(cid, "—  未收录条目")
			continue
		var entry: Dictionary = DataManager.get_codex_entry(cid)
		var caption: String = "[%s] %s" % [String(entry.get("category", "见闻")), String(entry.get("title", cid))]
		_add_entry(cid, caption, _show_codex_detail.bind(cid))
		if first_unlocked == "":
			first_unlocked = cid

	if first_unlocked != "":
		_show_codex_detail(first_unlocked)
	else:
		detail_title.text = "《万物见闻录》尚无词条"
		detail_meta.text = "提示：按 Z 调查，或按 Tab 试试【勘察】和【请客】。"
		detail_body.text = "旅途中见过的奇闻、猫、魔物弱点与吐槽批注都会自动整理于此。"


func _show_codex_detail(codex_id: String) -> void:
	_highlight(codex_id)
	var entry: Dictionary = DataManager.get_codex_entry(codex_id)
	detail_title.text = String(entry.get("title", codex_id))
	detail_meta.text = "分类：%s  ·  %s" % [
		String(entry.get("category", "见闻")),
		String(entry.get("subtitle", "")),
	]
	detail_body.text = "%s\n\n【旅团吐槽批注】\n%s" % [
		String(entry.get("description", "")),
		String(entry.get("roast_note", "")),
	]


func _render_items_tab() -> void:
	var first_item: String = ""
	for iid: String in GameState.inventory:
		var qty: int = int(GameState.inventory[iid])
		if qty <= 0:
			continue
		var caption: String = "%s  ×%d" % [PartyPanel.gear_label(iid), qty]
		var btn: Button = _add_entry(iid, caption, _show_item_detail.bind(iid))
		if has_theme_icon(iid, &"Item"):
			btn.icon = get_theme_icon(iid, &"Item")
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 30)
			btn.add_theme_constant_override("h_separation", 10)
			btn.theme_type_variation = &"GearEntry"
			PartyPanel.frame_item(btn, iid)
		if first_item == "":
			first_item = iid

	if first_item != "":
		_show_item_detail(_selected_item_id if GameState.get_item_count(_selected_item_id) > 0 else first_item)
	else:
		detail_title.text = "行囊空空（当前铜币 %d G）" % GameState.gold
		detail_meta.text = "提示：料理能在战斗中回复 HP 或 SP。"
		detail_body.text = "到商店补充料理。使用【请客】前，可在地图指令菜单查看需要的料理。"


func _next_owner(item_id: String) -> String:
	var wearer_id: String = GameState.equipped.get(item_id, "")
	var passive: Dictionary = DataManager.get_item(item_id).passive
	if passive.slot == GameConstants.SLOT_WEAPON:
		for actor: String in GameState.party_ids:
			if wearer_id.is_empty() and DataManager.get_character(actor).weapon_type == passive.weapon_type:
				return actor
		return ""
	var index: int = GameState.party_ids.find(wearer_id) + 1
	return GameState.party_ids[index] if index < GameState.party_ids.size() else ""


func _show_item_detail(item_id: String) -> void:
	_highlight(item_id)
	_selected_item_id = item_id
	var item: Dictionary = GameState.item_info(item_id)
	var qty: int = GameState.get_item_count(item_id)
	detail_title.text = "%s（持有 %d）" % [item.name, qty]
	detail_meta.text = "分类：%s  ·  参考价：%d G" % [
		String(item.get("category", "物品")),
		int(item.get("price", 0)),
	]
	detail_body.clear()
	if item.has("passive"):
		_equipment_notes(item)
	else:
		detail_body.add_text(item.description)
	detail_body.append_text("\n\n[color=#dfc5a1]【物品吐槽】\n")
	detail_body.add_text(item.roast)
	detail_body.pop()
	detail_body.scroll_to_line(0)
	action_btn.visible = item.has("passive")
	if action_btn.visible:
		var wearer_id: String = GameState.equipped.get(item_id, "")
		var next: String = _next_owner(item_id)
		var wearer: String = DataManager.get_character(wearer_id).get("name", "未装备")
		detail_meta.text = "%s   ·   当前佩戴：%s" % [item.category, wearer]
		action_btn.text = "卸下" if next.is_empty() else "装备给%s" % DataManager.get_character(next).name


func _equipment_notes(item: Dictionary) -> void:
	detail_body.add_image(get_theme_icon(item.id, &"Item"), 64, 64)
	if item.has("quality"):
		var tint: String = ["#e9b88a", "#75edd2", "#ffcf62"][item.tier]
		var stat: String = PartyPanel.STATS[item.passive.stat]
		detail_body.append_text("    [color=%s][b]%s[/b][/color]    [font_size=25]%s +%d[/font_size]" % [tint, item.quality, stat, item.passive.value])
		if item.get("craft", ""):
			detail_body.add_text("    " + item.craft)
		if item.enhancement:
			detail_body.add_text("    强化 +%d" % item.enhancement)
	else:
		detail_body.add_text("    " + item.category)
	detail_body.add_text("\n" + item.description)
	var wearer: String = GameState.equipped.get(item.id, "")
	var active: String = ""
	if wearer:
		active = GameState.equipment_preview(wearer, item.id, item.id in GameState.secondary).get("pair", "")
	var hint: String = PartyPanel.pair_hint(item.id, active)
	if hint:
		detail_body.append_text("\n[color=#92d8bc]" + hint + "[/color]")
	if item.has("awakening"):
		detail_body.append_text("\n\n[color=#ffce80][b]EX · %s[/b][/color]" % item.awakening.name)
		detail_body.add_text("\n" + item.awakening.description)
		detail_body.append_text("\n[color=#d5b999]%s[/color]" % item.trial_hint)


func _render_skits_tab() -> void:
	var first_skit: String = ""
	for sid: String in DataManager.skits:
		if sid not in GameState.unlocked_skits:
			_add_entry(sid, "—  未解锁小剧场")
			continue
		var skit: Dictionary = DataManager.get_skit(sid)
		var mark: String = "◆ " if sid not in GameState.watched_skits else "✓ "
		_add_entry(sid, mark + String(skit.get("title", sid)), _show_skit_detail.bind(sid))
		if first_skit == "":
			first_skit = sid

	if first_skit != "":
		_show_skit_detail(first_skit)
	else:
		detail_title.text = "尚未触发营火小剧场"
		detail_meta.text = "提示：去麦穗镇调查腌菜缸和告示牌，即可解锁队友吐槽小剧场！"
		detail_body.text = "解锁后的营火小剧场可按 H 键立刻播放，也可随时在此回看。"


func _show_skit_detail(skit_id: String) -> void:
	_highlight(skit_id)
	_selected_skit_id = skit_id
	var skit: Dictionary = DataManager.get_skit(skit_id)
	detail_title.text = "《%s》" % String(skit.get("title", skit_id))
	var participants: Array = skit.get("participants", [])
	var names: PackedStringArray = PackedStringArray()
	for pid: String in participants:
		var ch: Dictionary = DataManager.get_character(String(pid))
		names.append(String(ch.get("name", pid)))
	detail_meta.text = "登场队友：%s" % "、".join(names)
	detail_body.text = "点击下方按钮立即重温这段旅途营火闲聊。"
	action_btn.text = "▶ 播放营火小剧场"
	action_btn.visible = true


func _on_detail_action() -> void:
	if _active_tab == GameConstants.QUEST_TAB:
		var task: Dictionary = GameState.quest_log(GameState.at_commission_board()).get(_selected_task, {})
		if task.get("offered", false):
			GameState.accept_commission(_selected_task)
		elif task.get("ready", false) and GameState.at_commission_board():
			GameState.claim_commission(_selected_task)
		else:
			GameState.track_quest(_selected_task)
		return
	if _active_tab == 2:
		if GameState.equip(_selected_item_id, _next_owner(_selected_item_id)):
			AtlasMotion.on(detail_meta).play(AtlasMotion.Cue.FOCUS)
		return
	if _selected_skit_id == "":
		return
	var sid: String = _selected_skit_id
	close_journal()
	EventBus.skit_play_requested.emit(sid)
