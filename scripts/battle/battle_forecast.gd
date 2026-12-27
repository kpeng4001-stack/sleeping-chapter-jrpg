class_name BattleForecast
extends Control

var _title: Label
var _names: Label
var _values: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(38, 122)
	size = Vector2(264, 162)
	_title = _column("Title", HORIZONTAL_ALIGNMENT_CENTER, 0, 264)
	_title.theme_type_variation = &"InkTitle"
	_title.position.y = 0
	_title.size.y = 30
	_names = _column("Names", HORIZONTAL_ALIGNMENT_LEFT, 0, 146)
	_values = _column("Values", HORIZONTAL_ALIGNMENT_RIGHT, 146, 118)
	hide()


func _column(id: String, alignment: HorizontalAlignment, x: int, width: int) -> Label:
	var column := Label.new()
	column.name = id
	column.position = Vector2(x, 42)
	column.size = Vector2(width, 116)
	column.horizontal_alignment = alignment
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.theme_type_variation = &"InkNote"
	column.add_theme_font_size_override("font_size", 19)
	column.add_theme_constant_override("line_spacing", 13)
	add_child(column)
	return column


func shields(battle: BattleEngine, cast: BattleCast) -> void:
	_layout(1, 146)
	var foes: PackedStringArray = []
	var changes: PackedStringArray = []
	for slot: int in cast.shield_losses:
		var remaining: int = battle.unit(slot).shield
		var points: int = cast.shield_losses[slot]
		foes.append(cast.display_name(slot))
		if remaining == 0:
			changes.append("已破防")
		elif points == 0:
			changes.append("无已知匹配")
		else:
			var change: String = "%d → %d" % [remaining, remaining - points]
			changes.append(change + "  破防" if remaining == points else change)
	_present("预计削盾", foes, changes)


func _layout(rows: int, column: int) -> void:
	position.y = 122 + (rows - 1) * 48
	size.y = 162 - (rows - 1) * 48
	_names.size = Vector2(column, size.y - 42)
	_values.position.x = column
	_values.size = Vector2(size.x - column, size.y - 42)


func recovery(cast: BattleCast, gains: Dictionary, choices: int) -> bool:
	_layout(choices, 82)
	var recipients: PackedStringArray = []
	var changes: PackedStringArray = []
	var useful: bool = false
	for slot: int in gains:
		var gain: Dictionary = gains[slot]
		recipients.append(cast.display_name(slot))
		var value: String = "+%d HP" % gain.hp if gain.hp > 0 else "HP 已满"
		if gain.barrier > 0:
			value += "   护盾 +%d" % gain.barrier
		changes.append(value)
		useful = useful or gain.hp > 0 or gain.barrier > 0
	_present("预计回复", recipients, changes)
	return useful


func _present(title: String, recipients: PackedStringArray, changes: PackedStringArray) -> void:
	_title.text = title
	_names.text = "\n".join(recipients)
	_values.text = "\n".join(changes)
	visible = not recipients.is_empty()
