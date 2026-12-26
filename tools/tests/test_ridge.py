"""Geometry and artwork shared by the two banks of Old Windmill Ridge."""
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables


class RidgeTests(unittest.TestCase):
    def setUp(self):
        self.room = tables.load_table(ROOT, "rooms")["rooms"]["room_old_windmill_ruin"]
        self.sizes = {"res://" + item["path"]: item.get("expected_size")
                      for item in tables.read_json(ROOT / "data/asset_manifest.json")["assets"].values()}

    def test_bridge_matches_channel(self):
        room = self.room
        bridge = room["wind_puzzle"]["bridge"]
        x, y, w, h = bridge["rect"]
        self.assertEqual(len(room["wall_grid"]), room["height_tiles"])
        for row in room["wall_grid"]:
            self.assertEqual(len(row), room["width_tiles"])
        for col in range(x, x + w):
            self.assertEqual(room["wall_grid"][y-1][col], ".")
            self.assertEqual(room["wall_grid"][y+h][col], ".")
            for row in room["wall_grid"][y:y+h]:
                self.assertIn(row[col], "506")
        width, height = self.sizes[bridge["sprite_path"]]
        self.assertGreaterEqual(width, room["tile_size"] * w)
        self.assertGreaterEqual(height, room["tile_size"] * h)
        self.assertFalse(any(d["sprite_path"] == bridge["sprite_path"] for d in room["decorations"]))

    def test_court_and_interaction_art(self):
        room = self.room
        court = next(d for d in room["decorations"] if d["sprite_path"].endswith("/court.png"))
        size = [room[k] * room["tile_size"] for k in ("width_tiles", "height_tiles")]
        self.assertEqual(self.sizes[court["sprite_path"]], size)
        self.assertEqual(court["pos"], [n//2 for n in size])
        self.assertEqual(court["layer"], "back")
        self.assertNotIn("solid_rect", court)
        props = tables.load_table(ROOT, "interactables")["interactables"]
        for side in ("l", "r"):
            dial = props["ruin_wind_dial_" + side]
            self.assertEqual(self.sizes[dial["sprite_path"]], [80, 80])
        for key in ("ruin_badge_chest", "ruin_survey_plate"):
            obj = props[key]
            self.assertNotEqual(obj["sprite_path"], obj["sprite_variant"]["path"])
