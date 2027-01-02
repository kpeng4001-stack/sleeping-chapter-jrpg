class_name DialogueBox
extends Control

@onready var register: Passbook = Passbook.new()
@onready var log_overlay: DialogueLog = DialogueLog.new()
var text_speed: int = GameConstants.NORMAL_TEXT_SPEED

@onready var survey: BridgeSurvey = $BridgeSurvey
@onready var exhibit: AtticExhibit = $AtticExhibit
@onready var box_panel: PanelContainer = $BoxPanel
@onready var speaker_panel: PanelContainer = $SpeakerPanel
@onready var speaker_label: Label = $SpeakerPanel/SpeakerLabel
@onready var portrait_rect: TextureRect = $Bust
@onready var _left_margin: Control = $BoxPanel/ContentHBox/LeftMargin
@onready var _right_margin: Control = $BoxPanel/ContentHBox/RightMargin
@onready var _header_row: HBoxContainer = $BoxPanel/ContentHBox/TextVBox/HeaderRow
@onready var stage_badge: Label = $BoxPanel/ContentHBox/TextVBox/HeaderRow/StageBadge
@onready var _body: Control = $BoxPanel/ContentHBox/TextVBox/Body
@onready var text_label: RichTextLabel = $BoxPanel/ContentHBox/TextVBox/Body/DialogueText
@onready var _page_label: Label = $BoxPanel/ContentHBox/TextVBox/FooterRow/Page
@onready var _history_btn: Button = $BoxPanel/ContentHBox/TextVBox/FooterRow/HistoryButton
@onready var continue_label: Label = $BoxPanel/ContentHBox/TextVBox/FooterRow/ContinueHint
@onready var choice_detail: PanelContainer = $ChoiceDetail
@onready var close_up: TextureRect = $ChoiceDetail/CloseUp
@onready var choices_panel: PanelContainer = $ChoicesPanel
@onready var _choices_origin: Rect2 = choices_panel.get_rect()
@onready var choices_vbox: VBoxContainer = $ChoicesPanel/ChoicesVBox

var _active: bool = false
var _lines: Array = []
var _sketch: String = ""
var _sketch_age: float
var _memory := MemoryArt.new()
var _line_index: int = 0
var _choices: Array = []
var _pending_actions: Array = []
var _meta: Dictionary = {}

var _visible_chars_float: float = 0.0
var _type_elapsed: float = 0.0
var _pause_remaining: float = 0.0
var _plain_text: String = ""
var _cue_position: int = -1
var _current_speaker_sfx: String = "type_narrator"
var _is_typing: bool = false
var _waiting_for_choice: bool = false
var _choice_buttons: Array[Button] = []
var _selected_choice_idx: int = 0
var _blink_time: float = 0.0
var _last_portrait_key: String = ""
var _portrait_base_y: float = 0.0
var _portrait_tween: Tween


func _ready() -> void:
	visible = false
	_portrait_base_y = portrait_rect.position.y
	_body.resized.connect(_balance_lines)
	choices_panel.visible = false
	_history_btn.pressed.connect(open_log)
	add_child(register)
	register.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	register.mouse_filter = Control.MOUSE_FILTER_IGNORE
	register.turned.connect(_advance_line)
	add_child(log_overlay)
	survey.located.connect(_advance_line)
	exhibit.completed.connect(_advance_line)
	EventBus.dialogue_requested.connect(start_dialogue)
	EventBus.input_device_changed.connect(_refresh_prompts.unbind(1))
	_refresh_prompts()


func is_dialogue_active() -> bool:
	return _active


func is_log_open() -> bool:
	return log_overlay != null and log_overlay.is_open()


func can_open_log() -> bool:
	return _active and log_overlay != null and log_overlay.count() > 0 and not register.visible and not exhibit.visible and not survey.selecting


func open_log() -> void:
	if can_open_log():
		log_overlay.open()


func close_log() -> void:
	if is_log_open():
		log_overlay.close()


func clear_history() -> void:
	if log_overlay != null:
		log_overlay.clear()


func over_history_button(point: Vector2) -> bool:
	return _history_btn.is_visible_in_tree() and _history_btn.get_global_rect().has_point(point)


