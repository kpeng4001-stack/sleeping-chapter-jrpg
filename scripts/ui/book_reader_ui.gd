class_name BookReaderUI
extends Control

const PAGE_CYCLE: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, GameConstants.STATUS_PAGE, GameConstants.BESTIARY_PAGE]

@onready var _heading: Label = $CenterContainer/ModalPanel/MainVBox/HeaderHBox/TitleLabel
@onready var _journal_title: String = _heading.text
@onready var close_btn: Button = $CenterContainer/ModalPanel/MainVBox/HeaderHBox/CloseButton
@onready var _tab_row: HBoxContainer = $CenterContainer/ModalPanel/MainVBox/TabRow
@onready var _prev_tab_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabRow/PrevTab
@onready var _next_tab_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabRow/NextTab
@onready var tab_books_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabRow/TabHBox/TabBooks
@onready var journey_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabRow/TabHBox/TabJourney
@onready var list_vbox: VBoxContainer = $CenterContainer/ModalPanel/MainVBox/BodyHBox/ListPanel/ListScroll/ListVBox

@onready var _empty: RichTextLabel = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/Empty
@onready var book_spread: VBoxContainer = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread
@onready var _leaf: BookLeaf = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/Leaf
@onready var _tabs: HBoxContainer = $CenterContainer/ModalPanel/MainVBox/TabRow/TabHBox
@onready var book_title_label: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/BookTitle
@onready var book_meta_label: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/BookMeta
@onready var left_page_art: TextureRect = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/LeftPage/LeftVBox/LeftArt
@onready var left_page_body: RichTextLabel = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/LeftPage/LeftVBox/LeftBody
@onready var left_page_foot: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/LeftPage/LeftVBox/LeftFootnote
@onready var right_page_art: TextureRect = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/RightPage/RightVBox/RightArt
@onready var right_page_body: RichTextLabel = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/RightPage/RightVBox/RightBody
@onready var right_page_foot: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PagesHBox/RightPage/RightVBox/RightFootnote
@onready var prev_page_btn: Button = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PageBar/PrevPageButton
@onready var page_label: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PageBar/PageLabel
@onready var next_page_btn: Button = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/BookSpread/PageBar/NextPageButton

@onready var generic_detail: VBoxContainer = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail
@onready var _illustration: TextureRect = generic_detail.get_node("Heading/Illustration")
@onready var detail_title: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail/Heading/Caption/DetailTitle
@onready var detail_meta: Label = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail/Heading/Caption/DetailMeta
@onready var detail_body: RichTextLabel = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail/DetailBody
@onready var _bag_filters: HBoxContainer = $CenterContainer/ModalPanel/MainVBox/BagFilters
@onready var _diner: Button = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail/Diner
@onready var action_btn: Button = $CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel/DetailVBox/GenericDetail/ActionButton

@onready var party_panel: PartyPanel = $CenterContainer/ModalPanel/MainVBox/Party

@onready var _status: HeroStatus = $HeroStatus
@onready var bestiary: Bestiary = $Bestiary
@onready var lessons: LessonReader = $Lessons
@onready var atlas: AtlasIndex = $Atlas

@onready var tasks_btn: Button = $CenterContainer/ModalPanel/MainVBox/TabRow/TabHBox/TabTasks
@onready var _guide_bar: Label = $CenterContainer/ModalPanel/MainVBox/GuideBar

var _selected_task: String = ""
var _row: int = -1
var _is_open: bool = false
var _active_tab: int = 0
var _selected_book_id: String = ""
var _current_spread_idx: int = 0
var _selected_skit_id: String = ""
var _selected_item_id: String = ""
var _bag_filter: int = 0
var _diner_index: int = 0
var _commands := MenuCommands.new(GameConstants.UIMode.JOURNAL)


func _ready() -> void:
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/Wallet/Coin.texture = get_theme_icon(&"gold", &"Reward")
	visible = false
	_commands.bind_button($CenterContainer/ModalPanel/MainVBox/HeaderHBox/AudioButton, func() -> void: EventBus.audio_menu_requested.emit())
	_commands.bind_button($CenterContainer/ModalPanel/MainVBox/HeaderHBox/SaveButton, func() -> void: EventBus.save_menu_requested.emit(false))
	lessons.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
	lessons.visibility_changed.connect(_lesson_visibility)
	lessons.closed.connect(_back)
	_status.closed.connect(_switch_tab.bind(-1))
	bestiary.closed.connect(_switch_tab.bind(-1))
	atlas.page_chosen.connect(_switch_tab)
	atlas.closed.connect(close_journal)
	_commands.bind_button(close_btn, _back)
	_commands.bind_button(_prev_tab_btn, _cycle_tab.bind(-1))
	_commands.bind_button(_next_tab_btn, _cycle_tab.bind(1))
	for tab: Button in _tabs.get_children():
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.pressed.connect(_open_tab.bind(tab.get_index()))
		if tab.get_index() in [3, 5]:
			tab.draw.connect(_draw_tab_badge.bind(tab))
	_commands.bind_button(prev_page_btn, _on_prev_spread)
	_commands.bind_button(next_page_btn, _on_next_spread)
	_commands.bind_button(action_btn, _on_detail_action)
	_commands.bind_button(_diner, _change_diner.bind(1))
	for button: Node in _bag_filters.get_children():
		if button is Button:
			_commands.bind_button(button, _filter_items.bind(button.get_index() - 1))

	EventBus.journal_toggle_requested.connect(toggle_journal)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.input_device_changed.connect(_refresh_prompts.unbind(1))


