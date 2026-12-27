"""Exercise the guardrails with small fixtures, without changing game content."""

from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from validation import api, architecture, contracts


class LayerTests(unittest.TestCase):
    def check_source(self, path, body):
        return architecture.check_sources({
            "scripts/ui/panel.gd": "class_name NoticePanel",
            "scripts/world/player.gd": "class_name Player",
            "scripts/battle/logic/round.gd": "class_name RoundRules",
            path: body,
        })

    def test_permitted_dependencies_and_quoted_text(self):
        self.assertEqual(self.check_source("scripts/main.gd", "var view: NoticePanel\nvar player: Player"), [])
        self.assertEqual(self.check_source("scripts/world/example.gd", '''
var child: Node = $UI/NoticePanel
var label: String = "NoticePanel and GameState.gold = 3"
var same: bool = GameState.gold == 1
var flag_set: bool = GameState.flags[key] == true
var empty: bool = GameState.inventory[ids[i]] == 0
var copy: Dictionary = DataManager.get_character("raine")
EventBus.state_changed.emit()
'''), [])
        self.assertEqual(self.check_source("scripts/battle/logic/move.gd", "return rng.randf()"), [])

    def test_map_editor_is_isolated(self):
        self.assertEqual(self.check_source("map_editor/editor.gd", "var actor: Player"), [])
        self.assertEqual(self.check_source("map_editor/editor_io.gd", "FileAccess.get_sha256(path)"), [])
        self.assertIn("[Dependency]", str(self.check_source("map_editor/editor_io.gd", "var actor: Player")))
        self.assertIn("[IO]", str(self.check_source("map_editor/canvas.gd", "FileAccess.open(path, 1)")))
        self.assertIn("[Dependency]", str(self.check_source("scripts/main.gd", 'load("res://map_editor/editor.tscn")')))
        self.assertIn("[Dependency]", str(self.check_source("map_editor/editor.gd", "var panel: NoticePanel")))

    def test_save_preview_uses_migrated_fields(self):
        for body in ('int(data.get("party_exp", 0))', "float(entry.data['played_seconds'])",
                     'var heroes: Array = snapshot.get("party_ids", [])'):
            self.assertIn("SaveRecord", str(self.check_source("scripts/ui/slot.gd", body)))
        for body in ('SaveRecord.played_seconds(entry.data)', 'SaveRecord.experience(data)',
                     'var title: String = "party_exp"', 'var keys: Array = ["party_ids"]', 'return GameState.party_ids'):
            self.assertEqual(self.check_source("scripts/ui/slot.gd", body), [])
        self.assertEqual(self.check_source("scripts/core/save_record.gd", 'return data.get("party_exp", 0)'), [])

    def test_reject_cross_layer_types_and_scenes(self):
        for path, code in (
            ("scripts/ui/example.gd", "var actor: Player"),
            ("scripts/world/path.gd", "var panel: NoticePanel"),
            ("scripts/core/clock.gd", "return GameState.day_minute()"),
            ("autoload/data_manager.gd", "GameState.reset_new_game()"),
            ("scripts/battle/logic/cost.gd", "return DataManager.items"),
            ("scripts/battle/panel.gd", "var script = preload('../ui/panel.gd')"),
            ("scenes/ui/panel.tscn", '[ext_resource path="res://scenes/world/world_map.tscn"]'),
            ("scripts/main.gd", 'load("res://tests/unit/debug.gd")'),
        ):
            with self.subTest(path=path):
                self.assertIn("[Dependency]", str(self.check_source(path, code)))

    def test_reject_direct_state_and_data_writes(self):
        for statement in (
            'GameState.set_deferred("gold", 1)', 'GameState.flags.get_or_add("key", true)',
            "GameState.gold += 1", 'GameState.flags["entry"] = true', "GameState.vitals.raine.hp -= 4",
            "GameState.party_ids.push_front(id)", 'DataManager.items["apple"].price = 1',
            "DataManager.battle_rules.damage_boost.clear()", 'DataManager["shops"].erase(id)',
            "GameState.inventory[ids[i]] = 0", "GameState.inventory.merge(loot)", 'GameState.set("gold", 30)',
        ):
            with self.subTest(statement=statement):
                self.assertIn("[State]", str(self.check_source("scripts/ui/menu.gd", statement)))

    def test_contextual_e_before_confirm(self):
        accept = "event.is_action_pressed(GameConstants.ACTION_INTERACT)"
        boost = "event.is_action_pressed(GameConstants.ACTION_BOOST_INC)"
        for first, second, bad in ((accept, boost, True), (boost, accept, False)):
            body = f"if {first}:\n    run()\nelif active and {second}:\n    act()"
            self.assertEqual("[Input]" in str(self.check_source("scripts/ui/menu.gd", body)), bad)
        self.assertEqual(self.check_source("scripts/ui/menu.gd", f"if {accept}:\n    run()\nif {boost}:\n    act()"), [])

    def test_redundant_navigation_legends(self):
        for path in ("scripts/ui/menu.gd", "scenes/battle/card.tscn"):
            for caption in ("↑ ↓ 选择　 Z 确认", "方向键 / 滚轮  选择", "← → 选择　X 取消", "↑ ↓  翻页    ← → 筛选"):
                self.assertIn("[Layout]", str(self.check_source(path, f'text = "{caption}"')))
            for caption in ("确认强化 [Z]", "← → 移笔", "铜币 30 → 10"):
                self.assertEqual(self.check_source(path, f'text = "{caption}"'), [])

    def test_battle_preview_does_not_recalculate_healing(self):
        path = "scripts/battle/battle_forecast.gd"
        for lookup in ("DataManager.battle_rules.heal_boost[boost]", "rules.heal_boost [amount]"):
            self.assertIn("recovery_preview", str(self.check_source(path, "result = value * " + lookup)))
        self.assertEqual(self.check_source(path, "gain = battle.recovery_preview(id, slot, boost)"), [])
        self.assertEqual(self.check_source("scripts/battle/logic/battle_engine.gd", "gain = _rules.heal_boost[boost]"), [])

    def test_recycled_battle_buttons_check_the_press(self):
        path = "scripts/battle/battle_ui.gd"
        for action in ("_confirm", "_click.bind(i)", "_cancel", "_change_boost.bind(-1)", "_page.bind(1)"):
            self.assertIn("[Input]", str(self.check_source(path, f"button.pressed.connect({action})")))
            self.assertEqual(self.check_source(path, f"_bind_command(button, {action})"), [])
        self.assertEqual(self.check_source(path, "$Finish/Panel/Close.pressed.connect(_close)"), [])
        self.assertEqual(self.check_source("scripts/battle/tutorial.gd", "button.pressed.connect(_cancel)"), [])

    def test_hover_requires_motion_for_selection(self):
        for path in ("scripts/ui/menu.gd", "scripts/battle/menu.gd"):
            for handler in ("_select.bind(i)", "_focus_choice.bind(i)", "func() -> void: _selected_choice_idx = i"):
                self.assertIn("[Input]", str(self.check_source(path, "btn.mouse_entered.connect(" + handler + ")")))
            self.assertEqual(self.check_source(path, "btn.gui_input.connect(_hover.bind(i))"), [])
            self.assertEqual(self.check_source(path, "btn.mouse_entered.connect(show_tooltip)"), [])

    def test_dynamic_visuals_join_pending_loads(self):
        for path in ("scripts/ui/inventory.gd", "scripts/world/map.gd", "scripts/battle/foe.gd", "scripts/main.gd"):
            for call in ("load(item.sprite_path)", "ResourceLoader.load(path)", "ResourceLoader.load_threaded_request(asset)"):
                self.assertIn("DataManager", str(self.check_source(path, call)))
            for call in ('preload("res://assets/sprites/floor.png")', 'load("res://assets/sprites/paper.png")',
                         'print("load(item.sprite_path)")', "DataManager.load_texture(path)"):
                self.assertEqual(self.check_source(path, call), [])
        self.assertEqual(self.check_source("autoload/data_manager.gd", "load(path)"), [])
        self.assertEqual(self.check_source("scripts/systems/audio_layer.gd", "load(path)"), [])

    def test_config_file_uses_the_io_layer(self):
        statement = "var prefs := ConfigFile.new()"
        for path in ("scripts/ui/options.gd", "scripts/core/settings.gd", "scripts/world/player.gd",
                     "map_editor/editor.gd"):
            with self.subTest(path=path):
                self.assertIn("[IO]", str(self.check_source(path, statement)))
        for path in ("scripts/systems/preference_file.gd", "map_editor/editor_io.gd",
                     "autoload/data_manager.gd", "tests/integration/test_audio.gd"):
            self.assertEqual(self.check_source(path, statement), [])

    def test_reject_layout_input_io_and_nondeterminism(self):
        for path, statement, code in (
            ("scripts/ui/raw.gd", "var money = 1", "Type"),
            ("scripts/ui/view.gd", "func refresh():", "Type"),
            ("scripts/ui/silent.gd", '@warning_ignore("untyped_declaration")', "Lint"),
            ("scripts/ui/private.gd", "GameState._reset_state()", "API"),
            ("scripts/helper.gd", "extends Node", "Layout"),
            ("scenes/ui/helper.gd", "extends Node", "Layout"),
            ("tests/misc/spec.gd", "extends Node", "Layout"),
            ("scripts/ui/duplicate.gd", "class_name Player", "Class"),
            ("scripts/world/menu.gd", "func _unhandled_input(event: InputEvent) -> void:", "Input"),
            ("scripts/ui/shop.gd", "FileAccess.open(path, FileAccess.WRITE)", "IO"),
            ("scripts/battle/logic/damage.gd", "return randf()", "Pure"),
            ("scripts/core/helper.gd", "extends Node", "Pure"),
            ("scripts/core/helper.gd", "return pool.pick_random()", "Pure"),
            ("scripts/core/helper.gd", "return randfn()", "Pure"),
        ):
            with self.subTest(path=path):
                self.assertIn(f"[{code}]", str(self.check_source(path, statement)))

    def test_autoload_calls_and_constants_match_declarations(self):
        sources = {
            "autoload/game_state.gd": "var gold: int\nfunc trade(amount: int) -> bool:",
            "autoload/event_bus.gd": "signal updated()",
            "scripts/core/constants.gd": "class_name GameConstants\nconst HERO := 0",
        }

        def issues(body):
            return architecture.check_sources({**sources, "scripts/ui/menu.gd": body})

        self.assertEqual(issues('GameState.trade(GameConstants.HERO)\nEventBus.updated.emit()\n'
                                'var label: String = "GameState.fly()"'), [])
        for statement in ("GameState.trdae(1)", "GameState.gold()", "GameConstants.HERRO",
                          "EventBus.update.emit()", 'GameState.call("trade", 1)', 'get_node("/root/GameState")'):
            with self.subTest(statement=statement):
                self.assertIn("[API]", str(issues(statement)))

    def test_mutable_aliases_and_independent_copies(self):
        for source, write in (("GameState.flags", 'alias.erase("flag_done")'),
                              ("GameState.vitals[hero]", "alias.hp += 1"),
                              ("GameState.vitals.get(id, {})", 'alias["hp"] = 1'),
                              ("DataManager.audio.rooms", "alias.clear()")):
            with self.subTest(source=source):
                body = f"func edit() -> void:\n\tvar alias: Dictionary = {source}\n\t{write}"
                self.assertIn("[State]", str(self.check_source("scripts/ui/menu.gd", body)))
                self.assertEqual(self.check_source("scripts/ui/menu.gd", body.replace(source, source + ".duplicate(true)")), [])
        self.assertEqual(self.check_source("scripts/ui/menu.gd", "func read() -> void:\n\tvar d: Dictionary = GameState.flags\n"
                                          "\td = {}\n\td.clear()"), [])

    def test_untyped_or_duplicate_api_cannot_be_published(self):
        for code in ("func trade(amount) -> bool:", "signal changed(value)", "var gold = 10",
                     "func trade(amount: int):", "signal changed()\nsignal changed()"):
            with self.subTest(code=code), self.assertRaises(ValueError):
                api.signatures(code)
        typed = 'func query(keys: Array[String], fallback: String = "a,b") -> Dictionary'
        self.assertEqual(api.signatures(typed + ":"), [typed])

    def test_ready_fields_are_part_of_the_public_contract(self):
        code = '@onready var player: Player = $Player\n@onready var _shadow: Node = $Shadow'
        self.assertEqual(api.signatures(code), ["@onready var player: Player"])

    def test_untyped_ready_field_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "typed public field"):
            api.signatures('@onready var player = $Player')

    def test_api_drift(self):
        code = "func _internal() -> void:\nfunc trade(qty: int = 1) -> bool:\nsignal sold(qty: int)"
        signatures = api.signatures(code)
        self.assertEqual(signatures, ["func trade(qty: int = 1) -> bool", "signal sold(qty: int)"])
        wrapped = code.replace("(", "(\n    ").replace(")", "\n)")
        self.assertEqual(signatures, api.signatures(wrapped))
        self.assertNotEqual(signatures, api.signatures(code.replace("= 1", "= 2")))
        self.assertNotEqual(signatures, api.signatures(code.replace("-> bool", "-> void")))
        self.assertNotEqual(signatures, api.signatures(code.replace("sold(qty: int)", "sold()")))

    def test_autoload_order(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "autoload").mkdir()
            files = set(architecture.AUTOLOADS.values())
            for name in files:
                (root / name).touch()
            rows = [f'{k}="*res://{v}"' for k, v in architecture.AUTOLOADS.items()]
            (root / "project.godot").write_text("[autoload]\n" + "\n".join(reversed(rows)))
            errors = architecture.check_project(root, files)
            self.assertIn("[Autoload]", str(errors))
            self.assertIn("untyped_declaration=2", str(errors))


