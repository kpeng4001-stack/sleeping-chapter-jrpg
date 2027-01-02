extends RefCounted

var _check: Callable
var _ui: BattleUI
var _cues: Array[String] = []


func run(parent: Node, check: Callable) -> void:
	_check = check
	await _test_fading_impact(parent)
	GameState.reset_new_game()
	_ui = preload("res://scenes/battle/battle_scene.tscn").instantiate()
	_ui.theme = preload("res://assets/themes/jrpg_theme.tres")
	parent.add_child(_ui)
	EventBus.sfx_requested.connect(_listen)
	_test_meters()
	_test_fields()
	_test_stance()
	_test_double_shot()
	_test_charged_attack()
	_test_sweep()
	_test_footwork()
	_test_course_moves()
	_test_enemy_moves()
	_test_support()
	_test_impact_polish()
	_test_ex_commands()
	_test_boss_presentation_and_ex_ink()
	EventBus.sfx_requested.disconnect(_listen)
	_ui.queue_free()
	await parent.get_tree().process_frame
	GameState.reset_new_game()


func _test_fading_impact(parent: Node) -> void:
	var ink := BattleInk.new()
	parent.add_child(ink)
	var hit: Dictionary = {"damage": 1, "weak": false, "critical": false, "break": false}
	ink.prepare(Vector2.ZERO, Vector2(900, 640), hit, "", "", 0, false, 0, 0.0)
	ink.sample(0.11811)
	await parent.get_tree().process_frame
	await parent.get_tree().process_frame
	_check.call(ink.is_visible_in_tree(), "Impact remains visible while its subpixel rays fade")
	_check.call(ink._critical_flash() == 0.0, "Ordinary hits skip the compass flare")
	hit.critical = true
	ink.prepare(Vector2.ZERO, Vector2(900, 640), hit, "bow", "wind", 1, false, 0, 0.15)
	ink.sample(0.14)
	_check.call(ink._critical_flash() == 0.0, "Critical waits for impact")
	ink.sample(0.19)
	_check.call(ink._critical_flash() > 0.8, "Critical flashes on contact")
	await parent.get_tree().process_frame
	ink.sample(0.36)
	_check.call(ink._critical_flash() == 0.0, "No lingering critical glare")
	var hues: Dictionary = {}
	for effect: Dictionary in [{"heal_hp": 10}, {"heal_sp": 2}, {"status": "守约"}]:
		ink.prepare(Vector2.ZERO, Vector2(190, 240), effect, "", "", 0, false, 0, 0.13)
		ink.sample(0.32)
		hues[ink._support_color()] = true
		await parent.get_tree().process_frame
		ink.sample(0.62)
		_check.call(not ink.visible, "Support clears before next command")
	_check.call(hues.size() == 3, "Separate health, skill points and status hues")
	ink.queue_free()


func _listen(cue: String, _db: float) -> void:
	_cues.append(cue)


func _start(id: String, bp: int = 1) -> BattleEngine:
	var setup: Dictionary = GameState.get_battle_setup(id)
	setup.rules.bp_initial = bp
	var fight: BattleEngine = BattleEngine.new(setup, 3, true)
	_ui.open(fight)
	_ui.set_process(false)
	_cues.clear()
	return fight


func _test_meters() -> void:
	var setup: Dictionary = GameState.get_battle_setup("windbell_slimes")
	setup.heroes[0].vitals = {"hp": 1, "sp": 0}
	var fight := BattleEngine.new(setup, 3, true)
	_ui.open(fight)
	var row: BattleUI.PartyRow = _ui._party_rows[0]
	_check.call(row.health.value == 1 and row.health.max_value == fight.unit(0).max_hp and row.health.theme_type_variation == &"CriticalBar", "Last health point is not rounded away")
	_check.call(row.spirit.value == 0 and row.sp.theme_type_variation == &"WarningLabel", "Empty spirit readout")
	_start("windbell_slimes")
	_check.call(row.health.theme_type_variation == &"HealthBar" and row.hp.theme_type_variation == &"HealthValue" and row.sp.theme_type_variation == &"SpiritValue", "Party colors recover between battles")