func is_journal_open() -> bool:
	return _is_open


func toggle_journal(default_tab: int = -1) -> void:
	if _is_open and GameState.ui_mode == GameConstants.UIMode.JOURNAL:
		close_journal()
	elif GameState.can_player_move():
		open_journal(default_tab)


func open_journal(tab_idx: int = -1, lesson_id: String = "") -> void:
	if tab_idx == GameConstants.LESSON_PAGE and (GameState.at_commission_board() or GameState.lesson_index().entries.is_empty()):
		return
	if GameState.ui_mode not in [GameConstants.UIMode.EXPLORE, GameConstants.UIMode.JOURNAL]:
		return
	if _is_open and _active_tab >= 0 and tab_idx == GameConstants.LESSON_PAGE:
		if not lessons.visible:
			lessons.show()
			lessons.refresh()
		return
	var opening: bool = not _is_open
	_is_open = true
	visible = true
	GameState.set_ui_mode(GameConstants.UIMode.JOURNAL)
	_active_tab = tab_idx
	var board: bool = GameState.at_commission_board()
	_tab_row.visible = not board
	_heading.text = "麦穗镇委托 · 第 %d 日" % (GameState.commission_day() + 1) if board else _journal_title
	_refresh_prompts()
	_selected_task = ""
	_bag_filter = 0
	_switch_tab(tab_idx, lesson_id)
	if opening and _is_open:
		EventBus.sfx_requested.emit("page_turn", -5.0)


func close_journal() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)


func _on_state_changed() -> void:
	if _is_open:
		var overlay: bool = lessons.visible and _active_tab != GameConstants.LESSON_PAGE
		_render_current_tab()
		if overlay:
			lessons.show()


func _lesson_visibility() -> void:
	_commands.invalidate()
	party_panel.cancel_press()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if lessons.is_visible_in_tree() else Control.MOUSE_BEHAVIOR_INHERITED


func _open_tab(index: int) -> void:
	if _is_open and not lessons.visible and GameState.ui_mode == GameConstants.UIMode.JOURNAL:
		_switch_tab(index)


func _switch_tab(tab_idx: int, lesson_id: String = "") -> void:
	if GameState.at_commission_board() and tab_idx != GameConstants.QUEST_TAB:
		if tab_idx == -1:
			close_journal()
		return
	var previous: int = _active_tab
	_active_tab = tab_idx
	_render_current_tab(lesson_id)
	if previous != tab_idx and tab_idx >= 0 and not bestiary.visible and not _status.visible and not lessons.visible:
		AtlasMotion.on(_tabs).bookmark(-1 if previous in [GameConstants.BESTIARY_PAGE, GameConstants.STATUS_PAGE, GameConstants.LESSON_PAGE] else previous, tab_idx)


func _back() -> void:
	if lessons.visible and _active_tab != GameConstants.LESSON_PAGE:
		lessons.hide()
		return
	if party_panel.is_visible_in_tree() and party_panel.back():
		return
	if atlas.visible:
		close_journal()
	else:
		_switch_tab(-1)


func _scroll_text(label: RichTextLabel, step: int) -> bool:
	var scroll: VScrollBar = label.get_v_scroll_bar()
	if not scroll.is_visible_in_tree():
		return false
	scroll.value += step * 76
	return true