class DataContractTests(unittest.TestCase):
    def test_new_table_cannot_be_silently_ignored(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "data/regions").mkdir(parents=True)
            (root / "autoload").mkdir()
            (root / "data/regions/unloaded.json").write_text("{}")
            (root / "autoload/data_manager.gd").write_text('"codex": "res://data/codex.json"\n_load_section("codex", "codex")')
            errors = contracts.check_registry(root, ["codex"])
            self.assertIn("unloaded.json", str(errors))
            self.assertIn("_load_section", str(errors))

    def test_time_conditions(self):
        data = {key: {key: {}} for key in ("rooms", "interactables", "dialogues", "skits", "path_actions")}
        condition = {"time_of_day": "night", "flag": "flag_seen", "equals": False}
        stages = [{"condition": condition}, {}]
        data["interactables"]["interactables"]["seat"] = {"default": stages}
        self.assertEqual(contracts.check_interactions(data), [])
        stages.pop()
        self.assertIn("unconditional", str(contracts.check_interactions(data)))
        stages.append({})
        condition["time_of_day"] = "dusk"
        self.assertIn("time_of_day", str(contracts.check_interactions(data)))

    def test_effects_in_optional_quests_and_skits(self):
        data = {k: {k: {}} for k in ("rooms", "interactables", "dialogues", "skits", "path_actions", "books")}
        data["books"]["books"]["guide"] = {}
        branch = {"actions": [{"type": "unlock_book", "id": "guide"}, {"type": "set_flag", "key": "flag_done"}]}
        data["interactables"]["interactables"]["well"] = {"quest": {"choices": [branch]}}
        self.assertEqual(contracts.check_interactions(data), [])
        for bad in ({"type": "unlock_book", "id": "missing"}, {"type": "unlock_skit", "id": "missing"},
                    {"type": "unlock_codex", "id": []}, {"type": "set_flag", "key": " "},
                    {"type": "set_flag", "key": "flag_done", "value": "false"}):
            with self.subTest(effect=bad):
                branch["actions"] = [bad]
                self.assertIn("well.quest.choices[0].actions[0]", str(contracts.check_interactions(data)))
        branch["actions"] = []
        branch["condition"] = {"flag": "", "equals": False}
        self.assertIn("well.quest.choices[0]", str(contracts.check_interactions(data)))

    def test_item_handover(self):
        data = {key: {key: {}} for key in ("rooms", "interactables", "dialogues", "skits", "path_actions", "items")}
        data["items"]["items"] = {"cloth": {}, "meal": {}}
        handover = {"type": "handover", "id": "cloth", "requires_flag": "flag_ready", "key": "flag_done",
                    "rewards": [{"type": "add_item", "id": "meal", "qty": 2}, {"type": "add_gold", "amount": 40}]}
        entry = {"condition": {"has_item": "cloth"}, "choices": [{"actions": [handover]}]}
        data["interactables"]["interactables"]["knight"] = {"default": [entry]}
        self.assertEqual(contracts.check_interactions(data), [])
        for change in (
            {"id": "missing"}, {"requires_flag": "flag_done"}, {"requires_flag": None}, {"rewards": []},
            {"rewards": [{"type": "add_gold", "amount": -1}]}, {"rewards": [{"type": "add_item", "id": "typo"}]},
            {"rewards": [{"type": "handover"}]},
        ):
            with self.subTest(change=change):
                entry["choices"][0]["actions"] = [handover | change]
                self.assertIn("knight.default[0].choices[0].actions[0]", str(contracts.check_interactions(data)))
        entry["choices"] = []
        entry["condition"]["has_item"] = "missing"
        self.assertIn("has_item", str(contracts.check_interactions(data)))

    def test_bad_conditions_and_effects_in_nested_choices(self):
        data = {key: {key: {}} for key in ("rooms", "interactables", "dialogues", "skits", "path_actions")}
        data["rooms"]["rooms"]["town"] = {"region": "greenfield"}
        data["items"] = {"items": {"x": {}}}
        for entry in (
            {"condition": {"flga": "flag_seen"}}, {"condition": {"equals": False}},
            {"condition": {"inspect_count_eq": True}}, {"condition": {"inspect_count_eq": 1, "inspect_count_gte": 2}},
            {"actions": [{"type": "add_item", "id": "x", "qty": -1}]},
            {"actions": [{"type": "add_item", "id": "x", "qyt": 2}]},
            {"actions": [{"type": "add_gold", "amount": 1.5}]},
            {"actions": [{"type": "add_map_progress", "amount": 3, "region": "typo"}]},
        ):
            with self.subTest(entry=entry):
                data["interactables"]["interactables"]["well"] = {"default": [{"choices": [entry]}]}
                self.assertIn("well.default[0].choices[0]", str(contracts.check_interactions(data)))
