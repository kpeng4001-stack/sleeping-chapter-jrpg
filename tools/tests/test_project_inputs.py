"""Project-wide sources, imported metadata and JSON must survive a clean checkout."""

from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import check_integrity as integrity
from validation import cleanup, tables


class ProjectInputs(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.write("project.godot", 'run/main_scene="res://scenes/main.tscn"')
        self.write("README.md", "[Guide](docs/guide.md)")
        self.write("docs/guide.md", "# Guide")
        self.write("scenes/main.tscn", '[gd_scene format=3 uid="uid://main"]')

    def write(self, name, contents):
        path = self.root / name
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_text(contents, encoding="utf-8")
        return path

    def lint(self):
        return cleanup.check(self.root, integrity.project_files(self.root), {}, set())

    def metadata(self):
        files = integrity.project_files(self.root)
        return integrity.check_metadata(self.root, files, files)

    def test_json_round_trip(self):
        path = self.write("values.json", '{"a": [0, 9007199254740991, -1.225e-2, true, null, "锦鲤"]}')
        self.assertEqual(tables.read_json(path)["a"], [0, 9007199254740991, -0.01225, True, None, "锦鲤"])

    def test_json_rejects_non_finite_and_lossy_integers(self):
        for value in ("NaN", "Infinity", "-Infinity", "1e309", "-9e99", "9007199254740992", "9007199254740993"):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, "items.json"):
                tables.read_json(self.write("data/items.json", '{"quantity":[' + value + ']}'))

    def test_invalid_text_and_depth_include_the_document_path(self):
        for value in (r'"\ud800"', r'{"\u0000":1}', r'[{"entry":["森林\udfff"]}]',
                      '{"a":"\x00"}', "[" * 2000 + "]" * 2000):
            with self.subTest(value=value[:20]), self.assertRaisesRegex(ValueError, "items.json"):
                tables.read_json(self.write("data/items.json", value))
        path = self.write("data/items.json", r'{"\ud83d\ude80":"\\ud800"}')
        self.assertEqual(tables.read_json(path), {"🚀": r"\ud800"})
        path.write_bytes(b'{"entry":"\xed\xa0\x80"}')
        with self.assertRaisesRegex(ValueError, "items.json"):
            tables.read_json(path)

    def test_nesting_limit_includes_empty_objects_and_arrays(self):
        limit = tables.MAX_JSON_DEPTH
        for middle in ("[]", r'{"\u9752":1}'):
            good = "[" * (limit - 1) + middle + "]" * (limit - 1)
            self.assertEqual(len(tables.read_json(self.write("deep.json", good))), 1)
            with self.assertRaisesRegex(ValueError, "deep.json"):
                tables.read_json(self.write("deep.json", "[" + good + "]"))

    def test_conflicts_in_documentation_and_excluded_tools(self):
        self.write("tools/.gdignore", "")
        self.write("tools/art/make.py", "before\n<<<<<<< HEAD\nx\n=======\ny\n>>>>>>> branch\n")
        self.write("docs/guide.md", "Title\n=======\n||||||| parent\n")
        self.write("data/sample.json", ">>>>>>> main")
        issues = str(self.lint())
        for name in ("tools/art/make.py:2", "docs/guide.md:3", "data/sample.json:1"):
            self.assertIn(name, issues)

    def test_intentional_exclusions_and_prose(self):
        self.write("tools/.gdignore", "")
        self.write("tools/art/make.gd", "extends SceneTree")
        self.write("docs/guide.md", "Title\n=======\nWhen you see <<<<<<< HEAD, resolve it.")
        self.write(".godot/imported/random.gd", "")
        self.write("scripts/core/old_bridge.gd", "class_name OldBridge")
        self.write("scenes/main.tscn", 'path="res://scripts/core/old_bridge.gd"')
        self.assertEqual(self.lint(), [])

    def test_hidden_runtime_data_and_disguised_suites(self):
        self.write("tests/integration/.gdignore", "")
        self.write("tests/integration/test_delayed.gd", "extends Node")
        self.write("scripts/.trash/trial.gd.uid", "uid://trial")
        self.write("assets/.lost/img.png", "")
        self.write("data/.draft/trial.json", "{}")
        issues = str(self.lint())
        for name in ("test_delayed.gd", "trial.gd.uid", "img.png", "trial.json"):
            self.assertIn(name, issues)

    def test_paths_portable_across_case_and_composition(self):
        self.write("assets/Icon.png", "")
        self.write("assets/icon.png", "")
        self.write("docs/Café.txt", "")
        self.write("docs/Cafe\u0301.txt", "")
        matches = [issue for issue in self.lint() if "path collision" in issue]
        self.assertEqual(len(matches), 2)
        for name in ("Icon.png", "icon.png", "Café.txt", "Cafe\u0301.txt"):
            self.assertIn(name, str(matches))

    def test_uid_can_be_embedded_or_external(self):
        self.write("scripts/game.gd", 'var scene = load("uid://main")')
        self.write("scripts/game.gd.uid", "uid://game")
        self.write("assets/track.ogg", "")
        self.write("assets/track.ogg.import", 'uid="uid://music"\nsource_file="res://assets/track.ogg"')
        self.write("scenes/main.tscn", '[gd_scene format=3 uid="uid://main"]\n'
                  '[ext_resource type="Script" uid="uid://game" path="res://scripts/game.gd" id="1"]')
        self.assertEqual(self.metadata(), [])

    def test_uid_collisions_and_stale_reference(self):
        self.write("scripts/game.gd", 'var scene = load("uid://ghost")')
        self.write("scripts/game.gd.uid", "uid://main")
        self.write("assets/theme.tres", '[gd_resource type="Theme" uid="uid://theme"]\n'
                   '[ext_resource type="Script" uid="uid://theme" path="res://scripts/game.gd" id="1"]')
        errors = str(self.metadata())
        for issue in ("Duplicate uid://main", "unknown uid://ghost", "mismatched uid://theme"):
            self.assertIn(issue, errors)

    def test_extra_sidecar_and_ambiguous_import(self):
        self.write("assets/icon.png", "")
        self.write("assets/icon.png.uid", "uid://obsolete")
        self.write("assets/icon.png.import", 'uid="uid://one"\nuid="uid://two"\n'
                   'source_file="res://assets/wrong.png"\nsource_file="res://assets/icon.png"')
        errors = str(self.metadata())
        self.assertIn("Unexpected metadata", errors)
        self.assertIn("source_file", errors)
        self.assertIn("UID", errors)

    def test_underflow_is_not_a_zero_chance_drop(self):
        path = self.write("loot.json", '{"chance":1e-600}')
        with self.assertRaisesRegex(ValueError, "loot.json"):
            tables.read_json(path)
        self.assertEqual(tables.read_json(self.write("loot.json", '{"chance":-0.00e-20}')), {"chance": 0})

    def test_reject_backups_and_masters_but_keep_game_art(self):
        self.write("tools/.gdignore", "")
        self.write("tools/art/list.json.backup", "")
        self.write("data/rooms.json.tmp", "")
        self.write("docs/market/source/door.png", "")
        self.write("assets/sprites/door.png", "")
        self.write("scenes/main.tscn", '[ext_resource path="res://assets/sprites/door.png"]')
        issues = str(self.lint())
        self.assertIn("list.json.backup", issues)
        self.assertIn("rooms.json.tmp", issues)
        self.assertIn("docs/market/source/door.png: non-runtime media", issues)
        self.assertNotIn("assets/sprites/door.png", issues)

    def test_uid_format_retains_godot_syntax(self):
        self.write("assets/icon.png", "")
        self.write("assets/icon.png.import", "uid='uid://value'\n" + 'source_file="res://assets/icon.png"')
        self.write("scenes/main.tscn", '[gd_scene format=3 uid="uid://broken uid"]')
        self.write("assets/title.tres", '[gd_resource type="Theme" uid="uid://good" uid="uid://bad"]')
        issues = str(self.metadata())
        for name in ("assets/icon.png.import", "scenes/main.tscn", "assets/title.tres"):
            self.assertIn("invalid UID in " + name, issues)