func scroll_page(event: InputEventMouseButton) -> bool:
	if lessons.visible:
		return false
	if _status.visible:
		_status.scroll(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		return true
	if _active_tab == 5:
		party_panel.handle_input(event)
		return true
	var step: int = 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
	for label: RichTextLabel in [detail_body, left_page_body, right_page_body]:
		if label.is_visible_in_tree() and label.get_global_rect().has_point(event.position) and _scroll_text(label, step):
			return true
	return false


func _cycle_tab(step: int) -> void:
	if GameState.at_commission_board():
		return
	var index: int = PAGE_CYCLE.find(_active_tab)
	if index < 0:
		_switch_tab(PAGE_CYCLE[0] if step > 0 else PAGE_CYCLE[PAGE_CYCLE.size() - 1])
	else:
		_switch_tab(PAGE_CYCLE[posmod(index + step, PAGE_CYCLE.size())])


func _refresh_prompts() -> void:
	var board: bool = GameState.at_commission_board()
	close_btn.text = ("离开 " if board else "返回 ") + InputPrompts.bracket(GameConstants.ACTION_CANCEL, GameState.gamepad_mode)
	_refresh_guide_bar()
	if _is_open and _active_tab in [2, 3, GameConstants.QUEST_TAB]:
		_render_current_tab()


func _refresh_guide_bar() -> void:
	var gp: bool = GameState.gamepad_mode
	var ok: String = InputPrompts.key(GameConstants.ACTION_INTERACT, gp)
	var cancel: String = InputPrompts.key(GameConstants.ACTION_CANCEL, gp)
	var tab_key: String = InputPrompts.key(GameConstants.ACTION_PATH_ACTION, gp)
	var close_key: String = InputPrompts.key(GameConstants.ACTION_OPEN_JOURNAL, gp)
	var dec: String = InputPrompts.key(GameConstants.ACTION_BOOST_DEC, gp)
	var inc: String = InputPrompts.key(GameConstants.ACTION_BOOST_INC, gp)
	var skit: String = InputPrompts.key(GameConstants.ACTION_OPEN_SKIT, gp)
	var map_key: String = InputPrompts.key(GameConstants.ACTION_TOWN_GUIDE, gp)
	if GameState.at_commission_board():
		_guide_bar.text = "↑↓ 选委托   ·   %s 接取 / 领奖   ·   %s 离开" % [ok, cancel]
		return
	match _active_tab:
		0:
			_guide_bar.text = "↑↓ 选书   ·   ←→ 翻页 / 切栏   ·   %s 切栏目   ·   %s 目录   ·   %s 关闭" % [tab_key, cancel, close_key]
		2:
			var diner_multi: bool = _diner.visible and GameState.party_ids.size() > 1
			_guide_bar.text = "↑↓ 选物   ·   ←→ 换用餐人   ·   %s/%s 切分类   ·   %s 食用   ·   %s 切栏目   ·   %s 目录" % [dec, inc, ok, tab_key, cancel] if diner_multi else "↑↓ 选物   ·   ←→ / %s %s 切分类   ·   %s 使用   ·   %s 切栏目   ·   %s 目录" % [dec, inc, ok, tab_key, cancel]
		4:
			var switch_text: String = "←→ 换人" if GameState.party_ids.size() > 1 else "←→ 切栏目"
			_guide_bar.text = "↑↓ 选栏位   ·   %s   ·   %s 换装   ·   %s 卸下   ·   %s 锻法   ·   %s 切栏目   ·   %s 返回" % [switch_text, ok, dec, skit, tab_key, cancel]
		5:
			_guide_bar.text = "方向键 选招式   ·   %s 研习   ·   %s 退阶   ·   %s 装卸   ·   %s 换人   ·   %s 翻页   ·   R 重置   ·   %s 切栏目" % [ok, dec, skit, inc, map_key, tab_key]
		_:
			_guide_bar.text = "↑↓ 选条目   ·   ←→ / %s %s / %s 切栏目   ·   %s 确认   ·   %s 目录   ·   %s 关闭" % [dec, inc, tab_key, ok, cancel, close_key]


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_CANCEL):
		_back()
	elif lessons.visible:
		lessons.handle_input(event)
	elif event.is_action_pressed(GameConstants.ACTION_PATH_ACTION):
		var reverse: bool = event is InputEventKey and event.shift_pressed
		_cycle_tab(-1 if reverse else 1)
	elif _status.visible:
		if event.is_action_pressed(GameConstants.ACTION_BOOST_DEC):
			_cycle_tab(-1)
		elif event.is_action_pressed(GameConstants.ACTION_BOOST_INC):
			_cycle_tab(1)
		elif GameState.recruited_ids.size() <= 1 and (event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT)):
			_cycle_tab(-1 if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) else 1)
		else:
			_status.handle_input(event)
	elif bestiary.visible:
		if event.is_action_pressed(GameConstants.ACTION_BOOST_DEC):
			_cycle_tab(-1)
		elif event.is_action_pressed(GameConstants.ACTION_BOOST_INC):
			_cycle_tab(1)
		else:
			bestiary.handle_input(event)
	elif atlas.visible:
		if event.is_action_pressed(GameConstants.ACTION_BOOST_DEC):
			_cycle_tab(-1)
		elif event.is_action_pressed(GameConstants.ACTION_BOOST_INC):
			_cycle_tab(1)
		else:
			atlas.handle_input(event)
	elif _active_tab in [4, 5]:
		if _active_tab == 4 and GameState.recruited_ids.size() <= 1 and party_panel._picking < 0 and (event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT)):
			_cycle_tab(-1 if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) else 1)
		else:
			party_panel.handle_input(event)
	elif _active_tab == 2 and event.is_action_pressed(GameConstants.ACTION_BOOST_DEC):
		_filter_items(_bag_filter - 1)
	elif _active_tab == 2 and event.is_action_pressed(GameConstants.ACTION_BOOST_INC):
		_filter_items(_bag_filter + 1)
	elif _active_tab == 2 and (event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT)):
		var step: int = -1 if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) else 1
		if _diner.visible and GameState.party_ids.size() > 1:
			_change_diner(step)
		else:
			_filter_items(_bag_filter + step)
	elif event.is_action_pressed(GameConstants.ACTION_BOOST_DEC):
		_cycle_tab(-1)
	elif event.is_action_pressed(GameConstants.ACTION_BOOST_INC):
		_cycle_tab(1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
		_move_row(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
		_move_row(1)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT) and action_btn.visible and not action_btn.disabled:
		_on_detail_action()
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
		if book_spread.visible and not prev_page_btn.disabled:
			_on_prev_spread()
		else:
			_cycle_tab(-1)
	elif event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
		if book_spread.visible and not next_page_btn.disabled:
			_on_next_spread()
		else:
			_cycle_tab(1)


func _move_row(delta: int) -> void:
	var count: int = list_vbox.get_child_count()
	if count > 1:
		var row: Button = list_vbox.get_child(posmod(_row + delta, count))
		row.pressed.emit()


func _paper_page() -> bool:
	return _active_tab in [2, 6, GameConstants.QUEST_TAB]


func _highlight(id: String) -> void:
	_commands.invalidate()
	for node: Node in list_vbox.get_children():
		var button: Button = node as Button
		var selected: bool = button.get_meta("id") == id
		button.theme_type_variation = &"IconChosen" if selected else (&"InventoryRow" if _paper_page() else &"GearEntry")
		if selected:
			if _row >= 0:
				AtlasMotion.focus(list_vbox.get_child(_row) as Button, button)
			_row = button.get_index()
			_scroll_to.call_deferred()


func _scroll_to() -> void:
	if list_vbox.is_visible_in_tree() and _row >= 0 and _row < list_vbox.get_child_count():
		(list_vbox.get_parent() as ScrollContainer).ensure_control_visible(list_vbox.get_child(_row))


func _clear_list() -> void:
	_commands.invalidate()
	_row = -1
	for child: Node in list_vbox.get_children():
		list_vbox.remove_child(child)
		child.queue_free()


func _render_current_tab(lesson_id: String = "") -> void:
	if not GameState.at_commission_board():
		_heading.text = "藏书  %d / %d" % [GameState.unlocked_books.size(), DataManager.books.size()] if _active_tab == 0 else _journal_title
	$CenterContainer/ModalPanel/MainVBox/HeaderHBox/Wallet/Gold.text = "%d G" % GameState.gold
	_clear_list()
	var paper: bool = _paper_page()
	_bag_filters.visible = _active_tab == 2
	_illustration.custom_minimum_size = Vector2(96, 96) if _active_tab == 1 else (Vector2(82, 82) if _active_tab == 2 else Vector2(66, 66))
	detail_body.add_theme_constant_override("line_separation", 1 if _active_tab in [2, GameConstants.QUEST_TAB] else 4)
	_illustration.hide()
	$CenterContainer/ModalPanel/MainVBox/BodyHBox/DetailPanel.theme_type_variation = &"Folio" if paper else &"SubPanel"
	detail_title.theme_type_variation = &"ItemTitle" if paper else &"AccentLabel"
	detail_meta.theme_type_variation = &"ItemTag" if paper else &"MutedLabel"
	detail_body.theme_type_variation = &"ItemNotes" if paper else &""
	action_btn.theme_type_variation = &"OrderChosen" if paper else &"PrimaryAction"
	_diner.hide()
	action_btn.disabled = false
	atlas.visible = _active_tab == -1
	bestiary.visible = _active_tab == GameConstants.BESTIARY_PAGE
	_status.visible = _active_tab == GameConstants.STATUS_PAGE
	lessons.visible = _active_tab == GameConstants.LESSON_PAGE
	$CenterContainer.visible = not atlas.visible and not bestiary.visible and not _status.visible and not lessons.visible
	if lessons.visible:
		lessons.refresh(lesson_id)
		return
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

	for tab: Button in _tabs.get_children():
		tab.theme_type_variation = &"SelectedButton" if tab.get_index() == _active_tab else &""
	_refresh_tab_badges()
	$CenterContainer/ModalPanel/MainVBox/BodyHBox.visible = _active_tab not in [4, 5]
	party_panel.visible = _active_tab in [4, 5]
	if party_panel.visible:
		party_panel.render(_active_tab == 5)
		_refresh_guide_bar()
		return
	_empty.hide()
	$CenterContainer/ModalPanel/MainVBox/BodyHBox/ListPanel.show()
	book_spread.visible = _active_tab == 0
	list_vbox.custom_minimum_size.x = 326 if _paper_page() else 0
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
	_refresh_guide_bar()


func _refresh_tab_badges() -> void:
	var skits_tab: Button = _tabs.get_child(3) as Button
	var study_tab: Button = _tabs.get_child(5) as Button
	var unwatched: int = GameState.get_unwatched_skits().size()
	var unspent: int = GameState.unspent_study_points()
	skits_tab.tooltip_text = "有 %d 段未看营火剧场" % unwatched if unwatched > 0 else ""
	study_tab.tooltip_text = "有 %d 点未分配技艺点" % unspent if unspent > 0 else ""
	skits_tab.queue_redraw()
	study_tab.queue_redraw()


func _draw_tab_badge(tab: Button) -> void:
	var idx: int = tab.get_index()
	var active: bool = (idx == 3 and not GameState.get_unwatched_skits().is_empty()) or (idx == 5 and GameState.unspent_study_points() > 0)
	if not active:
		return
	var center := Vector2(tab.size.x - 10.0, 9.0)
	var outer: float = 5.5
	var inner: float = 3.6
	tab.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -outer), center + Vector2(outer, 0.0),
		center + Vector2(0.0, outer), center + Vector2(-outer, 0.0),
	]), Color("451b0e"))
	tab.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -inner), center + Vector2(inner, 0.0),
		center + Vector2(0.0, inner), center + Vector2(-inner, 0.0),
	]), Color("ffe38a"))