func _test_fields() -> void:
	var fields: Dictionary = {
		"room_bell_meadow": preload("res://assets/sprites/ui/greenfield_meadow.png"),
		"room_old_windmill_ruin": preload("res://assets/sprites/ui/greenfield_ruin.png"),
		"room_wind_cellar": preload("res://assets/sprites/ui/greenfield_cellar.png"),
		"room_windbell_road": preload("res://assets/sprites/ui/greenfield_field.png"),
		"room_ember_hall": preload("res://assets/sprites/red_canyon/ember_hall.png"),
	}
	for room: String in fields:
		var field: Texture2D = fields[room]
		var ratio: float = field.get_size().aspect() / _ui._field.size.aspect()
		_check.call(absf(ratio - 1.0) < 0.05, "Battlefield fits the stage without visible stretching " + room)
		for marker: Dictionary in DataManager.get_room(room).encounters:
			_start(marker.id)
			_check.call(_ui._field.texture == fields[room], "Battlefield for " + marker.id)
	_check.call(_ui._battlefield("missing") == fields.room_windbell_road, "Unknown encounter uses the default stage")


func _test_stance() -> void:
	var fight: BattleEngine = _start("windmill_guardian")
	var cast: BattleCast = _ui.cast
	var actor: AnimatedSprite2D = cast._sprites[0]
	var foe: Sprite2D = cast._sprites[2]
	var home: Vector2 = actor.position
	var height: float = foe.scale.y
	var feet: Vector2 = cast._shadows[0].position
	_ui._process(0.4)
	_check.call(actor.position != home and not is_equal_approx(foe.scale.y, height), "Both sides breathe while awaiting commands")
	_check.call(is_equal_approx(actor.position.y + 72 * actor.scale.y, feet.y) and cast._shadows[0].position == feet, "Idle feet stay planted")
	var inhale: float = actor.position.y
	_ui._resolve(fight.act(GameConstants.BattleAction.DEFEND))
	_ui._process(0.01)
	_check.call(absf(actor.position.y - inhale) < 0.8, "Blend out of the current breath without snapping upright")
	_ui._process(0.095)
	_check.call(actor.position.y > home.y and actor.animation == &"guard", "Guard sinks into a brace before contact")
	_ui._process(0.714)
	_check.call(actor.position == home and is_zero_approx(actor.rotation) and actor.scale == Vector2.ONE, "Guard settles on the original mark")
	_start("meadow_orchard")
	var wing: Sprite2D = cast._sprites[2]
	var shadow: Sprite2D = cast._shadows[2]
	var mark: Vector2 = shadow.position
	var width: float = shadow.scale.x
	_ui._process(0.4)
	_check.call(wing.position.y < cast.motion._home[2].y and shadow.position == mark and shadow.scale.x < width, "Hover changes shadow size without shifting ground")


