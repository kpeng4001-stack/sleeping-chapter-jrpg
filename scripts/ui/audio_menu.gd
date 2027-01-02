class_name AudioMenu
extends ColorRect

signal level_changed(channel: String, value: int)
signal closed(changed: bool)

const LABELS: Dictionary = {"music": "背景音乐", "ambience": "环境声", "effects": "操作与战斗", "dialogue": "对白音效"}

const SPEEDS: Array[String] = ["缓慢", "标准", "快速", "即时"]

@onready var _speed: Button = $Center/Panel/Column/Options/Speed
@onready var _run: Button = $Center/Panel/Column/Options/Run
@onready var _display: Button = $Center/Panel/Column/DisplayOptions/Display
@onready var _shake: Button = $Center/Panel/Column/DisplayOptions/Shake

var text_speed: int = GameConstants.NORMAL_TEXT_SPEED
var running: bool = false
var fullscreen: bool = false
var screen_shake: bool = true
var _selected: int = 0
var _next_preview: int = 0
var _defaults: Dictionary = {}
var _initial: Dictionary = {}
var _previous: Dictionary = {}
var _sliders: Array[HSlider] = []
var _labels: Array[Button] = []
var _values: Array[Label] = []
var _options: Array[Button] = []


func _ready() -> void:
	_options = [_speed, _run, _display, _shake]
	_run.tooltip_text = "按住 Shift 可临时改为走路或奔跑"
	_display.tooltip_text = "F11 或 Alt+Enter 可随时切换全屏"
	_shake.tooltip_text = "控制战斗破防、暴击与剧情震动"
	for idx: int in range(_options.size()):
		var slot: int = GameConstants.AUDIO_CHANNELS.size() + idx
		_options[idx].gui_input.connect(_hover.bind(slot))
		_options[idx].pressed.connect(_change_option.bind(slot, 1))
	$Center/Panel/Column/Buttons/Close.pressed.connect(close)
	$Center/Panel/Column/Buttons/Reset.pressed.connect(_reset)
	EventBus.input_device_changed.connect(_refresh_prompts.unbind(1))
	for channel: String in GameConstants.AUDIO_CHANNELS:
		var row: HBoxContainer = HBoxContainer.new()
		$Center/Panel/Column/Rows.add_child(row)
		var label: Button = Button.new()
		label.focus_mode = Control.FOCUS_NONE
		label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		label.gui_input.connect(_hover.bind(_labels.size()))
		label.pressed.connect(_mute.bind(_labels.size()))
		label.custom_minimum_size.x = 178
		row.add_child(label)
		_labels.append(label)
		var slider: HSlider = HSlider.new()
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size.y = 48
		slider.focus_mode = Control.FOCUS_NONE
		slider.step = 1
		slider.gui_input.connect(_hover.bind(_sliders.size()))
		slider.value_changed.connect(_adjust.bind(_sliders.size()))
		row.add_child(slider)
		_sliders.append(slider)
		var value: Label = Label.new()
		value.custom_minimum_size.x = 86
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		_values.append(value)
	_refresh_prompts()


func _refresh_prompts() -> void:
	var gp: bool = GameState.gamepad_mode
	$Center/Panel/Column/Buttons/Reset.text = "恢复默认  " + InputPrompts.bracket(GameConstants.ACTION_BOOST_DEC, gp)
	$Center/Panel/Column/Buttons/Close.text = "保存并返回  " + InputPrompts.bracket(GameConstants.ACTION_CANCEL, gp)
	$Center/Panel/Column/Controls.text = "↑↓ 选项目   ·   ←→ 调数值   ·   A 静音 / 切换   ·   LB 重置   ·   B 返回" if gp else "↑↓ 选项目   ·   ←→ 调数值   ·   Z 静音 / 切换   ·   F11 全屏   ·   Q 重置   ·   X 返回"
	if visible:
		_select(_selected)


func open(levels: Dictionary, defaults: Dictionary, speed: int, run_mode: bool, full_mode: bool = false, shake_mode: bool = true) -> void:
	text_speed = speed
	running = run_mode
	fullscreen = full_mode
	screen_shake = shake_mode
	_initial = levels
	_defaults = defaults
	_previous = defaults.duplicate()
	for i: int in range(_sliders.size()):
		var channel: String = GameConstants.AUDIO_CHANNELS[i]
		_sliders[i].set_value_no_signal(levels[channel])
	_select(0)
	show()


func sync_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	if visible:
		_refresh_options()


