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