func _test_double_shot() -> void:
	var fight: BattleEngine = _start("windbell_slimes")
	var cast: BattleCast = _ui.cast
	var bar: ProgressBar = cast._cards[2].get_node("HP")
	var shield: TextureRect = cast._cards[2].get_node("Shield/Symbol")
	var gauge: ProgressBar = cast._cards[2].get_node_or_null("ShieldBar")
	_check.call(gauge != null and gauge.value == 2 and gauge.get_child_count() == 1, "Two intact shield segments before impact")
	_check.call(gauge != null and bar.get_rect().end.y < gauge.position.y and gauge.get_rect().end.y < cast._tags[2][0].position.y, "HP, shield bar and weaknesses occupy separate rows")
	_check.call(cast._cards[3].get_node("Intent").get_global_rect().end.y < _ui.get_node("Log").position.y, "Intent clear of the battle log")
	_check.call(shield.texture == _ui.get_theme_icon(&"guard", &"Combat"), "Shield before contact")
	_check.call(cast._tags[2][1].texture == _ui.get_theme_icon(&"unknown", &"Combat"), "Unseen weakness concealed")
	var origin: Vector2 = cast._sprites[2].position
	var event: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	var settled: Dictionary = fight.result()
	var first: Dictionary = event.effects[0]
	_ui._resolve(event)
	_check.call(_ui.get_node("Commands/Action").visible and not _ui.plus.visible, "Resolve replaces commands with the move")
	_ui._process(0.12)
	_check.call(bar.value == fight.unit(2).max_hp and _cues == ["gust"], "One launch sound and no premature impact")
	_ui._process(0.06)
	_check.call(bar.value == first.hp and cast.displayed_unit(2).shield == 1 and gauge != null and gauge.value == 1, "First arrow shows intermediate HP and shield")
	_check.call(_cues == ["gust", "shield_hit"] and cast._sprites[2].position.x > origin.x, "Weakness sound and directional recoil")
	_check.call(cast._sprites[0].frame == 1, "Second arrow nocked in the gap")
	_ui._process(0.05)
	_check.call(cast._sprites[0].frame == 2 and bar.value == first.hp, "Second release precedes its impact")
	_ui._process(0.06)
	_check.call(bar.value == fight.unit(2).hp and cast.displayed_unit(2).shield == 0 and gauge != null and gauge.value == 0, "Second arrow breaks the shield")
	_check.call(shield.texture == _ui.get_theme_icon(&"broken", &"Combat"), "Broken shield on impact")
	var foe: Sprite2D = cast._sprites[2]
	_check.call(foe.hframes == 3 and foe.frame == 2 and not is_zero_approx(foe.rotation), "Break pose starts on the hit, with directional recoil")
	_check.call(cast._tags[2][1].texture == _ui.get_theme_icon(&"wind", &"Combat"), "Wind appears on impact")
	_check.call(_cues == ["gust", "shield_hit", "shield_break"], "Break replaces contact sound on that beat only")
	var number: Dictionary = cast.motion._numbers["2/damage"]
	_check.call(number.count == 2 and number.total == fight.unit(2).max_hp - bar.value, "Multi-hit callout sums actual damage")
	_check.call(number.label.mouse_filter == Control.MOUSE_FILTER_IGNORE and number.label.get_theme_constant("outline_size") > 0, "Callout is outlined and passes clicks through")
	_ui._process(0.529)
	_check.call(_ui.menu == GameConstants.BattleMenu.RESOLVING, "No shortened action")
	_ui._process(0.002)
	_check.call(_ui.menu == GameConstants.BattleMenu.COMMAND and _ui.plus.visible and not _ui.get_node("Commands/Action").visible, "Input restored at original action deadline")
	_check.call(cast.motion.get_child_count() == 0 and cast._sprites[2].position == origin and cast._sprites[2].modulate == Color.WHITE, "No residual effects or displacement")
	_check.call(not cast._cards[2].get_node("Intent").visible and cast._cards[3].get_node("Intent").visible, "Only the unbroken slime still shows its intent")
	_check.call(fight.result() == settled, "Presentation never reapplies damage or SP cost")


func _test_charged_attack() -> void:
	var fight: BattleEngine = _start("windmill_guardian", 3)
	var event: Dictionary = fight.act(GameConstants.BattleAction.ATTACK, 2, "", 3)
	var actor: Node2D = _ui.cast._sprites[0]
	var start: Vector2 = actor.position
	_ui._resolve(event)
	_ui._process(0.42)
	_check.call(_ui.cast.motion._numbers["2/damage"].count == 4 and fight.unit(0).bp == 0, "Dropped frames catch up all four hits and spend BP once")
	_check.call((actor as AnimatedSprite2D).frame == 2, "Volley shows an empty bow on the last contact")
	_check.call("掌心" in _ui.log_text.text and _ui._break_note.is_empty(), "First break reveals the old bridge only once")
	_check.call(_cues.count("bow") == 1 and _cues.count("shield_break") == 1, "One release and one break")
	_ui._process(0.32)
	_check.call(actor.position == start and _ui.cast.displayed_unit(2).hp == fight.unit(2).hp, "Charged volley finishes in place")
	var early: BattleEngine = _start("windbell_slimes", 3)
	_ui._resolve(early.act(GameConstants.BattleAction.ATTACK, 2, "", 3))
	_ui._process(0.5)
	_check.call(_ui.cast.motion._numbers["2/damage"].count == 3 and early.unit(2).hp == 0, "No phantom fourth hit after lethal damage")


