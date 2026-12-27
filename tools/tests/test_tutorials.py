import copy
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import contracts, tables


class IllustratedGuide(unittest.TestCase):
    def setUp(self):
        self.entries = tables.load_table(ROOT, "tutorials")["tutorials"]

    def test_catalog(self):
        self.assertEqual(contracts.check_tutorials(self.entries, ROOT), [])

    def test_corrupt_page(self):
        for field, value in (("image", "res://assets/tutorials/missing.png"), ("text", ""), ("image", "../x.png")):
            entries = copy.deepcopy(self.entries)
            entries["walk"]["pages"][0][field] = value
            self.assertIn("walk page 1", str(contracts.check_tutorials(entries, ROOT)))

    def test_unused_trigger(self):
        entries = copy.deepcopy(self.entries)
        entries["pay"]["event"] = "board"
        self.assertIn("unused trigger: delivery", str(contracts.check_tutorials(entries, ROOT)))

    def test_unknown_chapter_or_trigger(self):
        for key in ("event", "chapter"):
            entries = copy.deepcopy(self.entries)
            entries["walk"][key] = "not_available"
            self.assertIn("walk:", str(contracts.check_tutorials(entries, ROOT)))
