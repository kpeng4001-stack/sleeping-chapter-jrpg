"""Exercise schedule data, shift boundaries, routes and town layout."""

from pathlib import Path
import json
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import validate_project as validator


class TownLifeContracts(unittest.TestCase):
    def setUp(self):
        self.data = {k: json.loads((ROOT / f"data/{k}.json").read_text(encoding="utf-8"))
                     for k in ("shops", "rooms", "town_life")}
        self.config = self.data["town_life"]["town_life"]
        self.plans = self.config["residents"]
        self.town = self.data["rooms"]["rooms"]["room_wheat_town"]

    def reject(self, reason):
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_town_life(self.data)
            self.assertTrue(any(reason in e for e in errors), errors)

    def test_clock_and_light(self):
        self.config["wake_times"] = [600, 1440]
        self.reject("clock")
        self.config["sky"][0]["at"] = 1
        self.reject("sky")
        self.config["sky"][0]["at"] = 0
        self.config["sky"][1]["tint"] = "night"
        self.reject("sky")

    def test_shift_conflicts(self):
        shifts = self.plans["npc_wade"]["periods"]
        shifts[1]["start"] = shifts[0]["end"] - 1
        self.reject("Invalid shift")
        shifts[1]["start"] += 2
        self.reject("Shop hours")
        shifts[1]["start"] -= 1
        shifts[1]["room"] = "room_red_anvil"
        self.reject("location")

    def test_unsafe_route(self):
        stops = self.plans["npc_roland"]["periods"][1]["stops"]
        stops[0][0] = -10
        self.reject("waypoints")
        stops[:2] = [[1200, 624, 3, "right"], [1300, 624, 4, "left"]]
        self.reject("crosses spawn")

    def test_family_addresses(self):
        households = self.config["households"]
        members = [who for h in households.values() for who in h["members"]]
        self.assertCountEqual(members, self.plans)
        self.assertEqual(sum("room" in h for h in households.values()), 4)
        households["home_berry"] = households.pop("home_post")
        self.reject("Household directory")

    def test_family_routes_and_roles(self):
        self.config["households"]["home_post"]["members"]["npc_kip"] = "访客"
        self.reject("Invalid household member")

    def test_home_visit_is_not_a_shop_shift(self):
        shift = self.plans["npc_wade"]["periods"][-1]
        self.assertTrue(shift["home"])
        shift["room"] = "room_home_farm"
        self.reject("Wrong address")
        shift["room"] = "room_home_fisher"
        shift.pop("home")
        self.reject("Unmarked home shift")

    def test_family_door_tracks_facade(self):
        entrance = next(p for p in self.town["portals"] if p["target_room"] == "room_home_post")
        entrance["pos"][0] += 64
        self.reject("Misplaced family door")

    def test_missing_activity(self):
        self.plans.pop("npc_piper")
        self.reject("Roster")

    def test_market_square(self):
        booths = [d for d in self.town["decorations"] if d.get("keeper")]
        positions = {p["npc_id"]: p["pos"] for p in self.town["npcs"]}
        self.assertEqual(len(booths), 4)
        xs, ys = zip(*(b["pos"] for b in booths))
        self.assertEqual((len(set(xs)), len(set(ys))), (2, 2))
        self.assertEqual(len(set(zip(xs, ys))), 4)
        self.assertGreaterEqual(max(xs) - min(xs) - 142, 96)
        self.assertGreaterEqual(max(ys) - min(ys) - 142, 64)
        for booth in booths:
            x, y = booth["pos"]
            key = booth["keeper"]
            self.assertEqual(positions[key], [x, y - 24])
            duties = [s for s in self.plans[key]["periods"] if not s.get("home")]
            self.assertGreaterEqual(len(duties), 2)
            for shift in self.plans[key]["periods"]:
                if shift.get("home"):
                    self.assertTrue(shift["remark"])
                    self.assertTrue(all(abs(p[0] - x) >= 32 or p[1] != y - 24 for p in shift["stops"]))
                else:
                    self.assertEqual(shift["room"], self.town["id"])
                    self.assertTrue(all(abs(p[0] - x) < 32 and p[1] == y - 24 for p in shift["stops"]))
        booths[0]["keeper"] = "npc_brann"
        self.reject("booth decorations")

    def test_market_backdrops_follow_stalls(self):
        props = self.town["decorations"]
        for booth in (d for d in props if d.get("keeper")):
            name = Path(booth["sprite_path"]).name.replace("_stall.png", "_deck.png")
            decks = [d for d in props if Path(d["sprite_path"]).name == name]
            self.assertEqual(len(decks), 1, name)
            deck = decks[0]
            x, y = booth["pos"]
            self.assertEqual(deck["pos"], [x, y - 53], name)
            self.assertEqual(deck["layer"], "back", name)
            self.assertNotIn("solid_rect", deck, name)

    def test_river_matches_guide_and_bridge(self):
        guide = self.town["guide"]
        crossing = []
        for y, row in enumerate(self.town["ground_grid"]):
            for x, cell in enumerate(row):
                wall = self.town["wall_grid"][y][x]
                self.assertEqual(cell in guide["water"], wall in guide["water"], (x, y))
                if cell == "b":
                    self.assertEqual(wall, ".")
                    self.assertIn(cell, guide["roads"])
                    crossing.append((x, y))
        bridges = [d for d in self.town["decorations"] if d["sprite_path"].endswith("/footbridge.png")]
        self.assertEqual(len(bridges), 1)
        self.assertTrue(crossing)
        xs, ys = zip(*crossing)
        self.assertGreater(len(set(ys)), len(set(xs)))
        size = self.town["tile_size"]
        x, y = bridges[0]["pos"]
        self.assertEqual(x, (min(xs) + max(xs) + 1) * size // 2)
        self.assertLessEqual(abs(y - (min(ys) + max(ys) + 1) * size // 2), size // 2)

    def test_private_doorsteps(self):
        homes = [prop for prop in self.town["interactables"] if prop["id"].startswith("home_")]
        definitions = json.loads((ROOT / "data/interactables.json").read_text(encoding="utf-8"))["interactables"]
        steps = [d["pos"] for d in self.town["decorations"] if d["sprite_path"].endswith("/commons/stoop.png")]
        self.assertEqual(len(homes), 10)
        self.assertEqual(len({definitions[h["id"]]["sprite_path"] for h in homes}), len(homes))
        self.assertCountEqual(steps, [[h["pos"][0], h["pos"][1] + 12] for h in homes])
        tile = self.town["tile_size"]
        for house in homes:
            x, y = house["pos"]
            with self.subTest(home=house["id"]):
                self.assertTrue(house["solid"])
                self.assertEqual(self.town["wall_grid"][(y + 32) // tile][x // tile], ".")
                self.assertIn(self.town["ground_grid"][(y + 32) // tile][x // tile], self.town["guide"]["roads"])
                self.assertTrue(definitions[house["id"]]["default"][0]["lines"][0]["text"].strip())

    def test_partitions_are_solid(self):
        rooms = self.data["rooms"]["rooms"]
        for rid in self.config["indoors"]:
            if rid == "room_raine_house":
                continue
            walls = [o for o in rooms[rid]["decorations"] if "/oak_" in o["sprite_path"]]
            self.assertTrue(walls, rid)
            self.assertTrue(all(w.get("solid_rect") and w["layer"] == "ysort" for w in walls))
