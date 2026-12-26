class_name BookReaderUI
extends Control

@onready var close_btn: Button = $CenterContainer/ModalPanel/MainVBox/HeaderHBox/CloseButton
@onready var tab_books_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabBooks
@onready var tab_codex_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabCodex
@onready var tab_items_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabItems
@onready var tab_skits_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabHBox/TabSkits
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

@onready var atlas: AtlasIndex = $Atlas

var _row: int = -1
var _is_open: bool = false
var _active_tab: int = 0
var _selected_book_id: String = ""
var _current_spread_idx: int = 0
var _selected_skit_id: String = ""
var _selected_item_id: String = ""


func _ready() -> void:
	visible = false
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/AudioButton.pressed.connect(func() -> void: EventBus.audio_menu_requested.emit())
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/SaveButton.pressed.connect(func() -> void: EventBus.save_menu_requested.emit(false))
	atlas.page_chosen.connect(_switch_tab)
	atlas.closed.connect(close_journal)
	close_btn.pressed.connect(_switch_tab.bind(-1))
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
	var previous: int = _active_tab
	_active_tab = tab_idx
	tab_books_btn.text = "风物书架 (%d/%d)" % [GameState.unlocked_books.size(), DataManager.books.size()]
	tab_codex_btn.text = "见闻录 (%d/%d)" % [GameState.unlocked_codex.size(), DataManager.codex_entries.size()]
	tab_items_btn.text = "行囊 · %dG" % GameState.gold
	tab_skits_btn.text = "营火剧场 (%d/%d)" % [GameState.unlocked_skits.size(), DataManager.skits.size()]

	tab_books_btn.theme_type_variation = &"SelectedButton" if tab_idx == 0 else &""
	tab_codex_btn.theme_type_variation = &"SelectedButton" if tab_idx == 1 else &""
	tab_items_btn.theme_type_variation = &"SelectedButton" if tab_idx == 2 else &""
	tab_skits_btn.theme_type_variation = &"SelectedButton" if tab_idx == 3 else &""
	_render_current_tab()
	if previous != tab_idx and tab_idx >= 0:
		AtlasMotion.on(_tabs).bookmark(previous, tab_idx)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_CANCEL):
		if party_panel.visible and not atlas.visible and party_panel.back():
			return
		if atlas.visible:
			close_journal()
		else:
			_switch_tab(-1)
	elif event.is_action_pressed(GameConstants.ACTION_PATH_ACTION):
		var reverse: bool = event is InputEventKey and event.shift_pressed
		var step: int = -1 if reverse else 1
		var start: int = 0 if reverse and atlas.visible else _active_tab
		_switch_tab(posmod(start + step, 6))
	elif atlas.visible:
		atlas.handle_input(event)
	elif _active_tab >= 4:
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
	_clear_list()
	atlas.visible = _active_tab == -1
	$CenterContainer.visible = not atlas.visible
	if atlas.visible:
		atlas.refresh()
		return
	action_btn.visible = false
	gear_btn.theme_type_variation = &"SelectedButton" if _active_tab == 4 else &""
	study_btn.theme_type_variation = &"SelectedButton" if _active_tab == 5 else &""
	$CenterContainer/ModalPanel/MainVBox/BodyHBox.visible = _active_tab < 4
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/Guide.text = "Tab 换页    ↑↓ 选择    " + ("← → 翻书" if _active_tab == 0 else "Z 确认")
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/Guide.visible = _active_tab < 4
	party_panel.visible = _active_tab >= 4
	if party_panel.visible:
		party_panel.render(_active_tab == 5)
		return
	match _active_tab:
		0:
			book_spread.visible = true
			generic_detail.visible = false
			_render_books_tab()
		1:
			book_spread.visible = false
			generic_detail.visible = true
			_render_codex_tab()
		2:
			book_spread.visible = false
			generic_detail.visible = true
			_render_items_tab()
		3:
			book_spread.visible = false
			generic_detail.visible = true
			_render_skits_tab()


