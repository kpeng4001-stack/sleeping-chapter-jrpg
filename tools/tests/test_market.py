"""Town services, signposts, beds and art contracts."""

import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables
from art import sources
import validate_project as validator


def read(path):
    return json.loads((ROOT / path).read_text(encoding="utf8"))


class MarketContracts(unittest.TestCase):
    def setUp(self):
        self.data = tables.load_tables(ROOT, ("shops", "items", "rooms", "interactables", "npcs", "enemies"))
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

    def test_forge_requires_weapons_and_vendor(self):
        self.shops["npc_iris"]["forge"] = True
        self.rejected("Forge needs a weapon")
        self.shops["inn_west_bed"]["forge"] = True
        self.rejected("Invalid forge")

    def test_service_inputs_and_effects(self):
        shop = self.shops["npc_nella"]
        for shelves in [None, [], [["linen"] * 4], [False], [["iron_sand", "wheat_roll"]]]:
            with patch.dict(shop, shelves=shelves):
                self.rejected("shelves" if shelves != [["iron_sand", "wheat_roll"]] else "Repeated")
        offer = shop["service"]["offers"]["supplies"]
        for change in [{"price": -1}, {"items": {"old_gear": 1}}, {"items": {"linen_cape": 2}},
                       {"costs": {"reed_bow": 1}}, {"costs": {"linen": False}}, {"items": {}},
                       {"items": {"missing": 1}}, {"survey": "wheat_slime"}]:
            with patch.dict(offer, change):
                self.rejected("Invalid offer")
        self.shops["npc_maud"]["service"]["offers"]["soup"]["restore"]["hp"] = -1
        self.rejected("npc_maud/soup")
        self.shops["npc_soren"]["service"]["offers"]["bees"]["survey"] = "unknown"
        self.rejected("npc_soren/bees")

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
        self.assertEqual(
            {k for k, s in self.shops.items() if s["rest"] and not s.get("wait_only")
             and self.rooms[props[k]["room"]]["region"] == "greenfield"},
            set(beds) - {"raine_bed"},
        )

    def test_waiting_points(self):
        seats = {k for k, s in self.shops.items() if s.get("wait_only")}
        self.assertEqual(len(seats), 13)
        for room in self.rooms.values():
            for prop in room.get("decorations", []):
                if prop["sprite_path"].endswith(("reading_seat.png", "cainos_bench.png")):
                    self.assertTrue(any(p["id"] in seats and p["pos"] == prop["pos"] and p.get("hotspot_only")
                                        for p in room["interactables"]), prop["pos"])
        for change in ({"host": "npc_maud"}, {"wait_only": 1}, {"rest": False}):
            with patch.dict(self.shops["square_bench"], change):
                self.rejected("Invalid waiting point")

    def test_house_facades_and_interior_art(self):
        assets = read("data/asset_manifest.json")["assets"]
        props = self.data["interactables"]["interactables"]
        town = self.rooms["room_wheat_town"]

        def art(key):
            return "res://" + assets["house_" + key]["path"]

        for name, target in (("raine_home", "room_raine_living"), ("windbell_inn", "room_windbell_inn")):
            door, = [p for p in town["portals"] if p["target_room"] == target]
            facade, = [d for d in town["decorations"] if d["sprite_path"] == art(name)]
            self.assertEqual(facade["pos"], door["pos"])
            self.assertEqual(facade["layer"], "ysort")
            self.assertIn("solid_rect", facade)
            self.assertEqual(assets["house_" + name]["expected_size"], [240, 240])

        floors = {"room_raine_house": "attic_floor", "room_raine_living": "living_floor",
                  "room_windbell_inn": "lobby_floor", "room_inn_upstairs": "guestroom_floor"}
        for rid, key in floors.items():
            room = self.rooms[rid]
            floor = room["decorations"][0]
            size = [room["width_tiles"] * 32, room["height_tiles"] * 32]
            self.assertEqual(assets["house_" + key]["expected_size"], size)
            self.assertEqual(floor["sprite_path"], art(key))
            self.assertEqual(floor["layer"], "back")
            self.assertEqual(floor["pos"], [n // 2 for n in size])
            self.assertNotIn("solid_rect", floor)
            for obj in room["interactables"]:
                self.assertTrue(props[obj["id"]]["sprite_path"].startswith("res://assets/sprites/market/houses/"),
                                obj["id"])
        for item, texture in (("inn_west_bed", "bed_west"), ("inn_east_bed", "bed_east"),
                              ("inn_stove_01", "stove"), ("inn_display", "ledger")):
            self.assertEqual(props[item]["sprite_path"], art(texture))

    def test_shop_doors_floors_and_displays(self):
        assets = read("data/asset_manifest.json")["assets"]
        props = self.data["interactables"]["interactables"]
        town = self.rooms["room_wheat_town"]

        def art(key):
            return "res://" + assets["guild_" + key]["path"]

        for shop, room_id, exhibit in [
            ("forge", "room_red_anvil", "furnace"), ("supply", "room_field_goods", "parcels"),
            ("herbs", "room_mint_leaf", "apothecary"), ("bakery", "room_golden_loaf", "oven"),
            ("tailor", "room_blue_stitch", "gown"), ("charts", "room_north_star", "atlas")
        ]:
            with self.subTest(shop=shop):
                door, = [p for p in town["portals"] if p["target_room"] == room_id]
                facade, = [d for d in town["decorations"] if d["sprite_path"] == art(shop)]
                step, = [d for d in town["decorations"] if d["sprite_path"] == art(shop + "_step")]
                self.assertEqual(facade["pos"], door["pos"])
                self.assertEqual(facade["layer"], "ysort")
                self.assertEqual(assets["guild_" + shop]["expected_size"], [240, 240])
                self.assertEqual(step["pos"][0], door["pos"][0])
                self.assertNotIn("solid_rect", step)
                room = self.rooms[room_id]
                floor = room["decorations"][0]
                size = [room[axis + "_tiles"] * room["tile_size"] for axis in ("width", "height")]
                self.assertEqual(assets["guild_" + shop + "_floor"]["expected_size"], size)
                self.assertEqual(floor["sprite_path"], art(shop + "_floor"))
                self.assertEqual(floor["pos"], [n // 2 for n in size])
                self.assertEqual(floor["layer"], "back")
                self.assertNotIn("solid_rect", floor)
                fixture, = [p for p in room["interactables"] if p["id"] == shop + "_display"]
                self.assertEqual(props[fixture["id"]]["sprite_path"], art(exhibit))

    def test_meadow_reuses_town_details(self):
        meadow = {item["sprite_path"]: item for item in self.rooms["room_bell_meadow"]["decorations"]}
        mailbox = self.data["interactables"]["interactables"]["town_mailbox"]["sprite_path"]
        self.assertIn(mailbox, meadow)
        self.assertEqual(meadow[mailbox]["solid_rect"], [-12, -12, 24, 12])
        self.assertEqual(meadow[mailbox]["anchor_pad"], 3)
        flags = "res://assets/sprites/market/landscape/flags.png"
        self.assertIn(flags, [item["sprite_path"] for item in self.rooms["room_wheat_town"]["decorations"]])
        self.assertNotIn("solid_rect", meadow[flags])

    def test_market_source_inventory(self):
        source = Path("docs/market/source")
        catalog = sources.records()
        prompts = read("docs/market/prompts.json")
        self.assertCountEqual((Path(file).name for file in catalog if Path(file).parent == source),
                              (name + ".png" for name in prompts))
        paths = {path for prompt in prompts.values() for path in prompt["refs"]}
        for path in paths:
            self.assertTrue(path in catalog or (ROOT / path).is_file(), path)
        layout = read("tools/art/market/layout.json")
        sheets = set(layout["villagers"]) | set(layout["expressions"]) | {"old_square", "workshops", "raine_home", "windbell_inn"}
        for collection in ("houses", "guild", "commons", "family", "ridge"):
            sheets.update(read(f"tools/art/market/{collection}.json"))
        self.assertEqual(set(prompts), sheets)

    def test_market_art_and_sellers(self):
        assets = read("data/asset_manifest.json")["assets"]
        layout = read("tools/art/market/layout.json")
        for key in layout["height"]:
            self.assertIn("npc_" + key, self.data["npcs"]["npcs"])
            for asset in ("windbell_field_" + key, "portrait_" + key,
                          "windbell_faces_" + key + "_happy"):
                self.assertTrue((ROOT / assets[asset]["path"]).is_file())
            self.assertEqual(assets["portrait_" + key]["path"], f"assets/sprites/portraits/{key}.png")
            self.assertNotIn("windbell_faces_" + key + "_neutral", assets)
        for key in ("fruit", "flower", "grill", "sea"):
            self.assertEqual(assets["market_" + key + "_stall"]["expected_size"], [142, 142])