func _render_tasks() -> void:
	var tasks: Dictionary = GameState.quest_log(GameState.at_commission_board())
	if not tasks.has(_selected_task):
		_selected_task = tasks.keys()[0]
		for key: String in tasks:
			if tasks[key].tracked:
				_selected_task = key
	for key: String in tasks:
		var task: Dictionary = tasks[key]
		var entry: Button = _add_entry(key, task.title, _show_task.bind(key, task))
		entry.icon = _task_seal(task)
		entry.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		entry.expand_icon = true
		entry.custom_minimum_size.y = 54
		entry.add_theme_constant_override("icon_max_width", 34)
		entry.add_theme_constant_override("h_separation", 10)
	_show_task(_selected_task, tasks[_selected_task])


func _task_seal(task: Dictionary) -> Texture2D:
	var mark: StringName = &"done" if task.done else (&"tracked" if task.tracked else &"active")
	if task.get("ready", false):
		mark = &"ready"
	elif task.get("offered", false):
		mark = &"offered"
	return get_theme_icon(mark, &"Quest")


func _show_task(id: String, task: Dictionary) -> void:
	_selected_task = id
	_highlight(id)
	_illustration.texture = _task_seal(task)
	_illustration.show()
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
	if not task.goal.is_empty():
		_add_objective(task.goal, task.done)
	if task.has("issuer"):
		var issuer: String = DataManager.get_npc(task.issuer).name
		_add_section("委托人　" + issuer, task.note)
		if task.done:
			_add_section("交差后的回信", task.reply)
	elif not task.note.is_empty():
		_add_section("手记" if task.kind != "主线" else "页边的字", task.note)
	if not task.reward.is_empty():
		_show_rewards(task)
	if task.has("offered") and not task.done and not (task.ready and GameState.at_commission_board()):
		_add_section("交付地点", "告示牌、驿站账簿或街上的乔")
	detail_body.scroll_to_line(0)
	action_btn.visible = not task.done
	if task.done:
		return
	var label: String = "取消追踪" if task.tracked else "追踪任务"
	if task.get("offered", false):
		label = "接取委托"
	elif task.get("ready", false) and GameState.at_commission_board():
		label = "交付物品并领取报酬" if task.delivery else "领取报酬"
	action_btn.text = "%s  %s" % [label, InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)]