func start_dialogue(payload: Dictionary) -> void:
	if _active or not GameState.can_player_move():
		return
	var incoming_lines: Array = payload.get("lines", [])
	var selected: Array = []
	for line: Dictionary in incoming_lines:
		if "requires_skit" in line and line.requires_skit not in GameState.unlocked_skits:
			continue
		if "requires_book" in line and line.requires_book not in GameState.unlocked_books:
			continue
		if GameState.evaluate_condition(line.get("condition", {}), payload.get("meta", {}).get("interactable_id", "")):
			selected.append(line)
	if selected.is_empty():
		return

	survey.fold()
	exhibit.dismiss()
	register.dismiss()
	close_log()
	_last_portrait_key = ""
	close_up.texture = payload.get("choice_detail")
	choice_detail.visible = false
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
	EventBus.dialogue_started.emit(payload)
	if _meta.get("type") in [GameConstants.META_TYPE_INTERACTABLE, GameConstants.META_TYPE_PATH_ACTION] and not _lines[0].has("sfx"):
		EventBus.sfx_requested.emit("confirm", -10.0)

	_update_stage_badge()
	_show_current_line()


func _draw() -> void:
	if not _active:
		return
	if _line_index == 0 and _meta.get("dialogue_id", "") == GameConstants.INTRO_DIALOGUE_ID:
		draw_style_box(get_theme_stylebox("panel", "HudPanel"), Rect2(18, 12, 442, 96))
		draw_string(get_theme_font("font", "InkTitle"), Vector2(136, 53), _meta.get("title", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("ffe39c"))
		draw_string(get_theme_font("font", "Label"), Vector2(137, 83), DataManager.rooms[GameState.current_room_id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("fff4d5"))
	if _sketch == "roll":
		Postmark.keepsake(self, _sketch_age)
		return
	if _sketch == "home":
		_memory.recall(self, _sketch_age)
		return
	if not _lines[_line_index].has("paper"):
		return
	var paper: Array = _lines[_line_index].paper
	draw_style_box(get_theme_stylebox("panel", "Folio"), Rect2(161, 42, 758, 214))
	if not _sketch.is_empty():
		Postmark.paint(self, _sketch, _sketch_age)
	for i: int in paper.size():
		draw_string(get_theme_font("font", "InkTitle"), Vector2(225, 111 + i * 47), paper[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("933b21") if i == 0 else Color("473024"))


func _update_stage_badge() -> void:
	var meta_type: String = String(_meta.get("type", ""))
	if _meta.get("dialogue_id", "") == GameConstants.INTRO_DIALOGUE_ID:
		stage_badge.text = ""
	elif meta_type == GameConstants.META_TYPE_INTERACTABLE:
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
		stage_badge.text = String(_meta.get("title", ""))
	_header_row.visible = not stage_badge.text.is_empty()


func _show_portrait(key: String, mood: String, speaker: String, alias_name: String, raw_text: String) -> void:
	var face: Texture2D = DataManager.get_portrait_texture(key, mood)
	var person: bool = face != null and face.resource_path != GameConstants.DEFAULT_PORTRAIT_PATH
	var display_name: String = alias_name if not alias_name.is_empty() else speaker
	var narration: bool = not person and (display_name.is_empty() or display_name == "旁白")
	var ally: bool = person and key.get_file().get_basename() in GameState.party_ids
	var multiline: bool = raw_text.count("\n") >= 2
	portrait_rect.visible = person
	portrait_rect.texture = face if person else null
	portrait_rect.flip_h = person and not ally
	if person and key != _last_portrait_key:
		if _portrait_tween != null and _portrait_tween.is_valid():
			_portrait_tween.kill()
		portrait_rect.position.y = _portrait_base_y
		portrait_rect.modulate.a = 1.0
		_portrait_tween = portrait_rect.create_tween().set_parallel(true)
		_portrait_tween.tween_property(portrait_rect, "position:y", _portrait_base_y, 0.13).from(_portrait_base_y + 8.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_portrait_tween.tween_property(portrait_rect, "modulate:a", 1.0, 0.11).from(0.72)
	elif not person:
		if _portrait_tween != null and _portrait_tween.is_valid():
			_portrait_tween.kill()
		portrait_rect.position.y = _portrait_base_y
		portrait_rect.modulate.a = 1.0
	_last_portrait_key = key if person else ""
	text_label.theme_type_variation = &"NarrationBodyText" if narration else &"DialogueBodyText"
	text_label.offset_top = 0.0
	if person:
		box_panel.offset_left = 40.0
		box_panel.offset_right = -40.0
		box_panel.offset_top = -258.0
		_left_margin.visible = true
		_left_margin.custom_minimum_size.x = 262.0 if ally else 4.0
		_right_margin.visible = not ally
		_right_margin.custom_minimum_size.x = 244.0
		portrait_rect.position.x = 36.0 if ally else size.x - portrait_rect.size.x - 36.0
		speaker_label.text = display_name
		speaker_panel.visible = true
		speaker_panel.reset_size()
		speaker_panel.size.x = maxf(260.0, speaker_panel.get_combined_minimum_size().x)
		speaker_panel.position = Vector2(portrait_rect.get_rect().get_center().x - speaker_panel.size.x * 0.5, portrait_rect.get_rect().end.y - 22.0)
	elif narration:
		box_panel.offset_left = 116.0
		box_panel.offset_right = -116.0
		if multiline:
			box_panel.offset_top = -244.0 if _header_row.visible else -220.0
		else:
			box_panel.offset_top = -222.0 if _header_row.visible else -200.0
			text_label.offset_top = 4.0 if _header_row.visible else 8.0
		_left_margin.visible = true
		_left_margin.custom_minimum_size.x = 24.0
		_right_margin.visible = true
		_right_margin.custom_minimum_size.x = 16.0
		speaker_label.text = ""
		speaker_panel.visible = false
	else:
		box_panel.offset_left = 76.0
		box_panel.offset_right = -76.0
		box_panel.offset_top = -230.0 if not multiline else -240.0
		_left_margin.visible = true
		_left_margin.custom_minimum_size.x = 20.0
		_right_margin.visible = true
		_right_margin.custom_minimum_size.x = 12.0
		speaker_label.text = display_name
		speaker_panel.visible = true
		speaker_panel.reset_size()
		speaker_panel.size.x = maxf(236.0, speaker_panel.get_combined_minimum_size().x)
		speaker_panel.position = Vector2(box_panel.offset_left + 24.0, size.y + box_panel.offset_top - 42.0)


func _refresh_prompts() -> void:
	var gp: bool = GameState.gamepad_mode
	_history_btn.text = "记录 " + InputPrompts.bracket(GameConstants.ACTION_DIALOGUE_LOG, gp)
	_history_btn.tooltip_text = "查看近期对白记录  R3" if gp else "查看近期对白记录  L / 滚轮向上"
	if not _active or _lines.is_empty():
		return
	var line: Dictionary = _lines[_line_index]
	var ok: String = InputPrompts.key(GameConstants.ACTION_INTERACT, gp)
	var cancel: String = InputPrompts.key(GameConstants.ACTION_CANCEL, gp)
	if line.has("exhibit"):
		continue_label.text = "← → 检视　%s 确认　%s 收起" % [ok, cancel]
	elif line.has("bridge_survey"):
		continue_label.text = "← → 移笔　%s 选址　%s 提示" % [ok, cancel]
	elif not _is_typing and not _waiting_for_choice:
		if survey.drawing:
			continue_label.text = "%s　沿着黄窗旁的折痕收好图" % (ok if gp else "Z / 点击")
		elif survey.tracing == 2:
			continue_label.text = "%s　松开纸角，画在原图上" % (ok if gp else "Z / 点击")
		elif _line_index == 0 and _meta.get("dialogue_id", "") == GameConstants.INTRO_DIALOGUE_ID:
			continue_label.text = "A 继续" if gp else "Z / Enter 或点击继续"


func _show_current_line() -> void:
	queue_redraw()
	var line: Dictionary = _lines[_line_index]
	var next_sketch: String = line.get("sketch", "")
	if _line_index == 0 or next_sketch != "roll" or _sketch != next_sketch:
		_sketch_age = 0.0
	_sketch = next_sketch
	if line.has("motion"):
		EventBus.stage_motion.emit(line.motion)
	var cue: Dictionary = {}
	for key: String in ["emote", "face", "shake", "show_variant"]:
		if line.has(key):
			cue[key] = line[key]
	EventBus.stage_cue.emit(cue)
	var speaker: String = String(line.get("speaker", "旁白"))
	var alias_name: String = String(line.get("alias", ""))
	var mood: String = String(line.get("mood", GameConstants.MOOD_NEUTRAL))
	var portrait_key: String = String(line.get("portrait", ""))
	var sentence: String = line.get("text", "")

	_show_portrait(portrait_key, mood, speaker, alias_name, sentence)

	var emphasis: String = line.get("emphasis", "")
	if not emphasis.is_empty():
		var marked: String = "[color=#922e14][b]%s[/b][/color]" % emphasis
		sentence = sentence.replace(emphasis, marked)
	text_label.text = sentence
	text_label.visible_characters = 0
	_visible_chars_float = 0.0
	_plain_text = text_label.get_parsed_text()
	_balance_lines()
	var logged_speaker: String = alias_name if not alias_name.is_empty() else ("" if speaker == "旁白" else speaker)
	var logged_party: bool = portrait_key.get_file().get_basename() in GameState.party_ids
	log_overlay.record(stage_badge.text, logged_speaker, _plain_text, logged_party)
	_history_btn.visible = not line.has("register") and not line.has("exhibit") and not line.has("bridge_survey") and log_overlay.count() > 0
	_cue_position = -1
	if line.has("sfx"):
		_cue_position = _plain_text.find(line.sfx_at) + 1 if line.has("sfx_at") else 0
		_play_line_cue(0)
	_pause_remaining = float(line.get("pause", 0.0))
	_type_elapsed = 0.0
	var voice_id: String = portrait_key.get_file().get_basename()
	if voice_id in ["raine", "noah", "finn", "tov", "amu"]:
		_current_speaker_sfx = "type_raine"
	elif voice_id in ["hilda", "mia", "lina", "mira", "fina"]:
		_current_speaker_sfx = "type_hilda"
	else:
		_current_speaker_sfx = "type_narrator"
	_is_typing = true
	_page_label.text = ""
	continue_label.text = ""
	if line.has("register"):
		register.open(line.register)
		_finish_typing_current_line()
		continue_label.text = "西境关口　·　过路簿"
	elif line.has("exhibit"):
		exhibit.open(line.exhibit)
		_finish_typing_current_line()
		_refresh_prompts()
	elif line.has("bridge_survey"):
		survey.unfold(line.bridge_survey)
		_finish_typing_current_line()
		_refresh_prompts()
	elif is_zero_approx(GameConstants.TEXT_SPEED_FACTORS[text_speed]):
		_finish_typing_current_line()


func _balance_lines() -> void:
	text_label.offset_right = 0.0
	var length: int = text_label.get_total_character_count()
	if length <= 5 or text_label.size.x <= 0.0 or _plain_text.contains("\n"):
		return
	if text_label.get_character_line(length - 1) == text_label.get_character_line(length - 5):
		return
	var em: int = text_label.get_theme_font_size("normal_font_size")
	if text_label.get_line_count() == 2 and length == _plain_text.length():
		var font: Font = text_label.get_theme_font("normal_font")
		for split: int in range(ceili(length * 0.5), length - 4):
			if not _plain_text[split - 1] in "，。？！；：、":
				continue
			var width: float = font.get_string_size(_plain_text.left(split), HORIZONTAL_ALIGNMENT_LEFT, -1, em).x
			text_label.offset_right = minf(0.0, width + em * 0.25 - _body.size.x)
			if text_label.get_line_count() == 2 and text_label.get_character_line(split - 1) == 0 and text_label.get_character_line(split) == 1:
				return
	text_label.offset_right = -6.0 * em
	if text_label.get_content_height() > text_label.size.y:
		text_label.offset_right = 0.0


func _process(delta: float) -> void:
	if not _active or is_log_open():
		return
	if not _sketch.is_empty() and _sketch_age < 0.32:
		_sketch_age += delta
		queue_redraw()
	if _is_typing:
		_advance_text(delta)
	elif not _waiting_for_choice:
		_blink_time += delta
		var wave: float = sin(_blink_time * 3.6)
		continue_label.modulate.a = 0.84 + 0.16 * wave
		continue_label.position.y = roundf(wave * 1.5)


func _advance_text(delta: float) -> void:
	_type_elapsed += delta
	var waiting: float = minf(_pause_remaining, delta)
	_pause_remaining -= waiting
	var speed: float = GameConstants.TEXT_SPEED_FACTORS[text_speed]
	_visible_chars_float += GameConstants.DIALOGUE_CHARS_PER_SEC * speed * (delta - waiting)
	var previous: int = text_label.visible_characters
	var target: int = mini(int(_visible_chars_float), _plain_text.length())
	if target <= previous:
		if _plain_text.is_empty():
			_finish_typing_current_line()
		return
	var punctuation: String = "，、。！？；：…"
	for i: int in range(previous, target):
		if _plain_text[i] in punctuation and i + 1 < _plain_text.length() and _plain_text[i + 1] not in punctuation:
			target = i + 1
			_visible_chars_float = float(target)
			_pause_remaining = float(DataManager.audio.clause_pause) / speed
			break
	if target >= _plain_text.length():
		_finish_typing_current_line()
		return
	text_label.visible_characters = target
	_play_line_cue(target)
	if _lines[_line_index].has("sfx") or _type_elapsed < float(DataManager.audio.typing_interval):
		return
	var glyph: String = _plain_text[target - 1]
	if glyph not in punctuation and not glyph.strip_edges().is_empty():
		_type_elapsed = 0.0
		EventBus.sfx_requested.emit(_current_speaker_sfx, -12.0)


func _play_line_cue(visible_count: int) -> void:
	if _cue_position < 0 or visible_count < _cue_position:
		return
	_cue_position = -1
	var line: Dictionary = _lines[_line_index]
	EventBus.sfx_requested.emit(line.sfx, float(line.get("sfx_db", -3.0)))


func _finish_typing_current_line() -> void:
	_play_line_cue(_plain_text.length())
	_is_typing = false
	_pause_remaining = 0.0
	text_label.visible_characters = -1
	_blink_time = 0.0
	continue_label.modulate.a = 1.0
	continue_label.position.y = 0.0

	if survey.tracing == 2 and not survey.drawing:
		continue_label.text = "A　松开纸角，画在原图上" if GameState.gamepad_mode else "Z / 点击　松开纸角，画在原图上"
		return
	var is_last_line: bool = (_line_index >= _lines.size() - 1)
	if is_last_line and not _choices.is_empty():
		_present_choices()
	else:
		_page_label.text = "◆   %d / %d" % [_line_index + 1, _lines.size()] if _lines.size() > 1 else ""
		if _line_index == 0 and _meta.get("dialogue_id", "") == GameConstants.INTRO_DIALOGUE_ID:
			continue_label.text = "A 继续" if GameState.gamepad_mode else "Z / Enter 或点击继续"
		elif not is_last_line:
			continue_label.text = "▼  继续"
		elif _meta.get("has_next_scene", false):
			continue_label.text = "▼  下一幕"
		else:
			continue_label.text = "◆  结束"


func _can_leave_detail() -> bool:
	if not choice_detail.visible or _choices.is_empty() or not _pending_actions.is_empty():
		return false
	var last: Dictionary = _choices.back()
	return last.get("lines", []).is_empty() and last.get("actions", []).is_empty()


func _present_choices() -> void:
	_waiting_for_choice = true
	continue_label.text = ""
	for child in choices_vbox.get_children():
		choices_vbox.remove_child(child)
		child.queue_free()
	_choice_buttons.clear()

	for i in range(_choices.size()):
		var choice_dict: Dictionary = _choices[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(420.0, 48.0)
		btn.add_theme_font_size_override("font_size", 20)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.theme_type_variation = &"IconOrder"
		btn.gui_input.connect(_hover_choice.bind(i))
		btn.pressed.connect(_select_choice.bind(i))
		choices_vbox.add_child(btn)
		btn.text = String(choice_dict.get("label", "选项"))
		_choice_buttons.append(btn)

	choice_detail.visible = close_up.texture != null
	choices_panel.visible = true
	if choice_detail.visible:
		choices_panel.position.y = choice_detail.position.y
		choices_panel.size.y = choice_detail.size.y
	else:
		choices_panel.position = _choices_origin.position
		choices_panel.size = _choices_origin.size
		choices_panel.size.y = maxf(choices_panel.size.y, choices_vbox.get_combined_minimum_size().y + choices_panel.get_theme_stylebox("panel").get_minimum_size().y)
		var box_top: float = size.y + box_panel.offset_top
		var bottom: float = portrait_rect.position.y if portrait_rect.flip_h else box_top
		var leave_stage_clear: bool = (_meta.has("milestone") or _meta.has("morning")) and not _lines[_line_index].has("paper")
		choices_panel.position.y = 46.0 if leave_stage_clear else bottom - choices_panel.size.y - 16.0
	_selected_choice_idx = 0
	_choice_buttons[0].theme_type_variation = &"IconChosen"


func _hover_choice(event: InputEvent, index: int) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		_focus_choice(index)


func _focus_choice(index: int) -> void:
	var next: int = wrapi(index, 0, _choice_buttons.size())
	if next == _selected_choice_idx:
		return
	var previous: Button = _choice_buttons[_selected_choice_idx]
	var current: Button = _choice_buttons[next]
	_selected_choice_idx = next
	previous.theme_type_variation = &"IconOrder"
	current.theme_type_variation = &"IconChosen"
	AtlasMotion.focus(previous, current)
	EventBus.sfx_requested.emit("cursor", -10.0)


func _select_choice(idx: int) -> void:
	if not _waiting_for_choice or idx < 0 or idx >= _choices.size():
		return
	var chosen: Dictionary = _choices[idx]
	_waiting_for_choice = false
	choices_panel.visible = false
	choice_detail.visible = false
	_choices.clear()

	for eff: Dictionary in chosen.get("actions", []):
		_pending_actions.append(eff)
	if _meta.has("milestone") and not _pending_actions.any(func(effect: Dictionary) -> bool:
		return effect.type == GameConstants.EFFECT_SET_FLAG and DataManager.story_steps.has(effect.key)
	):
		_meta.erase("milestone")

	var branch_lines: Array = chosen.get("lines", [])
	if branch_lines.is_empty():
		_close_dialogue()
	else:
		_lines = branch_lines.duplicate(true)
		_line_index = 0
		_show_current_line()


func click_text() -> void:
	if is_log_open():
		return
	if register.visible:
		register.confirm()
		return
	if exhibit.visible or survey.selecting:
		return
	if _active and not _waiting_for_choice:
		if _is_typing:
			_finish_typing_current_line()
		else:
			_advance_line()


func handle_input(event: InputEvent) -> bool:
	if not _active:
		return false

	if is_log_open():
		return log_overlay.handle_input(event)

	if register.visible:
		if event.is_action_pressed(GameConstants.ACTION_INTERACT):
			register.confirm()
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
			register.select(int(event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT)))
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			register.pick(event.position)
		elif event is InputEventMouseMotion and not event.relative.is_zero_approx():
			register.pick(event.position, false)
		return true
	if exhibit.visible:
		exhibit.handle_input(event)
		return true
	if survey.selecting:
		survey.handle_input(event)
		return true
	if event.is_action_pressed(GameConstants.ACTION_DIALOGUE_LOG):
		open_log()
		return true

	if _waiting_for_choice:
		if event.is_action_pressed(GameConstants.ACTION_CANCEL) and _can_leave_detail():
			_select_choice(_choices.size() - 1)
			return true
		if event.is_action_pressed(GameConstants.ACTION_MOVE_UP):
			_focus_choice(_selected_choice_idx - 1)
			return true
		if event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
			_focus_choice(_selected_choice_idx + 1)
			return true
		if event.is_action_pressed(GameConstants.ACTION_INTERACT):
			_select_choice(_selected_choice_idx)
			return true
		return true

	if event.is_action_pressed(GameConstants.ACTION_INTERACT) or event.is_action_pressed(GameConstants.ACTION_CANCEL):
		click_text()
		return true

	return false


func _advance_line() -> void:
	if survey.drawing:
		survey.fold()
	elif survey.tracing == 2:
		survey.ink()
		continue_label.text = "A　沿着黄窗旁的折痕收好图" if GameState.gamepad_mode else "Z / 点击　沿着黄窗旁的折痕收好图"
		return
	elif survey.tracing == 1 and not _lines[_line_index].has("bridge_survey"):
		survey.lift_sheet()
	if _line_index < _lines.size() - 1:
		_line_index += 1
		_show_current_line()
	else:
		_close_dialogue()


func _close_dialogue() -> void:
	if not _active:
		return
	_active = false
	_waiting_for_choice = false
	close_log()
	if _portrait_tween != null and _portrait_tween.is_valid():
		_portrait_tween.kill()
	portrait_rect.position.y = _portrait_base_y
	portrait_rect.modulate.a = 1.0
	_last_portrait_key = ""
	visible = false
	choices_panel.visible = false

	var completed_meta: Dictionary = _meta.duplicate(true)
	var actions_to_run: Array = _pending_actions.duplicate(true)
	_meta.clear()
	_pending_actions.clear()

	var meta_type: String = String(completed_meta.get("type", ""))
	if meta_type == GameConstants.META_TYPE_INTERACTABLE:
		GameState.record_default_inspection(String(completed_meta.get("interactable_id", "")))
	elif meta_type == GameConstants.META_TYPE_SKIT:
		GameState.mark_skit_watched(String(completed_meta.get("skit_id", "")))

	if not actions_to_run.is_empty():
		GameState.apply_actions_batch(actions_to_run)

	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	EventBus.stage_cue.emit({})
	EventBus.dialogue_finished.emit(completed_meta)
