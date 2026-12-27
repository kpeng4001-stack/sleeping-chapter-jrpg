class_name BattlePrimer
extends Control

const Menu = GameConstants.BattleMenu
const MARKS := {"weakness": &"guard", "break": &"broken", "boost": &"bp"}
const PIN := preload("res://assets/sprites/ui/atlas_pin.svg")

@onready var heading: Label = $Heading
@onready var body: Label = $Body

var topic: String = ""
var _tips: Dictionary = {}
var _turns: int = 0
var _follow_up: String = ""


func _ready() -> void:
	$Fold.pressed.connect(fold)


func begin(tips: Dictionary) -> void:
	hide()
	_tips = tips
	topic = ""
	_turns = 0
	_follow_up = ""


func fold() -> void:
	if visible:
		begin({})
		EventBus.sfx_requested.emit("page_turn", -8.0)


func resolve(friendly: bool) -> void:
	if _tips.is_empty():
		return
	_select("")
	if friendly:
		_turns += 1
	if _turns >= 3:
		begin({})


func prepare(battle: BattleEngine) -> void:
	if _tips.is_empty() or _turns != 1:
		return
	_follow_up = "weakness"
	for unit: Dictionary in battle.result().units:
		if unit.enemy and unit.hp > 0 and unit.shield == 0:
			_follow_up = "break"
			break


func preview(menu: GameConstants.BattleMenu, attack: bool, bp: int, spent: int) -> void:
	if _tips.is_empty():
		return
	var id: String = ""
	if _turns == 0:
		match menu:
			Menu.COMMAND:
				id = "commands"
			Menu.SKILL:
				id = "skills"
			Menu.ITEM:
				id = "items"
			Menu.TARGET:
				id = "target"
	elif menu == Menu.COMMAND and _turns == 1:
		id = _follow_up
	elif menu == Menu.COMMAND and _turns == 2 and attack and bp > 0 and spent == 0:
		id = "boost"
	_select(id)


func _select(id: String) -> void:
	if visible and topic == id:
		return
	if visible:
		_tips.erase(topic)
	hide()
	topic = ""
	if not _tips.has(id):
		return
	topic = id
	heading.text = _tips[id][0]
	body.text = _tips[id][1]
	$Symbol.texture = get_theme_icon(MARKS[id], &"Combat") if MARKS.has(id) else PIN
	show()
