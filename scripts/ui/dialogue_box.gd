class_name DialogueBox
extends Control

const MOOD_LABELS: Dictionary = {
	GameConstants.MOOD_NEUTRAL: "",
	GameConstants.MOOD_HAPPY: "♪ 心情不错",
	GameConstants.MOOD_SWEAT: "… 略微心虚",
	GameConstants.MOOD_SURPRISE: "！ 发现新线索",
	GameConstants.MOOD_ANGRY: "💢 吐槽爆发",
	GameConstants.MOOD_EMBARRASSED: "/// 强行挽尊",
	GameConstants.MOOD_SAD: "有些难过",
	GameConstants.MOOD_SERIOUS: "神情认真",
}

@onready var speaker_label: Label = $SpeakerPanel/SpeakerHBox/SpeakerLabel
@onready var mood_label: Label = $SpeakerPanel/SpeakerHBox/MoodLabel
@onready var portrait_rect: TextureRect = $BoxPanel/ContentHBox/PortraitPanel/PortraitTexture
@onready var stage_badge: Label = $BoxPanel/ContentHBox/TextVBox/HeaderRow/StageBadge
@onready var text_label: RichTextLabel = $BoxPanel/ContentHBox/TextVBox/DialogueText
@onready var continue_label: Label = $BoxPanel/ContentHBox/TextVBox/FooterRow/ContinueHint
@onready var choices_panel: PanelContainer = $ChoicesPanel
@onready var choices_vbox: VBoxContainer = $ChoicesPanel/ChoicesVBox

var _active: bool = false
var _lines: Array = []
var _line_index: int = 0
var _choices: Array = []
var _pending_actions: Array = []
var _meta: Dictionary = {}

var _visible_chars_float: float = 0.0
var _last_sfx_char: int = 0
var _current_speaker_sfx: String = "type_narrator"
var _is_typing: bool = false
var _waiting_for_choice: bool = false
var _choice_buttons: Array[Button] = []
var _selected_choice_idx: int = 0
var _blink_time: float = 0.0


func _ready() -> void:
	visible = false
	choices_panel.visible = false
	portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	EventBus.dialogue_requested.connect(start_dialogue)


func is_dialogue_active() -> bool:
	return _active


func start_dialogue(payload: Dictionary) -> void:
	var incoming_lines: Array = payload.get("lines", [])
	var selected: Array = []
	for line: Dictionary in incoming_lines:
		if GameState.evaluate_condition(line.get("condition", {}), payload.get("meta", {}).get("interactable_id", "")):
			selected.append(line)
	if selected.is_empty():
		return

	_lines = selected.duplicate(true)
	_line_index = 0
	_choices = (payload.get("choices", []) as Array).duplicate(true)
	_pending_actions = (payload.get("actions", []) as Array).duplicate(true)
	_meta = (payload.get("meta", {}) as Dictionary).duplicate(true)

	_active = true
	_waiting_for_choice = false
	choices_panel.visible = false
	visible = true
	GameState.set_ui_mode(GameConstants.UIMode.DIALOGUE)
	EventBus.dialogue_started.emit()

	_update_stage_badge()
	_show_current_line()


func _update_stage_badge() -> void:
	var meta_type: String = String(_meta.get("type", ""))
	if meta_type == GameConstants.META_TYPE_INTERACTABLE:
		var obj_name: String = String(_meta.get("display_name", ""))
		var idx: int = int(_meta.get("stage_index", 0)) + 1
		var total: int = int(_meta.get("total_stages", 1))
		stage_badge.text = "✦ %s · 调查 %d/%d" % [obj_name, idx, total]
	elif meta_type == GameConstants.META_TYPE_PATH_ACTION:
		var action_name: String = String(_meta.get("action_name", "指令"))
		var target_name: String = String(_meta.get("display_name", ""))
		stage_badge.text = "✦ 地图指令【%s】· %s" % [action_name, target_name]
	elif meta_type == GameConstants.META_TYPE_SKIT:
		stage_badge.text = "✦ 营火小剧场 · 《%s》" % String(_meta.get("title", ""))
	else:
		stage_badge.text = "✦ " + String(_meta.get("title", "剧情事件"))


func _show_current_line() -> void:
	var line: Dictionary = _lines[_line_index]
	var speaker: String = String(line.get("speaker", "旁白"))
	var mood: String = String(line.get("mood", GameConstants.MOOD_NEUTRAL))
	var portrait_key: String = String(line.get("portrait", ""))

	speaker_label.text = speaker
	var mood_tag: String = String(MOOD_LABELS.get(mood, ""))
	mood_label.text = mood_tag
	mood_label.visible = mood_tag != ""
	var expression: String = GameConstants.EXPRESSION_PATH % [portrait_key, mood]
	if portrait_key.is_valid_identifier() and mood in GameConstants.VALID_MOODS and ResourceLoader.exists(expression):
		portrait_rect.texture = DataManager.load_texture(expression)
	else:
		portrait_rect.texture = DataManager.get_portrait_texture(portrait_key)

	text_label.text = String(line.get("text", ""))
	text_label.visible_characters = 0
	_visible_chars_float = 0.0
	_last_sfx_char = 0
	if portrait_key == "raine":
		_current_speaker_sfx = "type_raine"
	elif portrait_key == "hilda":
		_current_speaker_sfx = "type_hilda"
	else:
		_current_speaker_sfx = "type_narrator"
	_is_typing = true
	continue_label.text = "…"


