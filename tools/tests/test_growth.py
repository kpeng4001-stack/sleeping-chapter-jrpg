"""Malformed content should fail before entering the game."""

import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import validate_project as validator


class GrowthContracts(unittest.TestCase):
    def setUp(self):
        self.data = {p.stem: json.loads(p.read_text(encoding="utf8")) for p in (ROOT / "data").glob("*.json")}

    def test_broken_rank_and_flag_budget(self):
        rules = self.data["battle_rules"]["battle_rules"]["growth"]
        rules["point_flags"] *= 2
        rules["rank_levels"] = [1]
        rules["rank_bonus"] = [0, True]
        self.assertEqual(len(validator.growth.check(self.data)), 3)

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

    def test_weapon_and_reward_references(self):
        self.data["items"]["items"]["reed_bow"]["passive"]["weapon_type"] = "none"
        self.data["battle_rules"]["battle_rules"]["growth"]["point_flags"].append("flag_unknown_reward")
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_battle_data(self.data)
            validator.check_story(self.data)
            self.assertIn("reed_bow", str(errors))
            self.assertIn("flag_unknown_reward", str(errors))