func _entry(index: int) -> Button:
	if index < _labels.size():
		return _labels[index]
	return _options[index - _labels.size()]


func _hover(event: InputEvent, index: int) -> void:
	if index != _selected and event is InputEventMouseMotion and not event.relative.is_zero_approx() and event.button_mask == 0:
		_select(index)


func _select(index: int) -> void:
	var previous: int = _selected
	_selected = wrapi(index, 0, _sliders.size() + _options.size())
	AtlasMotion.focus(_entry(previous), _entry(_selected))
	for i: int in range(_labels.size()):
		_labels[i].text = LABELS[GameConstants.AUDIO_CHANNELS[i]]
		var ok: String = InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)
		_labels[i].tooltip_text = "静音  " + ok if _sliders[i].value else "恢复音量  " + ok
		_labels[i].theme_type_variation = &"OrderChosen" if i == _selected else &"LedgerEntry"
		_values[i].text = "%d%%" % int(_sliders[i].value) if _sliders[i].value else "静音"
	_refresh_options()


func _refresh_options() -> void:
	_speed.text = "对白速度    ◀ %s ▶" % SPEEDS[text_speed]
	_run.text = "平时移动    ◀ %s ▶" % ("奔跑" if running else "步行")
	_display.text = "画面显示    ◀ %s ▶" % ("全屏" if fullscreen else "窗口")
	_shake.text = "画面震动    ◀ %s ▶" % ("开启" if screen_shake else "关闭")
	for idx: int in range(_options.size()):
		_options[idx].theme_type_variation = &"OrderChosen" if _selected == _sliders.size() + idx else &""
	_speed.tooltip_text = "切换到%s  %s" % [SPEEDS[(text_speed + 1) % SPEEDS.size()], InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)]


func _mute(index: int) -> void:
	var slider: HSlider = _sliders[index]
	var channel: String = GameConstants.AUDIO_CHANNELS[index]
	if slider.value > 0:
		_previous[channel] = slider.value
		slider.value = 0
	else:
		slider.value = _previous[channel]


func _change_option(index: int, delta: int) -> void:
	match index - _sliders.size():
		0:
			text_speed = wrapi(text_speed + delta, 0, SPEEDS.size())
		1:
			running = not running
		2:
			fullscreen = not fullscreen
		3:
			screen_shake = not screen_shake
	_select(index)


func _adjust(value: float, index: int) -> void:
	var channel: String = GameConstants.AUDIO_CHANNELS[index]
	_select(index)
	level_changed.emit(channel, int(value))
	if channel not in ["effects", "dialogue"] or Time.get_ticks_msec() < _next_preview:
		return
	_next_preview = Time.get_ticks_msec() + 100
	if channel == "effects":
		EventBus.sfx_requested.emit("cursor", -7.0)
	elif channel == "dialogue":
		EventBus.sfx_requested.emit("type_raine", -12.0)


func _reset() -> void:
	text_speed = GameConstants.NORMAL_TEXT_SPEED
	running = false
	fullscreen = false
	screen_shake = true
	_previous = _defaults.duplicate()
	for i: int in range(_sliders.size()):
		_sliders[i].value = _defaults[GameConstants.AUDIO_CHANNELS[i]]
	_select(0)


func close() -> void:
	var changed: bool = false
	for i: int in range(_sliders.size()):
		if int(_sliders[i].value) != int(_initial[GameConstants.AUDIO_CHANNELS[i]]):
			changed = true
	hide()
	closed.emit(changed)


func over_slider(point: Vector2) -> bool:
	for slider: HSlider in _sliders:
		if slider.get_global_rect().has_point(point):
			return true
	return false


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_CANCEL) or event.is_action_pressed(GameConstants.ACTION_AUDIO_MENU) or event.is_action_pressed(GameConstants.ACTION_OPEN_JOURNAL):
		close()
		return
	var vertical: int = int(event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN)) - int(event.is_action_pressed(GameConstants.ACTION_MOVE_UP))
	var delta: int = int(event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT, true)) - int(event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT, true))
	if vertical != 0:
		_select(_selected + vertical)
	elif event.is_action_pressed(GameConstants.ACTION_BOOST_DEC):
		_reset()
	elif _selected >= _sliders.size():
		if delta != 0 or event.is_action_pressed(GameConstants.ACTION_INTERACT):
			_change_option(_selected, -1 if delta < 0 else 1)
	elif delta != 0:
		_sliders[_selected].value += delta * 5
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_mute(_selected)