func _test_sweep() -> void:
	var fight: BattleEngine = _start("windmill_guardian")
	var banner: TextureRect = _ui.cast._cards[2].get_node("Intent")
	_check.call(banner.get_node("Medal").texture == _ui.get_theme_icon("heavy_sweep", &"Technique"), "Intent displays the actual enemy move")
	_check.call(banner.visible and banner.get_node("Move").text == "全体   ·   锈铁横扫", "Tell is readable before committing")
	_ui._resolve(fight.act(GameConstants.BattleAction.DEFEND))
	_check.call(not banner.visible, "No advance disclosure of the next turn during motion")
	_ui._process(0.83)
	_check.call(_ui.menu == GameConstants.BattleMenu.RESOLVING and _cues.has("golem"), "Enemy responds immediately after guard")
	var left: Vector2 = _ui.cast._sprites[0].position
	var right: Vector2 = _ui.cast._sprites[1].position
	var warning: BattleWarning = _ui.cast.motion._warning
	var foe: Sprite2D = _ui.cast._sprites[2]
	var planted: Vector2 = foe.position
	_ui._process(0.19)
	_check.call(warning.visible and warning.targets.size() == 2 and foe.position.x > planted.x and foe.frame == 0, "Guardian raises its fist and both targets are warned")
	_ui._process(0.165)
	_check.call(_ui._damage.is_empty() and foe.frame == 1 and foe.position.x < planted.x, "Sweep is in flight with no early contact")
	_ui._process(0.045)
	_check.call(not warning.visible, "Warning ends on contact")
	_check.call(_ui._damage.size() == 2 and _cues.count("guard") == 2, "Sweep hits both heroes in one beat with one guard contact")
	var blocked: BattleInk = _ui.cast.motion._ink[0]
	_check.call(blocked._guard and blocked._impact_center().x > blocked._ward_center().x and blocked._ward_center().x > left.x, "Guard catches sparks outside the shield, away from the face")
	_check.call(not _ui.cast.motion._ink[1]._guard, "Guard trim belongs to the defender alone")
	var block: float = left.x - _ui.cast._sprites[0].position.x
	var hurt: float = right.x - _ui.cast._sprites[1].position.x
	_check.call(hurt > block and block > 0, "Blocking reduces knockback")
	_ui._process(0.33)
	_check.call(foe.hframes == 1 and foe.position == planted, "Guardian lowers the fist when it steps back")
	_ui._process(0.089)
	_check.call(_ui.menu == GameConstants.BattleMenu.RESOLVING, "Warning consumes existing time")
	_ui._process(0.002)
	_check.call(not banner.visible and foe.position == planted, "Acted enemy returns and its banner stays hidden")
	_check.call(_ui.menu == GameConstants.BattleMenu.COMMAND and fight.current_actor() == 1, "Second target adds no time")