func _render_books_tab() -> void:
	var first_unlocked: String = ""
	for book_id: String in DataManager.books.keys():
		var bid: String = String(book_id)
		var book: Dictionary = DataManager.get_book(bid)
		var unlocked: bool = bid in GameState.unlocked_books
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0.0, 46.0)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if unlocked:
			btn.text = "◆ " + String(book.get("title", bid))
			btn.pressed.connect(func() -> void: _show_book_spread(bid, 0))
			if first_unlocked == "":
				first_unlocked = bid
		else:
			btn.text = "—  未收录藏书"
			btn.disabled = true
		btn.set_meta("id", bid)
		btn.tooltip_text = btn.text
		list_vbox.add_child(btn)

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
	for codex_id: String in DataManager.codex_entries.keys():
		var cid: String = String(codex_id)
		var entry: Dictionary = DataManager.get_codex_entry(cid)
		var unlocked: bool = cid in GameState.unlocked_codex
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0.0, 46.0)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if unlocked:
			btn.text = "[%s] %s" % [String(entry.get("category", "见闻")), String(entry.get("title", cid))]
			btn.pressed.connect(func() -> void: _show_codex_detail(cid))
			if first_unlocked == "":
				first_unlocked = cid
		else:
			btn.text = "—  未收录条目"
			btn.disabled = true
		btn.set_meta("id", cid)
		btn.tooltip_text = btn.text
		list_vbox.add_child(btn)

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
	for item_id: String in GameState.inventory.keys():
		var iid: String = String(item_id)
		var qty: int = int(GameState.inventory[iid])
		if qty <= 0:
			continue
		var item: Dictionary = DataManager.get_item(iid)
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0.0, 46.0)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if has_theme_icon(iid, &"Gear"):
			btn.icon = get_theme_icon(iid, &"Gear")
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 30)
		btn.text = "%s  ×%d" % [String(item.get("name", iid)), qty]
		btn.pressed.connect(func() -> void: _show_item_detail(iid))
		btn.set_meta("id", iid)
		btn.tooltip_text = btn.text
		list_vbox.add_child(btn)
		if first_item == "":
			first_item = iid

	if first_item != "":
		_show_item_detail(_selected_item_id if GameState.get_item_count(_selected_item_id) > 0 else first_item)
	else:
		detail_title.text = "行囊空空（当前铜币 %d G）" % GameState.gold
		detail_meta.text = "提示：料理能在战斗中回复 HP 或 SP。"
		detail_body.text = "到商店补充料理。使用【请客】前，可在地图指令菜单查看需要的料理。"


func _next_owner(item_id: String) -> String:
	var owner: String = GameState.equipped.get(item_id, "")
	var passive: Dictionary = DataManager.get_item(item_id).passive
	if passive.slot == GameConstants.SLOT_WEAPON:
		for actor: String in GameState.party_ids:
			if owner.is_empty() and DataManager.get_character(actor).weapon_type == passive.weapon_type:
				return actor
		return ""
	var index: int = GameState.party_ids.find(owner) + 1
	return GameState.party_ids[index] if index < GameState.party_ids.size() else ""


func _show_item_detail(item_id: String) -> void:
	_highlight(item_id)
	_selected_item_id = item_id
	var item: Dictionary = DataManager.get_item(item_id)
	var qty: int = GameState.get_item_count(item_id)
	detail_title.text = "%s（持有 %d）" % [String(item.get("name", item_id)), qty]
	detail_meta.text = "分类：%s  ·  参考价：%d G" % [
		String(item.get("category", "物品")),
		int(item.get("price", 0)),
	]
	detail_body.text = "%s\n\n【物品吐槽】\n%s" % [
		String(item.get("description", "")),
		String(item.get("roast", "")),
	]
	action_btn.visible = item.has("passive")
	if action_btn.visible:
		var owner: String = GameState.equipped.get(item_id, "")
		var next: String = _next_owner(item_id)
		var wearer: String = DataManager.get_character(owner).get("name", "未装备")
		detail_meta.text = "%s   ·   当前佩戴：%s" % [item.category, wearer]
		action_btn.text = "卸下" if next.is_empty() else "装备给%s" % DataManager.get_character(next).name


func _render_skits_tab() -> void:
	var first_skit: String = ""
	for skit_id: String in DataManager.skits.keys():
		var sid: String = String(skit_id)
		var skit: Dictionary = DataManager.get_skit(sid)
		var unlocked: bool = sid in GameState.unlocked_skits
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0.0, 46.0)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if unlocked:
			var mark: String = "◆ " if sid not in GameState.watched_skits else "✓ "
			btn.text = mark + String(skit.get("title", sid))
			btn.pressed.connect(func() -> void: _show_skit_detail(sid))
			if first_skit == "":
				first_skit = sid
		else:
			btn.text = "—  未解锁小剧场"
			btn.disabled = true
		btn.set_meta("id", sid)
		btn.tooltip_text = btn.text
		list_vbox.add_child(btn)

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
	if _active_tab == 2:
		if GameState.equip(_selected_item_id, _next_owner(_selected_item_id)):
			AtlasMotion.on(detail_meta).play(AtlasMotion.Cue.FOCUS)
		return
	if _selected_skit_id == "":
		return
	var sid: String = _selected_skit_id
	close_journal()
	EventBus.skit_play_requested.emit(sid)
