"""Malformed content should fail before entering the game."""

from pathlib import Path
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables
import validate_project as validator


class GrowthContracts(unittest.TestCase):
    def setUp(self):
        self.data = tables.load_tables(ROOT)

    def test_milestones(self):
        rules = self.data["battle_rules"]["battle_rules"]["growth"]
        row = {"level": 5, "name": "初露锋芒", "stat": "atk", "value": 1}
        for bad in [None, [], [False], [row, row], [row, dict(row, level=4)],
                    [dict(row, name=" ")], [dict(row, value=False)], [dict(row, level=True)],
                    [dict(row, level=rules["cap"] + 1)], [dict(row, stat="level")],
                    [dict(row, value=-1)], [dict(row, bonus=4)], [dict(row, stat=[])]]:
            with self.subTest(bad=bad), patch.dict(rules, milestones=bad):
                self.assertIn("milestones", str(validator.growth.check(self.data)))

    def test_broken_rank_and_flag_budget(self):
        rules = self.data["battle_rules"]["battle_rules"]["growth"]
        rules["point_flags"] *= 2
        rules["rank_levels"] = [1]
        rules["rank_bonus"] = [0, True]
        self.assertEqual(len(validator.growth.check(self.data)), 3)

    def test_quest_exp_needs_valid_rewards_and_completion_flags(self):
        rules = self.data["battle_rules"]["battle_rules"]["growth"]
        for broken in [None, {}, {"flag_other": 5}, {rules["unlock_flag"]: True}, {rules["unlock_flag"]: -1}]:
            rules["quest_exp"] = broken
            self.assertIn("quest_exp", str(validator.growth.check(self.data)))
        rules["quest_exp"] = {"flag_unknown": 50, "flag_meadow_flock": 10}
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_story(self.data)
            self.assertIn("flag_unknown", str(errors))
            self.assertIn("flag_meadow_flock", str(errors))

    def test_repeated_tree_node(self):
        self.data["characters"]["characters"]["raine"]["study_paths"][-1].append("co_draw")
        self.assertIn("study_paths", str(validator.growth.check(self.data)))

    def test_invalid_guide_pin(self):
        self.data["rooms"]["rooms"]["room_wheat_town"]["hints"][-1]["pin"] = "bad"
        self.assertIn("hints", str(validator.growth.check(self.data)))

    def test_courses_and_navigation(self):
        hero = self.data["characters"]["characters"]["raine"]
        hero["study_skill"] = "heavy_sweep"
        hero["per_level"].pop("spd")
        hero["talents"]["ink"]["values"] = [1]
        self.data["rooms"]["rooms"]["room_wheat_town"]["hints"].pop()
        messages = str(validator.growth.check(self.data))
        for field in ("study_skill", "per_level", "talents.ink", "hints"):
            self.assertIn(field, messages)

    def test_alchemy_paths_and_renewable_inputs(self):
        recipes = self.data["shops"]["shops"]["npc_orio"]["alchemy"]
        for change in [{"price": False}, {"tier": -1}, {"tier": 0}, {"costs": {"old_gear": 1}},
                       {"required_level": 3}, {"costs": {"wind_dust": -1}}, {"product": "unknown"},
                       {"catalyst": "wheat_roll"}, {"product": "gel_salve"}, {"unknown": 1}]:
            with self.subTest(change=change), patch.dict(recipes["gale_bow_4"], change), patch.object(validator, "ERRORS", []) as errors:
                validator.check_alchemy(self.data)
                self.assertIn("[Alchemy]", str(errors))
        del recipes["amber_shield_4"]
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_alchemy(self.data)
            self.assertIn("unordered tier", str(errors))

    def test_forge_costs(self):
        rules = self.data["battle_rules"]["battle_rules"]
        for costs in [None, [], [{}], [{"price": False, "material": 1}], [{"price": 9, "material": -1}]]:
            with patch.dict(rules, forge=costs), patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn("forge", str(errors))

    def test_every_enemy_guarantees_a_material(self):
        for enemy in self.data["enemies"]["enemies"].values():
            with patch.dict(enemy, drops=[{"id": "iron_sand", "chance": 0.9}, {"id": "wheat_roll", "chance": 1}]), patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn("guaranteed material drop", str(errors))
                self.assertIn(enemy["id"], str(errors))

    def test_field_loot(self):
        loot = self.data["battle_rules"]["battle_rules"]["field_loot"]
        for change in [{"material": "missing"}, {"chance": True}, {"salvage": -1},
                       {"grades": []}, {"grades": loot["grades"][:2]}, {"grades": [None, None]}]:
            with patch.dict(loot, change), patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn("field_loot", str(errors))
        for fight, item in [("road_grass", "iron_sand"), ("windbell_slimes", "reed_bow")]:
            self.data["encounters"]["encounters"][fight]["gear_drop"] = item
            with patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn(fight, str(errors))

    def test_equipment_pairs(self):
        rules = self.data["battle_rules"]["battle_rules"]
        bow = rules["gear_pairs"]["reed_bow"]
        for bad in [None, [], {"iron_wrist": bow}, {"reed_bow": {}}, {"missing": bow},
                    {"reed_bow": bow, "riveted_shield": bow},
                    *({"reed_bow": {**bow, **change}} for change in [
                        {"accessory": []}, {"accessory": "reed_bow"}, {"accessory": "missing"},
                        {"stat": "max_hp"}, {"value": True}, {"value": -1}, {"extra": 1}])]:
            with self.subTest(bad=bad), patch.object(validator, "ERRORS", []) as errors:
                rules["gear_pairs"] = bad
                validator.check_battle_data(self.data)
                self.assertIn("gear_pairs", str(errors))

    def test_weapon_and_reward_references(self):
        self.data["items"]["items"]["reed_bow"]["passive"]["weapon_type"] = "none"
        self.data["battle_rules"]["battle_rules"]["growth"]["point_flags"].append("flag_unknown_reward")
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_battle_data(self.data)
            validator.check_story(self.data)
            self.assertIn("reed_bow", str(errors))
            self.assertIn("flag_unknown_reward", str(errors))

    def test_loadout_contract(self):
        heroes = self.data["characters"]["characters"]
        skills = self.data["skills"]["skills"]
        for record, field, bad in [(heroes["raine"], "ex_skills", ["ex_skyline", "ex_banquet"]),
                                   (heroes["hilda"], "advanced", ["skill_survey_eye"]),
                                   (skills["skill_cover"], "target", "single_enemy"),
                                   (skills["ex_return"], "line", ""),
                                   (skills["skill_delay"], "learn_level", self.data["battle_rules"]["battle_rules"]["growth"]["cap"] + 1)]:
            with self.subTest(field=field), patch.dict(record, {field: bad}):
                self.assertTrue(validator.growth.check(self.data))

    def test_weapon_affix_contract(self):
        weapon = self.data["items"]["items"]["reed_bow"]
        for value in [None, {}, {"type": "missing"}, {"type": "volley", "values": [10, 9]}, {"type": "volley", "values": [1, True]}]:
            with patch.dict(weapon, affix=value), patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn("affix", str(errors))

    def test_weapon_trials(self):
        items = self.data["items"]["items"]
        shield = items["honey_shield"]["awakening"]
        for changes in ({"effect": "patience"}, {"steps": []}, {"title": ""}, {"steps": [None, {}]}):
            with patch.dict(shield, changes):
                self.assertIn("awakening", str(validator.growth.check(self.data)))
        for step, changes in ((0, {"object": "missing"}), (1, {"region": "red_canyon"}),
                              (1, {"feat": "skyline"}), (1, {"encounter": "windmill_guardian"})):
            with patch.dict(shield["steps"][step], changes):
                self.assertIn("awakening", str(validator.growth.check(self.data)))

    def test_reforge_contract(self):
        rules = self.data["battle_rules"]["battle_rules"]
        stage = rules["reforge"][0]
        for change in ({"region": "greenfield"}, {"region": "coral_port"}, {"bow": 0}, {"shield": 99},
                       {"price": False}, {"costs": {}}, {"costs": {"reed_bow": 1}}, {"costs": {"iron_sand": 0}}):
            with self.subTest(change=change), patch.dict(stage, change):
                self.assertIn("reforge", str(validator.growth.check(self.data)))
        with patch.dict(self.data["shops"]["shops"]["copper_anvil"], lesson="herbs_display"):
            self.assertIn("reforge", str(validator.growth.check(self.data)))
        with patch.dict(self.data["items"]["items"]["cable_bow"], native="white_sand"):
            self.assertIn("reforge", str(validator.growth.check(self.data)))