func _test_support() -> void:
	var fight: BattleEngine = _start("windbell_slimes")
	_ui._resolve(fight.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye"))
	_ui._process(0.15)
	_check.call(_ui.cast._tags[3][0].texture == _ui.get_theme_icon(&"fire", &"Combat"), "Survey updates the matching enemy symbol")
	_check.call(_ui.cast._sprites[0].position != _ui.cast.motion._home[0], "Scan has a casting gesture")
	_check.call(_cues == ["scan"] and _ui.cast._tags[2][0].texture == _ui.cast._tags[3][0].texture and _ui.cast._tags[2][0].accessibility_name == "火", "Survey reveals all matching enemies without impact")
	_ui._process(0.68)
	_ui._resolve(fight.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast"))
	_ui._process(0.16)
	_check.call(_cues == ["scan", "heal"] and _ui.cast.motion._reactions.is_empty(), "Healing has no hit flash or recoil")


func _test_footwork() -> void:
	var times: Dictionary = {"raine": 0.13, "hilda": 0.22, "amu": 0.2, "noah": 0.18, "fina": 0.10, "kasim": 0.17, "mia": 0.18}
	var recoil: Dictionary = {}
	for id: String in times:
		var party: Array[String] = [id, "hilda" if id != "hilda" else "raine"]
		var setup: Dictionary = DataManager.get_battle_setup("windmill_guardian", party)
		setup.heroes[0].stats.spd = 50
		var fight: BattleEngine = BattleEngine.new(setup, 5, true)
		_ui.open(fight)
		_ui.set_process(false)
		var cast: BattleCast = _ui.cast
		var actor: AnimatedSprite2D = cast._sprites[0]
		var home: Vector2 = actor.position
		var aim: Vector2 = cast._sprites[2].position
		_ui._resolve(fight.act(GameConstants.BattleAction.ATTACK, 2))
		_ui._process(0.09)
		var travel: Vector2 = actor.position - home
		match id:
			"raine":
				_check.call(travel.x > 0 and travel.x < 25 and actor.frame == 2, "Bow fires before the arrow arrives")
			"hilda":
				_check.call(travel.x < -15 and travel.y > 5 and actor.frame == 0, "Shield braces low before contact")
			"fina":
				_check.call(travel.x > 400, "Daggers reach melee range first")
			"mia":
				_check.call(travel.x > 12 and travel.y < -8, "Axe lifts and advances on the downswing")
			"kasim":
				_check.call(actor.position.y < cast._shadows[0].position.y - 84, "Sword follows a rising arc")
			"noah":
				_check.call(absf(travel.x) < 8 and travel.y < 0, "Star staff raises in place")
			"amu":
				_check.call(travel.y < -9 and travel.x > 0, "Leaf staff hops forward")
		_check.call(not is_zero_approx(actor.rotation), id + " transfers weight while winding up")
		if id in ["kasim", "mia"]:
			_check.call(cast._shadows[0].scale.x < 1.35, id + " leaves a smaller shadow during the leap")
		_ui._process(times[id] - 0.091)
		_check.call(_ui._damage.is_empty(), id + " waits for contact")
		_ui._process(0.041)
		recoil[id] = cast._sprites[2].position.x - aim.x
		_check.call(_ui._damage.size() == 1 and recoil[id] > 0, id + " impacts once")
		_ui._process(0.779 - times[id])
		_check.call(actor.position == home and _ui.menu == GameConstants.BattleMenu.RESOLVING, id + " returns within the original window")
		_check.call(is_zero_approx(actor.rotation) and actor.scale == Vector2.ONE, id + " settles upright")
	_check.call(recoil.hilda > recoil.kasim and recoil.kasim > recoil.raine and recoil.raine > recoil.fina, "Knockback follows weapon weight")


func _test_enemy_moves() -> void:
	for id: String in DataManager.enemies:
		var foe: Dictionary = DataManager.get_enemy(id)
		for skill: String in foe.skills:
			var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
			setup.foes[0] = foe.duplicate(true)
			setup.foes[0].skills = [skill]
			setup.foes[0].spd = 50
			var fight: BattleEngine = BattleEngine.new(setup, 7, true)
			_cues.clear()
			_ui.open(fight)
			_ui.set_process(false)
			var motion: BattleMotion = _ui.cast.motion
			var warning: BattleWarning = motion._warning
			var info: Dictionary = fight.skill_info(skill)
			var count: int = 2 if info.target == GameConstants.TARGET_ALL_ALLIES else 1
			_ui._process(0.25)
			_check.call(_cues == [DataManager.audio.skills.get(skill, "impact")], skill + " plays one launch sound before contact")
			_check.call(warning.visible and warning.targets.size() == count and _ui._damage.is_empty(), skill + " warns once per target")
			_ui._process(0.17)
			_check.call(not warning.visible and _ui._damage.size() == count, skill + " all contacts by 415 ms")
			for slot: int in _ui._damage:
				_check.call(warning.targets.has(motion._feet[slot]) and motion._numbers["%d/damage" % slot].count == info.hits, skill + " warning matches actual victim and hits")
			_ui._process(0.37)
			var actor: Sprite2D = _ui.cast._sprites[2]
			_check.call(actor.hframes == 1 and actor.position == motion._home[2] and is_zero_approx(actor.rotation), skill + " completes follow-through")
			_ui._process(0.031)
			_check.call(motion.get_child_count() == 0 and _ui.menu == GameConstants.BattleMenu.COMMAND, skill + " releases input without a delay")


func _test_impact_polish() -> void:
	var fight: BattleEngine = _start("windbell_slimes")
	var cast: BattleCast = _ui.cast
	var foe_bar: ProgressBar = cast._cards[2].get_node("HP")
	var trail_before: float = float(cast._hp_trails[2].value)
	_check.call(is_equal_approx(trail_before, foe_bar.max_value), "Enemy HP trail starts synced with initial HP")
	var event: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_ui._resolve(event)
	_ui._process(0.18)
	_check.call(float(cast._hp_trails[2].value) > foe_bar.value and float(cast._hp_trails[2].hold) > 0.0, "Enemy HP trail holds briefly after damage")
	_check.call(_ui._shake_time > 0.0 and cast._card_hits.has(2), "Weak impact triggers battlefield shake and plaque recoil")
	var callout: Label = cast.motion._numbers["2/damage"].label
	_check.call("弱点" in callout.text and callout.get_theme_color("font_color") == Color("ffe678"), "Weak hit callout shows distinct gold emphasis")
	_ui._process(0.11)
	_check.call(_ui._shake_power >= 9.0 and cast._card_hits[2].broken, "Shield break escalates battlefield shake and plaque flash")
	_check.call(cast._cards[2].get_node("BrokenTag").visible and not cast._cards[2].get_node("ShieldBar").visible, "Broken enemy plaque swaps empty shield bar for explicit break badge")
	_ui._process(0.55)
	_check.call(_ui.get_node("Field").position == Vector2.ZERO and cast.position == Vector2.ZERO, "Battlefield shake settles cleanly at zero offset")
	_check.call(cast._cards[2].position == cast._card_home[2] and cast._cards[2].modulate == Color.WHITE, "Enemy plaque returns cleanly to home position")
	_ui._process(0.6)
	_check.call(is_equal_approx(float(cast._hp_trails[2].value), foe_bar.value), "Enemy HP trail drains smoothly to actual HP")
	var normal_fight: BattleEngine = _start("windbell_slimes")
	_ui.fast_forward = false
	_ui._resolve(normal_fight.act(GameConstants.BattleAction.DEFEND))
	_ui._process(0.52)
	_check.call(_ui.menu == GameConstants.BattleMenu.RESOLVING, "Normal playback speed is still resolving mid-animation")
	var fast_fight: BattleEngine = _start("windbell_slimes")
	_ui.fast_forward = true
	_ui._resolve(fast_fight.act(GameConstants.BattleAction.DEFEND))
	_ui._process(0.52)
	_check.call(_ui.menu == GameConstants.BattleMenu.COMMAND, "Fast-forward mode completes action playback in fewer frames")
	_ui.fast_forward = false
	var guarded_fight: BattleEngine = _start("windmill_guardian")
	_ui.shake_enabled = false
	_ui._resolve(guarded_fight.act(GameConstants.BattleAction.DEFEND))
	_ui._process(0.83)
	_ui._process(0.42)
	_check.call(is_zero_approx(_ui._shake_time) and _ui.get_node("Field").position == Vector2.ZERO, "Disabled screen shake suppresses battlefield shake")
	var party_row: BattleUI.PartyRow = _ui._party_rows[0]
	_check.call(party_row.trail > party_row.health.value, "Party HP trail tracks incoming enemy damage")
	_ui._process(0.85)
	_check.call(is_equal_approx(party_row.trail, party_row.health.value), "Party HP trail eases down to remaining HP")
	_ui.shake_enabled = true


func _test_ex_commands() -> void:
	GameState.set_flag("flag_prologue_seal_obtained")
	GameState.set_flag("flag_ex_bearing")
	GameState.set_flag("flag_ex_skyline")
	var fight: BattleEngine = _start("road_thicket")
	_ui._select(1)
	_ui._confirm()
	_ui._select(2)
	_check.call(_ui._buttons[2].disabled and "3 BP" in _ui.hint.text, "EX hint explains insufficient BP")
	fight = _start("road_thicket", 3)
	_ui._select(1)
	_ui._confirm()
	_ui._select(2)
	_ui._confirm()
	_check.call(_ui._boost == 3 and _ui.minus.disabled and _ui.plus.disabled and not fight.unit(0).ex_used, "EX locks boost without spending")
	_ui._cancel()
	_check.call(_ui._boost == 0 and fight.unit(0).bp == 3, "Cancel EX before targeting")
	_ui._confirm()
	_ui._confirm()
	_ui._process(0.3)
	_check.call(_ui._cut_in.visible and fight.unit(0).ex_used, "Portrait and line on release")
	_ui._process(1.1)
	_ui._process(0.9)
	_check.call(_ui._ex_event.is_empty() and _ui.menu != GameConstants.BattleMenu.RESOLVING, "EX rejoins the normal battle clock")


func _test_boss_presentation_and_ex_ink() -> void:
	var ink := BattleInk.new()
	_ui.add_child(ink)
	for element: String in ["ice", "lightning", "fire", "dark", "wind", "leaf"]:
		ink.prepare(Vector2(180, 260), Vector2(820, 320), {"damage": 42, "weak": true, "critical": false, "break": false}, "staff", element, 0, false, 0, 0.08)
		ink.sample(0.14)
		_check.call(ink.visible and ink._element == element, "Elemental ink burst renders " + element)
		ink.sample(0.60)
		_check.call(not ink.visible, "Elemental ink burst clears " + element)
	ink.queue_free()
	var old: Dictionary = GameState.to_save_dict()
	var state: Dictionary = old.duplicate(true)
	state.party_exp = 16000
	state.party_ids = ["noah", "hilda"]
	state.recruited_ids = ["raine", "hilda", "noah"]
	state.flags["flag_ch2_completed"] = true
	GameState.from_save_dict(state)
	var fight: BattleEngine = _start("star_final_boss", 3)
	var stance: Label = _ui.cast._cards[2].get_node("Stance")
	_check.call("春·生风" in stance.text, "Astrolabe plaque displays active seasonal stance")
	_ui._select(1)
	_ui._confirm()
	var ex_idx: int = -1
	for i: int in _ui._options.size():
		if _ui._options[i].id == "ex_polar_stars":
			ex_idx = i
			break
	_check.call(ex_idx >= 0, "Noah EX Polar Stars appears in skill menu after Chapter 2")
	if ex_idx >= 0:
		_ui._select(ex_idx)
		_check.call("EX 绝技" in _ui.hint.text, "Companion EX displays EX hint")
		_ui._confirm()
		_ui._confirm()
		_ui._process(0.3)
		_check.call(_ui._cut_in.visible and fight.unit(0).ex_used, "Noah EX launches cut-in banner")
		_ui._process(1.1)
		_ui._process(1.2)
		_check.call(_ui._ex_event.is_empty(), "Noah EX finishes resolving cleanly")
	fight._units[2].actions_taken = 2
	fight._units[2].charging_skill = ""
	fight._order.assign([2, 0, 1])
	_cues.clear()
	_ui._resolve(fight.enemy_step())
	_check.call(_ui._boss_banner != null and _ui._boss_banner.visible and "boost_up" in _cues, "Boss charge prep displays warning banner and plays boost cue")
	_ui._process(0.95)
	var intent_move: Label = _ui.cast._cards[2].get_node("Intent/Move")
	_check.call("蓄力" in intent_move.text, "Charging boss displays urgent charge intent ribbon")
	GameState.from_save_dict(old)


func _test_course_moves() -> void:
	for actor: String in DataManager.characters:
		var party: Array[String] = [actor, "hilda" if actor != "hilda" else "raine"]
		var setup: Dictionary = DataManager.get_battle_setup("windmill_guardian", party)
		var hero: Dictionary = setup.heroes[0]
		var skill: String = hero.advanced.back() if hero.has("advanced") else hero.study_skill
		hero.stats.spd = 100
		setup.heroes[1].stats.spd = 60
		hero.skills.append(skill)
		var fight: BattleEngine = BattleEngine.new(setup, 5, true)
		if actor == "mira":
			fight._units[0].honey = 1
		elif actor == "moss":
			fight._units[0].herbs.append("青叶")
		_ui.open(fight)
		_ui.set_process(false)
		_cues.clear()
		_ui._resolve(fight.act(GameConstants.BattleAction.SKILL, 2, skill))
		_check.call(_cues == [DataManager.audio.skills[skill]], skill + " plays its launch cue once")
		_check.call(_ui.cast._sprites[0].animation == StringName(skill), skill + " selects its own clip")
		_ui._process(0.55)
		_check.call(_ui._damage.has(2), skill + " reaches its target")
		_ui._process(0.28)
		_check.call(_ui.menu != GameConstants.BattleMenu.RESOLVING, skill + " returns control")
