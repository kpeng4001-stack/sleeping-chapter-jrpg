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
            for shift in self.plans[key]["periods"]:
                self.assertTrue(all(abs(p[0] - x) < 32 and p[1] == y - 24 for p in shift["stops"]))
        booths[0]["keeper"] = "npc_brann"
        self.reject("booth decorations")

    def test_partitions_are_solid(self):
        rooms = self.data["rooms"]["rooms"]
        for rid in self.config["indoors"]:
            if rid == "room_raine_house":
                continue
            walls = [o for o in rooms[rid]["decorations"] if "/oak_" in o["sprite_path"]]
            self.assertTrue(walls, rid)
            self.assertTrue(all(w.get("solid_rect") and w["layer"] == "ysort" for w in walls))