func _add_objective(goal: String, done: bool = false) -> void:
	var heading: String = "记录" if done else "下一步"
	detail_body.append_text("[color=#903821][font_size=19]◆  %s[/font_size][/color]\n" % heading)
	detail_body.append_text("[color=#144d45][font_size=24][b]%s[/b][/font_size][/color]" % goal)


func _add_section(heading: String, body: String) -> void:
	if detail_body.get_total_character_count() > 0:
		detail_body.append_text("\n\n")
	var ink: String = "#903821" if _paper_page() else "#efba72"
	detail_body.append_text("[color=%s][font_size=19]◇  %s[/font_size][/color]" % [ink, heading])
	if not body.is_empty():
		detail_body.add_text("\n" + body)


func _show_rewards(task: Dictionary) -> void:
	_add_section("任务报酬", "")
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
	_illustration.texture = get_theme_icon(&"exp", &"Reward")
	_illustration.show()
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
	detail_body.clear()
	_add_objective(journey.goal)
	_add_section(DataManager.get_room(GameState.current_room_id).name, GameState.room_hint())
	for id: String in journey.completed:
		detail_body.add_text("\n\n◆  " + String(DataManager.journey.milestones[id].title))
	detail_body.scroll_to_line(0)


func _show_paper(paper: Dictionary) -> void:
	_highlight(paper.id)
	detail_title.text = paper.title
	detail_meta.text = paper.chapter
	detail_body.clear()
	detail_body.add_text(paper.note)
	_add_section("页边的字", paper.waiting)
	detail_body.scroll_to_line(0)


func _add_entry(id: String, caption: String, select: Callable) -> Button:
	var btn := Button.new()
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0.0, 46.0)
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.tooltip_text = caption
	btn.set_meta("id", id)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(select)
	list_vbox.add_child(btn)
	btn.text = caption
	return btn