func _process(delta: float) -> void:
	if not _active:
		return
	if _is_typing:
		_visible_chars_float += GameConstants.DIALOGUE_CHARS_PER_SEC * delta
		var target_chars: int = int(_visible_chars_float)
		var total_chars: int = text_label.get_total_character_count()
		if target_chars >= total_chars:
			_finish_typing_current_line()
		else:
			text_label.visible_characters = target_chars
			if target_chars - _last_sfx_char >= 3:
				_last_sfx_char = target_chars
				EventBus.sfx_requested.emit(_current_speaker_sfx, -12.0)
	elif not _waiting_for_choice:
		_blink_time += delta
		continue_label.modulate.a = 0.55 + 0.45 * sin(_blink_time * 5.0)


func _finish_typing_current_line() -> void:
	_is_typing = false
	text_label.visible_characters = -1
	_blink_time = 0.0
	continue_label.modulate.a = 1.0

	var is_last_line: bool = (_line_index >= _lines.size() - 1)
	if is_last_line and not _choices.is_empty():
		_present_choices()
	else:
		continue_label.text = "▼ [Z / Enter] 继续" if not is_last_line else "◆ [Z / Enter] 结束"


func _present_choices() -> void:
	_waiting_for_choice = true
	continue_label.text = "↑↓ 选择 · Z / Enter 确认"
	for child in choices_vbox.get_children():
		child.queue_free()
	_choice_buttons.clear()

	for i in range(_choices.size()):
		var choice_dict: Dictionary = _choices[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(420.0, 44.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = String(choice_dict.get("label", "选项"))
		var idx_copy: int = i
		btn.mouse_entered.connect(func() -> void:
			_selected_choice_idx = idx_copy
			_highlight_choice()
		)
		btn.pressed.connect(func() -> void: _select_choice(idx_copy))
		choices_vbox.add_child(btn)
		_choice_buttons.append(btn)

	choices_panel.visible = true
	_selected_choice_idx = 0
	_highlight_choice()


func _highlight_choice() -> void:
	for i in range(_choice_buttons.size()):
		var btn: Button = _choice_buttons[i]
		var raw_label: String = String((_choices[i] as Dictionary).get("label", "选项"))
		if i == _selected_choice_idx:
			btn.text = "▶  " + raw_label
			btn.theme_type_variation = &"SelectedButton"
		else:
			btn.text = "   " + raw_label
			btn.theme_type_variation = &""


func _select_choice(idx: int) -> void:
	if not _waiting_for_choice or idx < 0 or idx >= _choices.size():
		return
	var chosen: Dictionary = _choices[idx]
	_waiting_for_choice = false
	choices_panel.visible = false
	_choices.clear()

	for eff in chosen.get("actions", []):
		_pending_actions.append(eff)

	var branch_lines: Array = chosen.get("lines", [])
	if branch_lines.is_empty():
		_close_dialogue()
	else:
		_lines = branch_lines.duplicate(true)
		_line_index = 0
		_show_current_line()


func handle_input(event: InputEvent) -> bool:
	if not _active:
		return false

	if _waiting_for_choice:
		if event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
			_selected_choice_idx = (_selected_choice_idx - 1 + _choice_buttons.size()) % _choice_buttons.size()
			_highlight_choice()
			return true
		if event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
			_selected_choice_idx = (_selected_choice_idx + 1) % _choice_buttons.size()
			_highlight_choice()
			return true
		if event.is_action_pressed(GameConstants.ACTION_INTERACT):
			_select_choice(_selected_choice_idx)
			return true
		return true

	if event.is_action_pressed(GameConstants.ACTION_INTERACT) or event.is_action_pressed(GameConstants.ACTION_CANCEL):
		if _is_typing:
			_finish_typing_current_line()
		else:
			_advance_line()
		return true

	return false


func _advance_line() -> void:
	if _line_index < _lines.size() - 1:
		_line_index += 1
		_show_current_line()
	else:
		_close_dialogue()


func _close_dialogue() -> void:
	_active = false
	_waiting_for_choice = false
	visible = false
	choices_panel.visible = false

	var completed_meta: Dictionary = _meta.duplicate(true)
	var actions_to_run: Array = _pending_actions.duplicate(true)
	_meta.clear()
	_pending_actions.clear()

	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)

	var meta_type: String = String(completed_meta.get("type", ""))
	if meta_type == GameConstants.META_TYPE_INTERACTABLE:
		GameState.record_default_inspection(String(completed_meta.get("interactable_id", "")))
	elif meta_type == GameConstants.META_TYPE_SKIT:
		GameState.mark_skit_watched(String(completed_meta.get("skit_id", "")))

	if not actions_to_run.is_empty():
		GameState.apply_actions_batch(actions_to_run)

	EventBus.dialogue_finished.emit(completed_meta)
