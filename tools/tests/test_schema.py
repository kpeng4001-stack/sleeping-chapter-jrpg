"""Mutate copies of the shipped content to verify errors identify the offending record."""

from pathlib import Path
import re
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables
import validate_project as validator
from validation import schema


class SchemaTests(unittest.TestCase):
    def setUp(self):
        self.data = tables.load_tables(ROOT)
        self.jar = self.data["interactables"]["interactables"]["pickle_jar_01"]
        self.house = self.data["rooms"]["rooms"]["room_raine_house"]

    def assert_rejected(self, *messages):
        errors = schema.check(self.data, ROOT)
        for message in messages:
            self.assertTrue(any(message in e for e in errors), (message, errors[:5]))

    def test_reward_illustrations_have_one_known_key_per_caption(self):
        quests = self.data["journey"]["journey"]["quests"]
        quests["letter"]["reward_icons"][0] = "missing"
        quests["badge"]["reward_icons"] = []
        quests["kerchief"]["reward_icons"] = ["gold"]
        self.assert_rejected("letter.reward_icons", "badge.reward_icons", "kerchief.reward_icons")

    def test_walking_npc_needs_directional_tracks(self):
        self.data["npcs"]["npcs"]["npc_lina"]["sprite_frames"] = "res://assets/sprites/windbell/battle/raine.tres"
        self.assert_rejected("npc_lina.sprite_frames", "walk_")

    def test_station_walks_stay_near_the_interaction(self):
        npc = self.data["rooms"]["rooms"]["room_bell_meadow"]["npcs"][0]
        for value in (0, True, 3.4, -99, "left"):
            with self.subTest(value=value):
                npc["pace_x"] = value
                self.assert_rejected("pace_x")

    def test_greenfield_foes_need_an_animation(self):
        foe = self.data["enemies"]["enemies"]["lost_ram"]
        foe.pop("field_walk", None)
        self.assert_rejected("lost_ram.field_walk")

    def test_field_walk_sheet_and_motion(self):
        foes = self.data["enemies"]["enemies"]
        for key, value in (("sheet", foes["mail_mole"]["field_walk"]["sheet"]),
                           ("gait", "slide"), ("stride", 0), ("period_ms", True), ("period_ms", -1)):
            with self.subTest(key=key), patch.dict(foes["lost_ram"]["field_walk"], {key: value}):
                self.assert_rejected("lost_ram.field_walk." + key)
        foes["honey_guard"]["field_walk"]["stride"] = 1
        self.assert_rejected("honey_guard.field_walk.stride")

    def test_bestiary_requires_text_art_and_a_real_encounter(self):
        foe = self.data["enemies"]["enemies"]["geode"]
        original = foe.copy()
        foe.update(faces_left="false", trace=" ", trail_name="", family=7, codex_note="", sprite_path="res://assets/missing.png")
        self.assert_rejected("geode.faces_left", "geode.trace", "geode.trail_name", "geode.family", "geode.codex_note", "geode.sprite_path")
        foe.update(original)
        self.data["encounters"]["encounters"]["canyon_rail"]["enemies"].remove("geode")
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_battle_data(self.data)
            self.assertIn("geode.unreachable bestiary entry", str(errors))

    def test_all_table_shapes(self):
        self.assertEqual(self.data.keys(), schema.CONFIGS.keys() | schema.RECORDS.keys())
        self.assertEqual(schema.check(self.data, ROOT), [])
        for name, document in self.data.items():
            table = next(iter(document.values()))
            record = table if name in schema.CONFIGS else next(iter(table.values()))
            with self.subTest(table=name), patch.dict(record, {"invented_field": True}):
                self.assert_rejected(f"[Schema] {name}", "invented_field")

    def test_commission_targets_and_rotation(self):
        board = self.data["journey"]["journey"]["commissions"]
        board["rotations"][0].append(board["chain"][0])
        board["contacts"].append("missing")
        jobs = board["jobs"]
        jobs["daily_bread"]["target"] = "roland_kerchief"
        jobs["daily_grass"]["target"] = "windmill_guardian"
        jobs["daily_salve"]["target"] = "linen"
        jobs["daily_well"]["qty"] = True
        jobs["forge_fire"]["gold"] = 0
        self.assert_rejected("each job", "contacts", "daily_bread", "daily_grass", "daily_salve", "daily_well", "forge_fire")

    def test_commission_stories(self):
        jobs = self.data["journey"]["journey"]["commissions"]["jobs"]
        jobs["daily_well"]["scene"] = []
        jobs["daily_mill"]["issuer"] = "town_well"
        jobs["daily_apple"]["reply"] = " "
        jobs["daily_wax"]["after"] = 123
        jobs["daily_grass"]["scene"] = []
        jobs["forge_fire"]["scene"][0]["actions"] = []
        self.assert_rejected("daily_well", "daily_mill", "daily_apple", "daily_wax", "daily_grass", "forge_fire")

    def test_camp_story_triggers(self):
        skits = self.data["skits"]["skits"]
        skits["skit_cat"]["unlock"] = {"inspect": "missing"}
        skits["skit_watch"]["unlock"] = {"trade": "free"}
        skits["skit_cape"]["unlock"] = {"flag": "flag_x", "trade": "rest"}
        skits["skit_lamp"]["lines"] = []
        self.assert_rejected("skit_cat", "skit_watch", "skit_cape", "skit_lamp")

    def test_companion_story_contract(self):
        quests = self.data["journey"]["journey"]["quests"]
        quests["hilda_green"]["companion"] = "absent"
        steps = quests["raine_green"]["steps"]
        steps[0]["object"] = "missing"
        steps[0]["lines"][0]["paper"] = ["incomplete"]
        steps[1]["choices"][0]["flag"] = steps[0]["flag"]
        steps[1]["choices"][1]["journal"] = ""
        steps[2]["lines"][0]["condition"] = {"flag": steps[3]["flag"]}
        self.assert_rejected("hilda_green.companion", "steps[0].object", "paper", "unique companion flag",
                             "choices[1].journal", "earlier choice")

    def test_quest_stages(self):
        quests = self.data["journey"]["journey"]["quests"]
        quests["kerchief"]["steps"][0]["has_item"] = "missing"
        quests["letter"]["steps"] = []
        quests["badge"]["steps"][0]["has_item"] = "roast_skewer"
        self.assert_rejected("quests.kerchief.steps", "quests.letter", "quests.badge.steps")

    def test_regional_callbacks(self):
        journey = self.data["journey"]["journey"]
        journey["milestones"]["lunchboxes"]["on_arrival"] = 1
        quests = journey["quests"]
        for key, flag in (("upstairs", "flag_tale_hilda_tab"), ("late_supper", "flag_tale_hilda_flip")):
            quests[key]["steps"][0]["lines"][0]["condition"] = {"flag": flag}
        self.assert_rejected("on_arrival must be boolean", "upstairs.steps[0]: callback", "late_supper.steps[0]: callback")

    def test_milestones(self):
        cfg = self.data["journey"]["journey"]
        marks = cfg["milestones"]
        marks["signature"]["steps"][-1]["papers"].clear()
        self.assert_rejected("final step needs a keepsake")
        first = marks["home"]["steps"][0]
        first["papers"][0]["id"] = first["papers"][1]["id"]
        marks["signature"]["steps"][0]["flag"] = first["flag"]
        self.assert_rejected("duplicate story object", "repeated flag")
        cfg["route"].pop()
        self.assert_rejected("journey.route")

    def test_register(self):
        self.data["journey"]["journey"]["register"]["names"].pop()
        self.data["dialogues"]["dialogues"]["dlg_west_farewell"]["lines"].pop()
        self.assert_rejected("journey.register.names", "dlg_west_farewell.register")

    def test_receipt(self):
        self.data["dialogues"]["dialogues"]["dlg_borrow_seal"]["lines"][0]["paper"] = ["x", "", "x"]
        self.assert_rejected("dlg_borrow_seal.lines[0].paper")

    def test_prelude(self):
        script = self.data["journey"]["journey"]
        script["prelude"]["lamp"] = ["", "x"]
        script["inscription"] = "登"
        self.assert_rejected("journey.prelude.lamp", "journey.inscription")
        del script["prelude"]["trace"]
        self.assert_rejected("trace")

    def test_root_keys_and_prefixes(self):
        self.data["codex"]["codex"] = {}
        self.data["skits"]["skits"]["invented"] = {}
        self.assert_rejected("unknown fields ['codex']", "skits.invented: invalid ID")

    def test_dialogue_exhaustiveness(self):
        lines = self.jar["path_actions"]["inspect"]["lines"]
        flag = {"flag": "flag_seen"}
        lines[:] = [{"text": "A", "condition": flag}, {"text": "B", "condition": flag | {"equals": False}}]
        self.assertEqual(schema.check(self.data, ROOT), [])
        lines[1]["condition"]["has_item"] = "roast_skewer"
        self.assert_rejected("pickle_jar_01.path_actions.inspect.lines: dialogue may have no visible lines")
        lines.clear()
        self.assert_rejected("inspect.lines: dialogue may have no visible lines")

    def test_nested_typos_and_actor(self):
        entry = self.jar["default"][0]
        entry["conditon"] = {}
        entry["choices"] = [{"label": "A", "lines": [{"text": "B", "condition": {}}], "actons": []}]
        self.jar["path_actions"]["inspect"]["actor"] = "hilda"
        self.assert_rejected("conditon", "actons", "choices[0].lines[0]: unknown fields", ".inspect.actor")

    def test_invalid_asset_keys_and_paths(self):
        self.jar["default"][0]["lines"][0]["portrait"] = "imaginary_narrator"
        self.jar["sprite_path"] = "/tmp/pixel.png"
        self.house["tileset"] = "res://assets/../assets/tilesets/wheat_town.tres"
        self.assert_rejected(".portrait:", "pickle_jar_01.sprite_path", "room_raine_house.tileset")

    def test_tile_metadata(self):
        self.house["tile_size"] = 16
        self.house["legend"]["w"] = [True, 0]
        self.house["ground_grid"][0] = "?" + self.house["ground_grid"][0][1:]
        self.assert_rejected(".tile_size", ".legend", "ground_grid[0]: unknown symbols")

    def test_duplicate_and_foreign_placement(self):
        objects = self.house["interactables"]
        objects.append(objects[0])
        foreign = self.data["rooms"]["rooms"]["room_wheat_town"]["npcs"][0]
        self.house["npcs"].append(foreign)
        self.assert_rejected("duplicate placement", "misplaced interactable")

    def test_runtime_enums_and_effect_dispatch(self):
        constants = (ROOT / "scripts/core/constants.gd").read_text(encoding="utf8")
        for prefix, array, expected in (("MOOD", "VALID_MOODS", validator.VALID_MOODS),
                                        ("EFFECT", "VALID_EFFECT_TYPES", validator.VALID_ACTIONS)):
            declarations = dict(re.findall(rf'^const ({prefix}_\w+) := "(\w+)"', constants, re.M))
            body = re.search(rf"^const {array}: Array\[String\] = \[(.*?)\]", constants, re.M | re.S)
            self.assertIsNotNone(body)
            self.assertCountEqual(re.findall(r"\w+", body[1]), declarations.keys())
            self.assertCountEqual(declarations.values(), expected)
        state = (ROOT / "autoload/game_state.gd").read_text(encoding="utf8")
        self.assertCountEqual(re.findall(r"^\s*GameConstants\.(EFFECT_\w+):", state, re.M),
                              re.findall(r"^const (EFFECT_\w+) :=", constants, re.M))