func _render_books_tab() -> void:
	var first_unlocked: String = ""
	for bid: String in DataManager.books:
		if bid not in GameState.unlocked_books:
			continue
		var book: Dictionary = DataManager.get_book(bid)
		_add_entry(bid, String(book.get("title", bid)), _show_book_spread.bind(bid, 0))
		if first_unlocked == "":
			first_unlocked = bid

	if first_unlocked != "":
		var target: String = _selected_book_id if _selected_book_id in GameState.unlocked_books else first_unlocked
		_show_book_spread(target, 0)
	else:
		_empty_collection("book", "书架空着", "翻翻阁楼的松木书架，再用「勘察」找找遗漏的书。")


func _empty_collection(icon: String, title: String, hint: String) -> void:
	$CenterContainer/ModalPanel/MainVBox/BodyHBox/ListPanel.hide()
	book_spread.hide()
	generic_detail.hide()
	_empty.show()
	_empty.clear()
	_empty.add_image(get_theme_icon(icon, &"Reward"), 96, 96)
	_empty.append_text("\n\n[color=#ffce80][font_size=26]%s[/font_size][/color]\n\n%s" % [title, hint])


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
	book_meta_label.text = "%s\n%s" % [
		String(book.get("author", "佚名")),
		String(book.get("publisher", "佚名")),
	]

	var left_idx: int = _current_spread_idx * 2
	var right_idx: int = left_idx + 1
	_fill_page(left_page_art, left_page_body, left_page_foot, pages, left_idx)
	_fill_page(right_page_art, right_page_body, right_page_foot, pages, right_idx)
	if turning:
		_leaf.turn()

	var end_page: int = mini(right_idx + 1, pages.size())
	page_label.get_parent().visible = max_spread > 0
	page_label.text = "第 %d–%d 页　/　共 %d 页" % [left_idx + 1, maxi(end_page, 1), pages.size()]
	prev_page_btn.disabled = _current_spread_idx <= 0
	next_page_btn.disabled = _current_spread_idx >= max_spread


func _fill_page(art_rect: TextureRect, body_lbl: RichTextLabel, foot_lbl: Label, pages: Array, idx: int) -> void:
	if idx < 0 or idx >= pages.size():
		art_rect.texture = null
		art_rect.hide()
		body_lbl.text = ""
		foot_lbl.text = ""
		return
	var page: Dictionary = pages[idx]
	var image_path: String = String(page.get("image", ""))
	if image_path.is_empty():
		art_rect.texture = null
		art_rect.hide()
	else:
		art_rect.texture = DataManager.load_texture(image_path)
		art_rect.visible = art_rect.texture != null
	body_lbl.text = String(page.get("body", ""))
	var footnotes: Array = page.get("footnotes", [])
	if footnotes.is_empty():
		foot_lbl.text = ""
	else:
		var joined: PackedStringArray = PackedStringArray()
		for fn: String in footnotes:
			joined.append(String(fn))
		foot_lbl.text = "\n".join(joined)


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
			continue
		var entry: Dictionary = DataManager.get_codex_entry(cid)
		var caption: String = "[%s] %s" % [String(entry.get("category", "见闻")), String(entry.get("title", cid))]
		_add_entry(cid, caption, _show_codex_detail.bind(cid))
		if first_unlocked == "":
			first_unlocked = cid

	if first_unlocked != "":
		_show_codex_detail(first_unlocked)
	else:
		_empty_collection("codex", "见闻录的第一页", _codex_clues())


func _codex_clues() -> String:
	var clues: PackedStringArray = []
	for id: String in [DataManager.journey.commissions.board, "cat_dough"]:
		var target: Dictionary = DataManager.interactables.get(id, {})
		for action: Dictionary in GameState.get_party_path_actions(id):
			if not action.has_reaction or action.used:
				continue
			var effects: Array = target.path_actions[action.id].get("actions", [])
			if not effects.any(func(effect: Dictionary) -> bool: return effect.type == GameConstants.EFFECT_UNLOCK_CODEX):
				continue
			var lead: String = "在%s找到%s" % [DataManager.rooms[target.room].name, target.display_name]
			if not action.cost_item.is_empty():
				lead = "带上%s去找%s" % [DataManager.get_item(action.cost_item).name, target.display_name]
			clues.append("%s，按 Tab 选%s的「%s」。" % [lead, action.actor_name, action.name])
	return "\n".join(clues) if not clues.is_empty() else "按 Z 调查沿途的事物，新的发现会记在这里。"


func _show_codex_detail(codex_id: String) -> void:
	_highlight(codex_id)
	var entry: Dictionary = DataManager.get_codex_entry(codex_id)
	var face: String = entry.get("portrait", "")
	_illustration.texture = DataManager.get_portrait_texture(face) if not face.is_empty() else null
	_illustration.visible = _illustration.texture != null
	detail_title.text = String(entry.get("title", codex_id))
	var person: Dictionary = DataManager.characters.get(face, {})
	if person.is_empty():
		detail_meta.text = "%s　·　%s" % [entry.category, entry.subtitle]
	else:
		detail_meta.text = "%s　·　%d 岁　·　%s\n%s" % [person.name, person.age, person.region_name, entry.subtitle]
	detail_body.clear()
	detail_body.add_text(entry.description)
	_add_section("页边的字", entry.roast_note)
	detail_body.scroll_to_line(0)


