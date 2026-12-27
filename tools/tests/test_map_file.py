"""Exercise the map editor's actual regional document without writing into the project."""

from copy import deepcopy
import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import map_file
from validation import schema, tables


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

    def test_canonical_layout_checks_match_editor(self):
        data = tables.load_tables(ROOT)
        room = data["rooms"]["rooms"]["room_raine_house"]
        with patch.object(map_file.validator, "ERRORS", []) as errors:
            map_file.validator.check_loaded_data(data)
            self.assertEqual(errors, [])
            for field, value, message in [
                    ("player_spawn", [8, 90], "出生点"),
                    ("collision_rects", [[0, 0, -1, 32]], "碰撞框"),
                    ("collision_rects", [[1, 2, 32, 99999]], "碰撞框"),
                    ("interactables", [dict(room["interactables"][0], pos=[-1, 0]), *room["interactables"][1:]], "坐标"),
                    ("portals", room["portals"] * 2, "重复"),
                    ("width_tiles", False, "width_tiles"),
                    ("origin", [None, 20], "origin"),
                    ("ambient_color", ["red", 0, 1], "ambient_color"),
                    ("cloud_shadows", 1, "cloud_shadows"),
                    ("collision_rects", None, "collision_rects")]:
                errors.clear()
                with self.subTest(field=field, value=str(value)[:80]), patch.dict(room, {field: value}):
                    map_file.validator.check_loaded_data(data)
                    self.assertIn(message, str(errors))

    def test_layout_numeric_shapes_and_layers(self):
        data = tables.load_tables(ROOT)
        room = data["rooms"]["rooms"][self.town["id"]]
        for group, field, value in [
                ("npcs", "collider_size", [0, 1]), ("interactables", "indicator_offset", [True, 0]),
                ("interactables", "solid", 1), ("decorations", "layer", "behind"),
                ("decorations", "solid_rect", [1, 0, 12, 0]), ("lights", "scale", -1),
                ("lights", "color", [1, 0]), ("portals", "target_spawn", []),
                ("decorations", "anchor_pad", False), ("decorations", "z_index", 4097),
                ("decorations", "rotate_speed", "1"), ("decorations", "sway_strength", []),
                ("decorations", "sway_speed", {}), ("lights", "energy", None),
                ("lights", "keeper", "  "), ("npcs", "collider_offset", [0]),
                ("portals", "show_label", 1), ("portals", "requires_flag", []),
                ("portals", "size", [0, 8]), ("portals", "id", "")]:
            with self.subTest(field=field), patch.dict(room[group][0], {field: value}):
                self.assertIn(field, str(schema.check(data, ROOT)))

    def test_json_patch_distinguishes_boolean_and_number(self):
        self.assertEqual(map_file.patch_json('{"a": 1}', {"a": True}), '{"a": true}')
        self.assertEqual(map_file.patch_json('{"a":[false, 2.0]}', {"a": [0, 2]}), '{"a":[0, 2.0]}')
        with self.assertRaisesRegex(ValueError, "布局以外"):
            map_file.prepare(dict(self.town, cloud_shadows=int(self.town["cloud_shadows"])), self.revision)

    def test_no_op_save_still_detects_external_change(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "rooms.json"
            path.write_bytes(b"new text")
            with self.assertRaisesRegex(ValueError, "保存取消"):
                map_file.save(path, self.source, self.source)
            self.assertEqual(path.read_bytes(), b"new text")

    def test_failed_replace_and_export_leave_no_partial_files(self):
        with tempfile.TemporaryDirectory() as folder:
            target = Path(folder) / "rooms.json"
            target.write_bytes(self.source)
            with patch.object(map_file.os, "replace", side_effect=OSError("read only")):
                with self.assertRaisesRegex(OSError, "read only"):
                    map_file.save(target, self.source, b"changed")
            self.assertEqual(target.read_bytes(), self.source)
            exported = Path(folder) / "draft.json"

            def export():
                args = ["map_file.py", str(target), self.revision, "--export", str(exported)]
                with patch.object(sys, "argv", args), patch.object(map_file, "prepare", return_value=(target, b"", self.source)):
                    map_file.main()

            with patch.object(map_file.os, "fsync", side_effect=OSError("disk full")):
                with self.assertRaisesRegex(SystemExit, "disk full"):
                    export()
            self.assertEqual(list(target.parent.iterdir()), [target])
            exported.write_bytes(b"earlier")
            with self.assertRaises(SystemExit):
                export()
            self.assertEqual(exported.read_bytes(), b"earlier")
