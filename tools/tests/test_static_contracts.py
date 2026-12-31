"""Negative cases for project data, asset metadata and test discovery."""

from contextlib import redirect_stdout
from io import StringIO
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from validation import tables
from art import tileset
import check_integrity as integrity
import validate_project as validator


class StaticContracts(unittest.TestCase):
    def setUp(self):
        self.errors = []
        errors = patch.object(validator, "ERRORS", self.errors)
        errors.start()
        self.addCleanup(errors.stop)

    def test_lint_reports_independent_failures_in_one_run(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(validator, "ROOT", Path(tmp)):
            root = Path(tmp)
            (root / "project.godot").touch()
            (root / "README.md").touch()
            (root / "docs").mkdir()
            (root / "docs/unused.md").touch()
            (root / "scripts/core").mkdir(parents=True)
            (root / "scripts/core/unused.gd").write_text(
                'func probe() -> void:\n\twhile true:\n\t\tload("res://unused.tres")\n')
            (root / "scripts/old.gd.bak").touch()
            for valid in (True, False):
                self.errors.clear()
                output = StringIO()

                def load_data():
                    if not valid:
                        self.errors.append("[Data] invalid characters")
                    return {} if valid else {"characters": None}

                with patch.object(validator, "check_json_data", load_data), redirect_stdout(output):
                    with self.assertRaises(SystemExit) as failure:
                        validator.main()
                self.assertEqual(failure.exception.code, 1)
                report = output.getvalue()
                for message in ("[Type]", "[API]", "expensive operation in loop", "unconditional loop",
                                "[Cleanup] docs/unused.md", "[Cleanup] scripts/old.gd.bak"):
                    self.assertIn(message, report)
                self.assertEqual("[Cleanup] scripts/core/unused.gd" in report, valid)
                self.assertEqual("[Data] invalid characters" in report, not valid)
                self.assertEqual("Runtime reachability requires valid data" in report, not valid)

    def test_lpc_atlas_matches_shipped_collisions(self):
        folder = Path("assets/third_party/lpc/tilesets")
        texture = folder / "greenfield_lpc_tiles.png"
        resource = validator.ROOT / folder / "greenfield_lpc_tileset.tres"
        self.assertTrue((validator.ROOT / texture).is_file())
        self.assertEqual(tileset.greenfield_atlas(texture).encode("utf8"), resource.read_bytes())

    def test_duplicate_nested_key(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp, "data")
            folder.mkdir()
            (folder / "items.json").write_text('{"actors":[{"id":"first","id":"second"}]}')
            with self.assertRaisesRegex(ValueError, "items.json.*duplicate JSON key 'id'"):
                tables.load_tables(Path(tmp), ["items"])
            with self.assertRaisesRegex(ValueError, "skills.json"):
                tables.load_tables(Path(tmp), ["skills"])

    def test_choice_detail_needs_a_visible_source_and_a_choice(self):
        prop = {"sprite_path": "res://assets/sprites/props/survey_plate.svg"}
        entry = {"choice_detail": True, "choices": [{}, {}]}
        validator.check_choice_detail("plate", prop, entry)
        self.assertFalse(self.errors)
        for obj, bad in (({}, entry), (prop, entry | {"choices": [{}]}), (prop, entry | {"choice_detail": 1})):
            self.errors.clear()
            validator.check_choice_detail("plate", obj, bad)
            self.assertIn("choice_detail", str(self.errors))

    def test_roadside_cues(self):
        data = tables.load_tables(validator.ROOT)
        validator.check_story(data)
        self.assertFalse(self.errors)
        guard = data["dialogues"]["dialogues"]["dlg_road_guard"]
        guard["lines"][0]["motion"] = {"prop2": [1, 2], "hilda": [1]}
        story = data["encounters"]["encounters"]["windmill_guardian"]["story"]
        story.update(first_break="", roadside=1)
        validator.check_story(data)
        for field in ("motion", "first_break", "roadside"):
            self.assertIn(field, str(self.errors))

    def test_bridge_survey_contract(self):
        data = tables.load_table(validator.ROOT, "dialogues")
        lines = data["dialogues"]["dlg_redraw_bridge"]["lines"]
        i, = [i for i, line in enumerate(lines) if "bridge_survey" in line]
        validator.check_bridge_survey("redraw", lines)
        self.assertFalse(self.errors)
        chart = lines[i]["bridge_survey"]
        for invalid in ({"tracing": [""]}, {"start": chart["answer"]}, {"answer": True}, {"hint": ""},
                        {"sites": chart["sites"][:2]}, {"sites": [chart["sites"][0]] * 3}):
            self.errors.clear()
            validator.check_bridge_survey("redraw", [{"bridge_survey": chart | invalid}, *lines[i + 1:]])
            self.assertTrue(self.errors, invalid)
        self.errors.clear()
        validator.check_bridge_survey("redraw", lines[:i + 1])
        self.assertIn("follow-up", str(self.errors))

    def test_spawn_inside_portal(self):
        data = tables.load_tables(validator.ROOT)
        room = data["rooms"]["rooms"]["room_raine_living"]
        door = room["portals"][0]
        validator.check_field_encounters(data)
        self.assertFalse(self.errors)
        room["spawn_points"]["bad_return"] = door["pos"].copy()
        validator.check_field_encounters(data)
        self.assertTrue(any("room_raine_living/bad_return" in msg and door["id"] in msg for msg in self.errors))

    def test_interaction_target_bounds(self):
        data = tables.load_tables(validator.ROOT)
        town = data["rooms"]["rooms"]["room_wheat_town"]
        for group, key in (("npcs", "npc_id"), ("interactables", "id")):
            target = town[group][0]
            for field, invalid in (("trigger_offset", [10]), ("trigger_size", [48, 0])):
                self.errors.clear()
                with patch.dict(target, {field: invalid}):
                    validator.check_field_encounters(data)
                self.assertTrue(any(target[key] in msg and field in msg for msg in self.errors))

    def test_invalid_portal_bounds(self):
        data = tables.load_tables(validator.ROOT)
        door = data["rooms"]["rooms"]["room_raine_living"]["portals"][0]
        for size in ([0, 32], [32], ["24", 16]):
            self.errors.clear()
            door["size"] = size
            validator.check_field_encounters(data)
            self.assertTrue(any("Invalid portal bounds" in msg and door["id"] in msg for msg in self.errors))

    def test_nondefault_spawn_outside_map(self):
        rooms = tables.load_table(validator.ROOT, "rooms")
        room_id, room = next(iter(rooms["rooms"].items()))
        room["spawn_points"]["bad_return"] = [room["width_tiles"] * room["tile_size"], 1]
        validator.check_save_contract({"rooms": rooms})
        self.assertTrue(any(f"{room_id}/bad_return" in msg for msg in self.errors))

    def test_svg_coverage_size_and_source(self):
        with tempfile.TemporaryDirectory() as td, patch.object(validator, "ROOT", Path(td)):
            path = Path(td)
            (path / "data").mkdir()
            (path / "assets").mkdir()
            asset = "assets/sample.svg"
            (path / asset).write_text('<svg width="12" height="24" xmlns="http://www.w3.org/2000/svg"/>')
            manifest = path / "data/asset_manifest.json"
            manifest.write_text('{"assets":{}}')
            validator.check_asset_manifest()
            self.assertTrue(any("Untracked asset" in msg for msg in self.errors))
            self.errors.clear()
            entry = {"path": asset, "tier": "procedural", "expected_size": [12, 23]}
            manifest.write_text(json.dumps({"assets": {"sample": entry}}))
            validator.check_asset_manifest()
            self.assertTrue(any("size (12, 24)" in msg for msg in self.errors))
            (path / (asset + ".import")).write_text('uid="uid://sample"\nsource_file="res://other.svg"\n')
            files = integrity.project_files(path)
            issues = integrity.check_metadata(path, files, files)
            self.assertTrue(any("source_file" in msg for msg in issues))

    def test_scene_and_resource_identifiers(self):
        with tempfile.TemporaryDirectory() as td, patch.object(validator, "ROOT", Path(td)):
            root = Path(td)
            (root / "project.godot").touch()
            (root / "demo.gd").write_text("load('res://assets/unknown.png')")
            (root / "demo.tres").write_text('[sub_resource type="Gradient" id="a"]\n' * 2 +
                                            'texture = SubResource("b")\n')
            (root / "demo.tscn").write_text('[gd_scene load_steps=2 format=3]\nscript = ExtResource("c")')
            validator.check_scenes_and_resources()
            for issue in ("unknown.png", "duplicate SubResource", "missing SubResource", "missing ExtResource", "load_steps"):
                self.assertIn(issue, str(self.errors))

    def test_renamed_art_copy_reports_both_paths(self):
        with tempfile.TemporaryDirectory() as td, patch.object(validator, "ROOT", Path(td)):
            original = Path(td, "assets/icon.svg")
            copy = Path(td, "docs/ui/proof/preview.svg")
            original.parent.mkdir()
            copy.parent.mkdir(parents=True)
            original.write_text('<svg width="12" height="24"/>')
            copy.write_bytes(original.read_bytes())
            copy.with_name("other.svg").write_text('<svg width="24" height="12"/>')
            validator.check_duplicate_art()
            self.assertEqual(len(self.errors), 1)
            self.assertIn("assets/icon.svg", self.errors[0])
            self.assertIn("docs/ui/proof/preview.svg", self.errors[0])

    def test_battlefield_aspect(self):
        with tempfile.TemporaryDirectory() as td, patch.object(validator, "ROOT", Path(td)):
            root = Path(td)
            (root / "data").mkdir()
            (root / "assets").mkdir()
            for width, height, valid in ((1672, 941, True), (540, 313, True), (540, 480, False)):
                self.errors.clear()
                (root / "assets/stage.svg").write_text(f'<svg width="{width}" height="{height}"/>')
                entry = {"path": "assets/stage.svg", "expected_size": [width, height], "tier": "procedural",
                         "category": "battlefield", "region": "greenfield", "protected": False}
                manifest = {"schema_version": 1, "assets": {"field": entry}}
                (root / "data/asset_manifest.json").write_text(json.dumps(manifest))
                validator.check_asset_manifest()
                if valid:
                    self.assertEqual(self.errors, [])
                else:
                    self.assertIn("assets/stage.svg battlefield", str(self.errors))

    def test_manifest_duplicate_paths_and_import_options(self):
        with tempfile.TemporaryDirectory() as td, patch.object(validator, "ROOT", Path(td)):
            root = Path(td)
            (root / "data").mkdir()
            (root / "assets").mkdir()
            path = "assets/demo.svg"
            (root / path).write_text('<svg width="12" height="24" xmlns="http://www.w3.org/2000/svg"/>')
            (root / (path + ".import")).write_text("compress/mode=01\nmipmaps/generate=false\nmipmaps/generate=true\n")
            entry = {"path": path, "expected_size": [12, 24], "tier": "procedural",
                     "category": "props", "region": "greenfield", "protected": False}
            assets = {"first": entry, "second": entry | {"protected": "false"}, "bad": entry | {"path": "assets/../other"}}
            (root / "data/asset_manifest.json").write_text(json.dumps({"schema_version": True, "assets": assets}))
            validator.check_asset_manifest()
            for issue in ("schema_version", "invalid path", "Duplicate path", "invalid metadata", "mipmaps", "compress/mode"):
                self.assertIn(issue, str(self.errors))

    def test_duplicate_suite_completion(self):
        with tempfile.TemporaryDirectory() as td:
            log = Path(td) / "runtime.log"
            log.write_text("SUITE FINISHED: res://tests/unit/test_demo.gd\n" * 2)
            issues = integrity.check_suites(Path(td), {"tests/unit/test_demo.gd"}, log)
            self.assertTrue(any("finished 2 times" in msg for msg in issues))

    def test_encounter_fits_field_and_battle_slots(self):
        data = tables.load_tables(validator.ROOT)
        validator.check_battle_data(data)
        self.assertEqual(self.errors, [])
        members = data["encounters"]["encounters"]["windbell_slimes"]["enemies"]
        members.append("lost_ram")
        validator.check_battle_data(data)
        self.assertEqual(self.errors, [])
        members.append("wheat_slime")
        validator.check_battle_data(data)
        self.assertIn("windbell_slimes", str(self.errors))

    def test_enemy_assist(self):
        data = tables.load_tables(validator.ROOT)
        foe = data["enemies"]["enemies"]["wheat_slime"]
        for rule in ({"type": "guard"}, {"type": "mend", "value": 8}, {"type": "rally", "value": 20}):
            with patch.dict(foe, assist=rule):
                validator.check_battle_data(data)
                self.assertEqual(self.errors, [])
        for rule in (None, [], {}, {"type": "mend"}, {"type": "guard", "value": 5},
                     {"type": "rally", "value": True}, {"type": "rally", "value": 101},
                     {"type": "mend", "value": 0}, {"type": "unknown", "value": 1}):
            with self.subTest(rule=rule), patch.dict(foe, assist=rule):
                self.errors.clear()
                validator.check_battle_data(data)
                self.assertIn("wheat_slime.assist", str(self.errors))

    def test_roaming_modifiers(self):
        data = tables.load_tables(validator.ROOT)
        rules = data["battle_rules"]["battle_rules"]
        original = rules["roaming"]
        for key, value in (("day", 1), ("night", 0.9), ("night_exp", True), ("extra", 2)):
            self.errors.clear()
            rules["roaming"] = original | {key: value}
            validator.check_battle_data(data)
            self.assertIn("battle_rules.roaming", str(self.errors))

    def test_patrol_rotations(self):
        data = tables.load_tables(validator.ROOT)
        encounters = data["encounters"]["encounters"]
        road = encounters["road_reeds"]
        pools = road["rotation"]
        validator.check_battle_data(data)
        self.assertEqual(self.errors, [])
        for invalid in (None, [], {}, {**pools, "extra": []}, {**pools, "night": []},
                        {"night": [["lily_frog"]], "day": []}):
            with self.subTest(pools=invalid), patch.dict(road, rotation=invalid):
                self.errors.clear()
                validator.check_battle_data(data)
                self.assertIn("road_reeds.rotation", str(self.errors))
        for group in (None, [], [[]], ["unknown"], ["lily_frog"] * 4, ["geode"], ["windmill_golem"],
                      ["moss_stag"], road["enemies"][::-1]):
            with self.subTest(group=group), patch.dict(pools, day=[group, pools["day"][1]]):
                self.errors.clear()
                validator.check_battle_data(data)
                self.assertIn("road_reeds.rotation", str(self.errors))
        for key in ("windbell_slimes", "meadow_crown"):
            with patch.dict(encounters[key], rotation=pools):
                self.errors.clear()
                validator.check_battle_data(data)
                self.assertIn(key + ".rotation", str(self.errors))

    def test_patrol_contract(self):
        data = tables.load_tables(validator.ROOT)
        road = data["rooms"]["rooms"]["room_windbell_road"]
        marker = next(m for m in road["encounters"] if "patrol" in m)
        encounter = data["encounters"]["encounters"][marker["id"]]
        validator.check_field_encounters(data)
        self.assertEqual(self.errors, [])
        for target, changes in (
            (encounter, {"respawn_minutes": True}), (encounter, {"respawn_minutes": -1}),
            (encounter, {"clear_flag": "flag_road_slimes_defeated"}), (encounter, {"story": {}}),
            (encounter, {"can_escape": False}), (marker, {"patrol": {}}),
            (marker["patrol"], {"speed": 0}), (marker["patrol"], {"points": [[12]]}),
            (marker["patrol"], {"points": [[-4, 15]]}), (marker["patrol"], {"points": [marker["pos"]]}),
            (marker["patrol"], {"points": [road["spawn_points"]["default"]]}),
        ):
            with self.subTest(changes=changes), patch.dict(target, changes):
                self.errors.clear()
                validator.check_field_encounters(data)
                self.assertIn(marker["id"], str(self.errors))

    def test_lure_sources_are_repeatable_and_independent(self):
        data = tables.load_tables(validator.ROOT)
        target = data["encounters"]["encounters"]["road_grass"]
        lure = {"sources": ["ridge_watch"], "wins": 3, "hint": "北厅出现了兔子"}
        with patch.dict(target, lure=lure):
            validator.check_field_encounters(data)
            self.assertEqual(self.errors, [])
            for changes in ({"sources": []}, {"sources": [False]}, {"sources": ["missing"]},
                            {"sources": ["road_grass"]}, {"sources": ["windmill_guardian"]},
                            {"sources": ["ridge_watch"] * 2}, {"wins": True}, {"wins": 0},
                            {"hint": ""}, {"unknown": 2}):
                with self.subTest(changes=changes), patch.dict(lure, changes):
                    self.errors.clear()
                    validator.check_field_encounters(data)
                    self.assertIn("road_grass", str(self.errors))

    def test_m4_bridge_and_arrival_guards(self):
        fixture = tables.load_tables(validator.ROOT)
        data = fixture["rooms"]
        ruin = data["rooms"]["room_old_windmill_ruin"]
        ruin["wind_puzzle"]["rules"][0]["directions"] = {"unknown_dial": "up"}
        ruin["encounters"][0].pop("requires_flag")
        data["rooms"]["room_west_border_gate"]["arrival"]["dialogue"] = "missing"
        data["rooms"]["room_wheat_town"]["arrival"]["complete_flag"] = "flag_bridge_redrawn"

        with patch.object(tables, "load_tables", return_value=fixture):
            validator.check_json_data()
        for issue in ("Invalid trigger", "Disconnected bridge", "Missing arrival"):
            self.assertTrue(any(issue in msg for msg in self.errors), issue)
        self.assertTrue(any("room_wheat_town" in msg and "Missing arrival" in msg for msg in self.errors))