func _filter_items(index: int) -> void:
	_bag_filter = wrapi(index, 0, _bag_filters.get_child_count() - 1)
	_render_current_tab()


func _matches_filter(id: String) -> bool:
	if not _bag_filter:
		return true
	var item: Dictionary = DataManager.items[id]
	if item.has("meal_effect"):
		return _bag_filter == 1
	if item.get("battle_effect") is Dictionary:
		return _bag_filter == 2
	return _bag_filter == (3 if item.has("passive") else 4)


func _render_items_tab() -> void:
	for child: Node in _bag_filters.get_children():
		if child is Button:
			child.theme_type_variation = &"FilterChipSelected" if child.get_index() == _bag_filter + 1 else &"FilterChip"
	var first_item: String = ""
	for iid: String in GameState.inventory:
		var qty: int = int(GameState.inventory[iid])
		if qty <= 0 or not _matches_filter(iid):
			continue
		var caption: String = "%s  ×%d" % [PartyPanel.gear_label(iid), qty]
		var btn: Button = _add_entry(iid, caption, _show_item_detail.bind(iid))
		if has_theme_icon(iid, &"Item"):
			btn.icon = get_theme_icon(iid, &"Item")
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			btn.expand_icon = true
			btn.custom_minimum_size.y = 54
			btn.add_theme_constant_override("icon_max_width", 36)
			btn.add_theme_constant_override("h_separation", 10)
			btn.theme_type_variation = &"InventoryRow"
			PartyPanel.frame_item(btn, iid)
		if first_item == "" or iid == _selected_item_id:
			first_item = iid

	if first_item != "":
		_show_item_detail(first_item)
	else:
		_selected_item_id = ""
		detail_title.text = ["行囊空了", "料理吃完了", "没有战斗补给", "还没带上装备", "暂时没有其他物品"][_bag_filter]
		detail_meta.text = ""
		detail_body.text = ["出发前，去商街带点吃的和药。", "去金穗面包坊买些麦包，出发前就能吃。", "薄荷药房有药汤和鼠尾草茶。", "红砧铁匠铺有弓和盾，可以先试试。", "材料和旅途中收下的纪念品都放在这里。"][_bag_filter]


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
	if item_id != _selected_item_id:
		_diner_index = 0
	_selected_item_id = item_id
	_diner.hide()
	action_btn.disabled = false
	var item: Dictionary = GameState.item_info(item_id)
	_illustration.texture = get_theme_icon(item_id, &"Item")
	_illustration.show()
	detail_title.text = item.name
	detail_meta.text = item.category
	if item.price > 0:
		detail_meta.text += "　·　参考价 %d G" % item.price
	detail_body.clear()
	action_btn.visible = item.has("passive")
	if action_btn.visible:
		var wearer_id: String = GameState.equipped.get(item_id, "")
		var next: String = _next_owner(item_id)
		var wearer: String = DataManager.get_character(wearer_id).get("name", "未装备")
		detail_meta.text = "%s   ·   %s" % [item.category, wearer]
		if wearer_id and item.passive.slot == GameConstants.SLOT_ACCESSORY:
			detail_meta.text += " " + GameConstants.ACCESSORY_NUMERALS[GameState.accessory_index(item_id)]
		var index: int = GameState.preferred_accessory_index(next, item.id)
		if next.is_empty() and wearer_id.is_empty():
			detail_meta.text = "%s   ·   %s" % [item.category, PartyPanel.missing_wearer(item.passive.weapon_type)]
			action_btn.hide()
		else:
			action_btn.text = "%s  %s" % [_equip_label(item, next, index), InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)]
		_equipment_notes(item, wearer_id, next, index)
	else:
		if item.has("meal_effect"):
			_show_meal(item)
		elif item.get("battle_effect") is Dictionary:
			detail_body.append_text("[color=#84351a][font_size=23][b]%s[/b][/font_size][/color]\n" % PartyPanel.recovery_text(item))
		detail_body.add_text(item.description)
	_add_section("随手记", item.roast)
	detail_body.scroll_to_line(0)
	_refresh_guide_bar()


func _change_diner(delta: int) -> void:
	_diner_index = wrapi(_diner_index + delta, 0, GameState.party_ids.size())
	_show_item_detail(_selected_item_id)


