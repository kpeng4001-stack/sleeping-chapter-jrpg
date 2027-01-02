"""Exercise regional tables in isolation, including links into a later shard."""

import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import validate_project as validator
from validation import contracts, tables


class RegionalTables(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.home = self.root / "data/regions/greenfield"
        self.away = self.root / "data/regions/ridge"
        self.home.mkdir(parents=True)
        self.away.mkdir(parents=True)
        for directory in (self.home, self.away):
            for name in tables.REGIONAL:
                (directory / f"{name}.json").write_text(json.dumps({name: {}}))

    def test_cross_region_links_and_spawns(self):
        data = tables.load_tables(ROOT)
        gate = "room_west_border_gate"
        for region, path in tables.region_dirs(ROOT).items():
            if region == "greenfield":
                continue
            folder = self.home.parent / region
            folder.mkdir()
            for name in tables.REGIONAL:
                shard = (ROOT / path / f"{name}.json").read_bytes()
                (folder / f"{name}.json").write_bytes(shard)
                for key in json.loads(shard)[name]:
                    data[name][name].pop(key)
        room = data["rooms"]["rooms"].pop(gate)
        room["region"] = "ridge"
        dialogue = room["arrival"]["dialogue"]
        target = {"rooms": {gate: room}, "dialogues": {dialogue: data["dialogues"]["dialogues"].pop(dialogue)},
                  "interactables": {}}
        props = data["interactables"]["interactables"]
        for key in list(props):
            if props[key]["room"] == gate:
                target["interactables"][key] = props.pop(key)
        for name in tables.REGIONAL:
            (self.home / f"{name}.json").write_text(json.dumps(data[name]))
            (self.away / f"{name}.json").write_text(json.dumps({name: target[name]}))
        data.update(tables.load_tables(self.root, tables.REGIONAL))
        rooms = data["rooms"]["rooms"]
        self.assertIn(gate, rooms)
        self.assertGreater(list(rooms).index(gate), list(rooms).index("room_wheat_town"))
        self.assertIn(dialogue, data["dialogues"]["dialogues"])
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_field_encounters(data)
            self.assertEqual(errors, [])
            portal = next(p for r in rooms.values() for p in r["portals"] if p["target_room"] == gate)
            portal["target_spawn"] = "missing"
            validator.check_field_encounters(data)
            self.assertIn("Invalid portal destination", str(errors))

    def test_conflicts_identify_both_files(self):
        for name in tables.REGIONAL:
            for region, folder in (("greenfield", self.home), ("ridge", self.away)):
                doc = {name: {"shared": {"id": "shared", "region": region}}}
                (folder / f"{name}.json").write_text(json.dumps(doc))
            with self.assertRaisesRegex(ValueError, f"ridge/{name}.json.*duplicate.*shared.*data/.*{name}.json"):
                tables.load_table(self.root, name)

    def test_invalid_shard_or_record(self):
        path = self.away / "rooms.json"
        for text, issue in (
            ('{"rooms":{},"extra":{}}', "single"), ('{"rooms":[]}', "single"),
            ('{"rooms":{"a":{},"a":{}}}', "duplicate JSON key"),
            ('{"rooms":{"a":{"id":"b"}}}', "invalid record"),
            ('{"rooms":{"a":{"id":"a","region":"greenfield"}}}', "must belong"),
        ):
            path.write_text(text)
            with self.assertRaisesRegex(ValueError, f"ridge/rooms.json.*{issue}"):
                tables.load_tables(self.root, tables.REGIONAL)
        path.unlink()
        with self.assertRaisesRegex(ValueError, "ridge/rooms.json"):
            tables.load_table(self.root, "rooms")

    def test_region_directory_contract(self):
        with tempfile.TemporaryDirectory() as empty:
            with self.assertRaisesRegex(ValueError, "No regional tables"):
                tables.load_table(Path(empty), "rooms")
        (self.away.parent / "Bad-ID").mkdir()
        with self.assertRaisesRegex(ValueError, "Invalid region ID.*Bad-ID"):
            tables.load_table(self.root, "rooms")

    def test_registry_requires_loader_and_rejects_unknown_files(self):
        (self.root / "autoload").mkdir()
        (self.root / "autoload/data_manager.gd").write_bytes((ROOT / "autoload/data_manager.gd").read_bytes())
        (self.away / "ignored.json").write_text("{}")
        (self.root / "data/rooms.json").write_text("{}")
        errors = contracts.check_registry(self.root, tables.TABLES)
        self.assertIn("data/rooms.json: not registered", str(errors))
        self.assertIn("ignored.json", str(errors))
        self.assertIn("REGION_DIRS", str(errors))
        self.assertIn("ridge", str(errors))
