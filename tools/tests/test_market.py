"""Town services, signposts, beds and art contracts."""

import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import validate_project as validator


def read(path):
    return json.loads((ROOT / path).read_text(encoding="utf8"))


class MarketContracts(unittest.TestCase):
    def setUp(self):
        self.data = {k: read(f"data/{k}.json") for k in ("shops", "items", "rooms", "interactables", "npcs")}
        self.shops = self.data["shops"]["shops"]
        self.rooms = self.data["rooms"]["rooms"]

    def rejected(self, reason):
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_shops(self.data)
            self.assertTrue(any(reason in message for message in errors), errors)

    def test_invalid_stock_and_prices(self):
        forge = self.shops["npc_brann"]
        for bad in [[], ["iron_wrist"] * 2, ["missing"], ["old_copper_coin"]]:
            with self.subTest(goods=bad):
                forge["goods"] = bad
                self.rejected("Invalid stock" if len(bad) != 1 else "Invalid merchandise")
        forge.update(goods=["iron_wrist"], resale=1)
        self.rejected("Invalid service")

    def test_keeper_and_host(self):
        self.data["interactables"]["interactables"]["npc_brann"]["room"] = "room_mint_leaf"
        self.rejected("Invalid keeper")
        self.shops["inn_west_bed"]["host"] = "missing"
        self.rejected("Invalid rest point")

    def test_pins_and_landing(self):
        self.rooms["room_wheat_town"]["guide"]["pins"].pop("npc_tarek")
        self.rooms["room_wheat_town"]["guide"]["pins"]["missing"] = "未注册"
        self.rejected("Invalid map guide")
        self.rooms["room_raine_living"]["portals"][0]["target_spawn"] = "missing"
        self.rejected("Unknown portal spawn")

    def test_beds_upstairs(self):
        props = self.data["interactables"]["interactables"]
        beds = {}
        for rid, room in self.rooms.items():
            for obj in room.get("interactables", []):
                if "bed_" in props[obj["id"]].get("sprite_path", ""):
                    beds[obj["id"]] = rid
            for decoration in room.get("decorations", []):
                self.assertNotIn("bed_", decoration["sprite_path"])
        self.assertEqual(beds, {"raine_bed": "room_raine_house", "inn_west_bed": "room_inn_upstairs",
                                "inn_east_bed": "room_inn_upstairs"})
        self.assertEqual({k for k, s in self.shops.items() if s["rest"]}, set(beds) - {"raine_bed"})

    def test_market_art_and_sellers(self):
        assets = read("data/asset_manifest.json")["assets"]
        layout = read("tools/art/market/layout.json")
        for key in layout["height"]:
            self.assertIn("npc_" + key, self.data["npcs"]["npcs"])
            for asset in ("windbell_field_" + key, "portrait_" + key, "windbell_faces_" + key + "_neutral",
                          "windbell_faces_" + key + "_happy"):
                self.assertTrue((ROOT / assets[asset]["path"]).is_file())
        for key in ("fruit", "flower", "grill", "sea"):
            self.assertEqual(assets["market_" + key + "_stall"]["expected_size"], [142, 142])
        for name, prompt in read("docs/market/prompts.json").items():
            self.assertTrue((ROOT / "docs/market/source" / (name + ".png")).is_file())
            for path in prompt["refs"]:
                self.assertTrue((ROOT / path).is_file(), path)