func _show_meal(item: Dictionary) -> void:
	_diner_index = wrapi(_diner_index, 0, GameState.party_ids.size())
	var actor: String = GameState.party_ids[_diner_index]
	var diner: String = DataManager.get_character(actor).name
	var preview: Dictionary = GameState.meal_preview(item.id, actor)
	_diner.visible = GameState.party_ids.size() > 1
	_diner.text = "◀　%s　▶" % diner
	action_btn.show()
	action_btn.disabled = not preview.usable
	var resource: String = String(preview.resource).to_upper()
	action_btn.text = "给%s吃一份　%s" % [diner, InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)] if preview.usable else "%s 已满，加成也不会提升" % resource
	var effect: Dictionary = item.meal_effect
	detail_body.append_text("[color=#84351a][font_size=23][b]战前食用　回复 %d %s[/b][/font_size][/color]\n" % [effect.value, resource])
	detail_body.append_text("[color=#1b5949]%s　%s　%d → %d / %d[/color]\n" % [diner, resource, preview.before, preview.after, preview.limit])
	detail_body.append_text("[color=#84351a][b]全队　%s[/b][/color]\n" % PartyPanel.meal_text(effect))
	for stat: String in effect.bonuses:
		var remaining: int = GameState.meal_minutes(stat)
		if remaining > 0:
			detail_body.add_text("同一项只取最高值，各自计时。\n")
			break


func _equip_label(item: Dictionary, actor: String, index: int) -> String:
	if actor.is_empty():
		return "卸下"
	var label: String = "装备给" + DataManager.get_character(actor).name
	if item.passive.slot == GameConstants.SLOT_ACCESSORY:
		label += " · 饰品" + GameConstants.ACCESSORY_NUMERALS[index]
	var replaced: String = GameState.equipped_item(actor, item.passive.slot, index)
	if replaced:
		label += "　替换" + GameState.item_info(replaced).name
	return label


func _equipment_notes(item: Dictionary, wearer: String, recipient: String, index: int) -> void:
	if item.has("quality"):
		var tint: String = ["#734329", "#086153", "#904309"][item.tier]
		var stat: String = PartyPanel.STATS[item.passive.stat]
		detail_body.append_text("[color=%s][b]%s[/b][/color]    [font_size=25]%s +%d[/font_size]" % [tint, item.quality, stat, item.passive.value])
		if item.get("craft", ""):
			detail_body.add_text("    " + item.craft)
		if item.enhancement:
			detail_body.add_text("    强化 +%d" % item.enhancement)
		detail_body.newline()
	detail_body.add_text(PartyPanel.specialty(item.id) + item.description)
	var preview: Dictionary = {}
	var active: String = ""
	if wearer and recipient:
		preview = GameState.equipment_preview(recipient, item.id, index)
		active = preview.source.lost_pair
	elif wearer:
		active = GameState.equipment_preview(wearer, item.id, GameState.accessory_index(item.id)).get("pair", "")
	var hint: String = PartyPanel.pair_hint(item.id, active)
	if hint:
		detail_body.append_text("\n[color=#1b5949]" + hint + "[/color]")
	if not preview.is_empty():
		detail_body.append_text("\n\n[color=#903821]转交预览[/color]\n")
		detail_body.add_text(PartyPanel.transfer_summary(preview, item.id))
	if item.has("awakening"):
		detail_body.append_text("\n\n[color=#903821][b]EX · %s[/b][/color]" % item.awakening.name)
		detail_body.add_text("\n" + item.awakening.description)
		detail_body.append_text("\n[color=#643b2b]%s[/color]" % item.trial_hint)


func _render_skits_tab() -> void:
	var first_skit: String = ""
	for sid: String in DataManager.skits:
		if not GameState.can_play_skit(sid):
			continue
		var skit: Dictionary = DataManager.get_skit(sid)
		var mark: String = "◆ " if sid not in GameState.watched_skits else "✓ "
		_add_entry(sid, mark + String(skit.get("title", sid)), _show_skit_detail.bind(sid))
		if first_skit == "":
			first_skit = sid

	if first_skit != "":
		_show_skit_detail(first_skit)
	else:
		_empty_collection("skit", "今晚聊点什么？", "路上读读告示，留心身边的人和物。和同伴结伴后，亮起剧场提示时按 H 聊两句。")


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
	detail_meta.text = "营火旁　·　%s" % "、".join(names)
	var opening: Dictionary = skit.lines.front()
	detail_body.clear()
	_add_section(opening.speaker, "“%s”" % opening.text)
	detail_body.scroll_to_line(0)
	var ok: String = InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)
	action_btn.text = ("重温闲聊  " if skit_id in GameState.watched_skits else "听听闲聊  ") + ok
	action_btn.visible = true


func _on_detail_action() -> void:
	if not action_btn.is_visible_in_tree() or action_btn.disabled:
		return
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
		if DataManager.get_item(_selected_item_id).has("meal_effect"):
			GameState.eat_meal(_selected_item_id, GameState.party_ids[_diner_index])
			return
		var actor: String = _next_owner(_selected_item_id)
		if GameState.equip(_selected_item_id, actor, GameState.preferred_accessory_index(actor, _selected_item_id)):
			AtlasMotion.on(detail_meta).play(AtlasMotion.Cue.FOCUS)
		return
	if _selected_skit_id == "":
		return
	var sid: String = _selected_skit_id
	close_journal()
	EventBus.skit_play_requested.emit(sid)
