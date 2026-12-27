"""Exercise the map editor's actual regional document without writing into the project."""

from copy import deepcopy
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import map_file
from validation import tables


class MapFile(unittest.TestCase):
    def setUp(self):
        self.path = ROOT / "data/regions/greenfield/rooms.json"
        self.source = self.path.read_bytes()
        self.revision = hashlib.sha256(self.source).hexdigest()
        self.document = tables.read_json(self.path)
        self.town = deepcopy(self.document["rooms"]["room_wheat_town"])

    def test_wheat_town_identity_and_single_cell(self):
        path, original, copy = map_file.prepare(self.town, self.revision)
        self.assertEqual((path, original, copy), (self.path, self.source, self.source))
        row = self.town["ground_grid"][0]
        self.town["ground_grid"][0] = "h" + row[1:] if row[0] != "h" else "g" + row[1:]
        result = map_file.prepare(self.town, self.revision)[2]
        self.assertEqual(sum(x != y for x, y in zip(result, original)), 1)
        self.assertEqual(len(result), len(original))
        self.assertEqual(map_file.patch_json(result.decode(), self.document).encode(), original)

    def test_new_layer_and_boxes_preserve_every_other_record(self):
        self.town["overhead_grid"] = ["." * self.town["width_tiles"]] * self.town["height_tiles"]
        self.town["collision_rects"] = [[12, 34, 12, 8]]
        self.town["interactables"][0]["pos"][0] += 1
        result = map_file.prepare(self.town, self.revision)[2]
        self.document["rooms"][self.town["id"]] = self.town
        self.assertEqual(json.loads(result), self.document)

    def test_invalid_draft_and_stale_revision(self):
        with self.assertRaisesRegex(ValueError, "外部修改"):
            map_file.prepare(self.town, "stale")
        for field, value, message in [
                ("collision_rects", [[0, 0, -1, 32]], "碰撞框"),
                ("name", "修改", "布局以外"),
                ("player_spawn", [0, 0], "出生点"),
                ("wall_grid", ["?"], "unknown symbols")]:
            with self.assertRaisesRegex(ValueError, message):
                map_file.prepare({**self.town, field: value}, self.revision)
        self.town["portals"][0]["target_spawn"] = "missing"
        with self.assertRaisesRegex(ValueError, "portal"):
            map_file.prepare(self.town, self.revision)

    def test_atomic_save_and_concurrent_change(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "rooms.json"
            path.write_bytes(self.source)
            map_file.save(path, self.source, b"edited")
            with self.assertRaisesRegex(ValueError, "保存取消"):
                map_file.save(path, self.source, b"stale")
            self.assertEqual(path.read_bytes(), b"edited")
            self.assertEqual(list(path.parent.iterdir()), [path])
