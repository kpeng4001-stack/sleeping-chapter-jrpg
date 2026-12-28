"""Continuity of the playable prologue and the personal quests."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables


class StoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = tables.load_tables(ROOT)
        cls.props = cls.data["interactables"]["interactables"]

    def test_skipping_keeps_the_family_and_the_decree_in_view(self):
        intro = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]
        book = self.data["journey"]["journey"]
        beats = book["morning"]["steps"]
        words = str(intro["lines"]) + str(beats["compass"]["lines"])
        for detail in ("星镜海", "十年", "罗盘", book["inscription"]):
            self.assertIn(detail, words)
        self.assertIn("下楼", beats["letter"]["goal"])
        self.assertEqual(intro["lines"][0]["sfx"], "latch")
        self.assertIn("序章", intro["title"])
        town = self.data["dialogues"]["dialogues"]["dlg_wheat_town_intro"]
        self.assertIn("信箱", str(town["lines"]))
        for scene in (intro, town, beats["compass"], beats["letter"], beats["delivery"]):
            self.assertNotIn("hilda", str(scene.get("staging", {})))
            self.assertNotIn("hilda", str(scene["lines"]))
        self.assertIn("霜镜高地", str(beats["letter"]["lines"]))
        self.assertIn("南坡", str(beats["breakfast"]["lines"]))
        self.assertIn("面粉", str(beats["delivery"]["lines"]))
        self.assertIn("南坡", str(beats["answer"]["lines"]))
        for branch in beats["answer"]["choices"]:
            self.assertIn("东门", str(branch["lines"]))
        jar = self.props["pickle_jar_01"]["default"][0]
        self.assertIn("东门", jar["lines"][-1]["text"])

    def test_window_remembers_the_playable_walk_home(self):
        prelude = self.data["journey"]["journey"]["prelude"]
        self.assertIn("家门口", str(prelude["turn"]))
        window = self.props["raine_window"]["quest"]
        self.assertNotIn("只画到桥头", str(window))
        self.assertIn("家门口", str(window["lines"]))

    def test_characters_do_not_announce_skill_unlocks_or_controls(self):
        for key, prop in self.props.items():
            for choice in prop.get("quest", {}).get("choices", []):
                self.assertNotIn("EX「", str(choice["lines"]), key)
                self.assertNotIn("等在关口签了名", str(choice["lines"]), key)
        self.assertNotIn("JRPG", str(self.props["town_well"]))
        for scene in self.data["dialogues"]["dialogues"].values():
            for line in scene["lines"]:
                if line.get("speaker") != "旁白":
                    self.assertNotRegex(line["text"], r"按 (Z|Tab|M)")

    def test_character_ages_and_wait_captions_fit_setting(self):
        joe = self.data["characters"]["characters"]["postman_joe"]
        self.assertGreaterEqual(joe["age"], 50)
        benches = [shop["caption"] for shop in self.data["shops"]["shops"].values() if shop.get("wait_only")]
        self.assertEqual(len(benches), len(set(benches)))
