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

    def test_only_hilda_can_cook_in_battle(self):
        hero = self.data["characters"]["characters"]["raine"]
        for field, value in (("skills", ["skill_skillet_feast"]), ("study_skill", "skill_share"),
                             ("advanced", ["skill_soup"]), ("ex_skills", ["ex_banquet"])):
            with self.subTest(field=field), patch.dict(hero, {field: value}):
                self.assertIn("cooking", str(validator.growth.check(self.data)))

    def test_milestones(self):
        rules = self.data["battle_rules"]["battle_rules"]["growth"]
        row = {"level": 5, "name": "初露锋芒", "stat": "atk", "value": 1}
        for bad in [None, [], [False], [row, row], [row, dict(row, level=4)],
                    [dict(row, name=" ")], [dict(row, value=False)], [dict(row, level=True)],
                    [dict(row, level=rules["cap"] + 1)], [dict(row, stat="level")],
                    [dict(row, value=-1)], [dict(row, bonus=4)], [dict(row, stat=[])]]:
            with self.subTest(bad=bad), patch.dict(rules, milestones=bad):
                self.assertIn("milestones", str(validator.growth.check(self.data)))

    def test_milestone_points(self):
        row = self.data["battle_rules"]["battle_rules"]["growth"]["milestones"][0]
        with patch.dict(row, study_points=2):
            self.assertEqual(validator.growth.check(self.data), [])
        for bad in (0, -1, 1.5, True, 100, "2", None):
            with self.subTest(bad=bad), patch.dict(row, study_points=bad):
                self.assertIn("milestones", str(validator.growth.check(self.data)))

    def test_exp_curve(self):
        rules = self.data["battle_rules"]["battle_rules"]["growth"]
        with patch.dict(rules, exp_factor=0.5, exp_linear=0.5):
            self.assertEqual(validator.growth.check(self.data), [])
        for bad in ({"exp_factor": 0.1, "exp_linear": 0.1}, {"exp_power": 300},
                    {"exp_linear": 1e16}, {"exp_factor": 10 ** 500}):
            with self.subTest(bad=bad), patch.dict(rules, bad):
                self.assertIn("exp_", str(validator.growth.check(self.data)))

    def test_automatic_attributes(self):
        hero = self.data["characters"]["characters"]["noah"]
        self.assertEqual(validator.growth.check(self.data), [])
        for bad in ("atk", "vitality", [], None):
            with self.subTest(bad=bad), patch.dict(hero, attack_attribute=bad):
                self.assertIn("noah.attack_attribute", str(validator.growth.check(self.data)))
        for bad in (0, False, -1, 1.25, 1e12, "2"):
            with self.subTest(bad=bad), patch.dict(hero["per_level"], intelligence=bad):
                self.assertIn("noah.per_level", str(validator.growth.check(self.data)))
        with patch.dict(hero["stats"], strength=True):
            self.assertIn("noah.stats", str(validator.growth.check(self.data)))

    def test_personal_keepsakes(self):
        heroes = self.data["characters"]["characters"]
        row = heroes["raine"]["keepsakes"]["dawn_compass"]
        for bad in ({"element": "dark"}, {"trait": "siphon"}, {"trait": "typo"}, {"trait": "serving"}, {"value": 4}, {"name": ""}, {"typo": 3}):
            with self.subTest(bad=bad), patch.dict(row, bad):
                self.assertIn("raine.keepsakes", str(validator.growth.check(self.data)))
        traits = self.data["battle_rules"]["battle_rules"]["keepsake_traits"]
        for bad in ({"name": ""}, {"description": "字" * 27}, {"stat": "atk"}):
            with patch.dict(traits["relay"], bad):
                self.assertIn("keepsake_traits", str(validator.growth.check(self.data)))
        with patch.dict(heroes["hilda"], keepsakes=heroes["raine"]["keepsakes"]):
            self.assertIn("hilda.keepsakes", str(validator.growth.check(self.data)))

    def test_starting_level(self):
        stats = self.data["characters"]["characters"]["raine"]["stats"]
        for level in (0, -1, 2.5, True, "3", 81):
            with self.subTest(level=level), patch.dict(stats, level=level):
                self.assertIn("raine", str(validator.growth.check(self.data)))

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
        hero["per_level"].pop("agility")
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

    def test_elemental_loadouts(self):
        rules = self.data["battle_rules"]["battle_rules"]
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_battle_data(self.data)
            self.assertEqual(errors, [])
        for bad in (None, "1", 0, True, 1, -1):
            with patch.dict(rules, keepsake_resistance=bad), patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn("keepsake_resistance", str(errors))
        hero = self.data["characters"]["characters"]["raine"]
        with patch.dict(hero, element="moon", weapon_type="none"), patch.object(validator, "ERRORS", []) as errors:
            validator.check_battle_data(self.data)
            self.assertIn("raine.element", str(errors))
            self.assertIn("raine.weapon_type", str(errors))

    def test_forge_costs(self):
        rules = self.data["battle_rules"]["battle_rules"]
        flat = [dict(row, price=10) for row in rules["forge"]]
        falling = [dict(row, material=3 - i) for i, row in enumerate(rules["forge"])]
        for costs in [None, [], rules["forge"][:2], rules["forge"] * 2, [{}] * 3, flat, falling,
                      [{"price": False, "material": 1}] * 3, [{"price": 9, "material": -1}] * 3]:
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
                       {"guarantee": True}, {"guarantee": 1}, {"guarantee": 2.5},
                       {"grades": []}, {"grades": loot["grades"][:2]}, {"grades": [None, None]}]:
            with patch.dict(loot, change), patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn("field_loot", str(errors))
        for fight, item in [("road_grass", "iron_sand"), ("windbell_slimes", "reed_bow")]:
            self.data["encounters"]["encounters"][fight]["gear_drop"] = item
            with patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn(fight, str(errors))

    def test_specialties(self):
        rules = self.data["battle_rules"]["battle_rules"]
        good = {"stat": "crit", "value": 4}
        for bad in [None, [], {}, {"reed_bow": good}, {"missing": good},
                    *({"route_pin": bonus} for bonus in [None, {}, {**good, "extra": 1},
                      {**good, "stat": "atk"}, {**good, "stat": []}, {**good, "value": True},
                      {**good, "value": 0}, {**good, "value": 101}])]:
            with self.subTest(bad=bad), patch.dict(rules, gear_specialties=bad), patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn("gear_specialties", str(errors))

    def test_equipment_pairs(self):
        rules = self.data["battle_rules"]["battle_rules"]
        bow = rules["gear_pairs"]["reed_bow"]
        with patch.dict(rules["gear_pairs"]), patch.object(validator, "ERRORS", []) as errors:
            validator.check_battle_data(self.data)
            self.assertFalse(errors)
            del rules["gear_pairs"]["vent_shield"]
            validator.check_battle_data(self.data)
            self.assertIn("gear_pairs missing weapon", str(errors))
        with patch.dict(bow, value=3), patch.object(validator, "ERRORS", []) as errors:
            validator.check_battle_data(self.data)
            self.assertIn("gear_pairs combination or bonus", str(errors))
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

    def test_boost_blaze_passive_contract(self):
        seal = self.data["items"]["items"]["blaze_wind_seal"]["passive"]
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_battle_data(self.data)
            self.assertEqual(errors, [])
        for change in ({"min_bp": 0}, {"min_bp": 4}, {"damage_percent": 0}, {"damage_percent": 46},
                       {"burn_turns": 0}, {"extra": 1}):
            with self.subTest(change=change), patch.dict(seal, change), patch.object(validator, "ERRORS", []) as errors:
                validator.check_battle_data(self.data)
                self.assertIn("blaze_wind_seal", str(errors))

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

    def test_active_and_passive_medals(self):
        theme = (ROOT / "assets/themes/jrpg_theme.tres").read_text(encoding="utf8")
        self.assertEqual(validator.growth.check_medals(self.data, theme), [])
        for key in ("skill_tailwind", "relay", "dew", "skill_tack", "skill_rebound", "hive_return"):
            with self.subTest(key=key):
                missing = theme.replace(f"Technique/icons/{key} =", "Technique/icons/wrong =")
                self.assertIn(f"Technique/icons/{key}", str(validator.growth.check_medals(self.data, missing)))

    def test_shared_skill_medals(self):
        theme = (ROOT / "assets/themes/jrpg_theme.tres").read_text(encoding="utf8")
        for bad in (theme.replace('SubResource("sig_skill_valve")', 'SubResource("sig_skill_pressure")'),
                    theme.replace('region = Rect2(96, 0, 96, 96)', 'region = Rect2(0, 0, 96, 96)')):
            self.assertIn("shared medal", str(validator.growth.check_medals(self.data, bad)))

    def test_command_seals(self):
        theme = (ROOT / "assets/themes/jrpg_theme.tres").read_text(encoding="utf8")
        for bad in (theme.replace("Command/icons/SKILL", "Wrong/icons/SKILL"),
                    theme.replace('SubResource("seal_SKILL")', 'SubResource("seal_ITEM")')):
            self.assertIn("Command/icons/SKILL", str(validator.growth.check_medals(self.data, bad)))

    def test_quest_seals(self):
        theme = (ROOT / "assets/themes/jrpg_theme.tres").read_text(encoding="utf8")
        for bad in (theme.replace("Quest/icons/ready", "Wrong/icons/ready"),
                    theme.replace('SubResource("wax_ready")', 'SubResource("wax_done")')):
            self.assertIn("Quest/icons/ready", str(validator.growth.check_medals(self.data, bad)))

    def test_companion_courses(self):
        heroes = self.data["characters"]["characters"]
        skills = self.data["skills"]["skills"]
        self.assertEqual(validator.growth.check(self.data), [])
        for row, key, bad in [(heroes["noah"], "study_skill", "skill_briar"),
                              (heroes["amu"], "talents", {}),
                              (heroes["tov"], "trait", "apiary"),
                              (heroes["saen"], "skills", heroes["eve"]["skills"]),
                              (heroes["miye"], "initial_in_party", True),
                              (skills["skill_captain_shanty"], "technique", "route"),
                              (skills["skill_pocket_check"], "target", "all_enemies"),
                              (skills["skill_lullaby_spore"], "target", "single_enemy"),
                              (skills["skill_valve"], "target", "all_allies"),
                              (skills["skill_express"], "technique", "handrail"),
                              (heroes["fina"], "study_paths", []),
                              (heroes["kasim"], "talents", heroes["noah"].get("talents")),
                              (skills["skill_tailwind"], "target", "all_enemies"),
                              (skills["skill_stoke"], "technique", "tailwind")]:
            with self.subTest(key=key), patch.dict(row, {key: bad}):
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
        with patch.dict(self.data["items"]["items"]["frost_staff"], native="white_sand"):
            self.assertIn("reforge", str(validator.growth.check(self.data)))
        with patch.dict(stage, staff=0):
            self.assertIn("reforge", str(validator.growth.check(self.data)))

    def test_companion_ex_skills(self):
        heroes = self.data["characters"]["characters"]
        self.assertEqual(validator.growth.check(self.data), [])
        for bad in ([], ["missing_ex"], ["skill_arc_spark"]):
            with self.subTest(bad=bad), patch.dict(heroes["noah"], ex_skills=bad):
                self.assertIn("noah.ex_skills", str(validator.growth.check(self.data)))
        theme = (ROOT / "assets/themes/jrpg_theme.tres").read_text(encoding="utf8")
        self.assertEqual(validator.growth.check_medals(self.data, theme), [])
        self.assertIn("ex_polar_stars", str(validator.growth.check_medals(self.data, theme.replace("Technique/icons/ex_polar_stars", "Technique/icons/missing_ex"))))
