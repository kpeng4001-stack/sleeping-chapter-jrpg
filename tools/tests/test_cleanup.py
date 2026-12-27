"""Regression cases for unused resources and stale documentation."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_integrity import project_files
from validation import cleanup


class CleanupTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.put("project.godot", 'run/main_scene="res://scenes/main.tscn"')
        self.put("README.md")

    def put(self, name, text=""):
        file = self.root / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")

    def check(self, data=None):
        return cleanup.check(self.root, project_files(self.root), data or {}, {"happy", "neutral"})

    def test_dead_cycle_manifest_and_tests_are_not_entry_points(self):
        self.put("scenes/main.tscn", 'text="Forgotten"')
        self.put("scripts/a.gd", 'class_name Forgotten\nconst B = preload("res://scenes/b.tscn")')
        self.put("scenes/b.tscn", 'path="res://scripts/a.gd"\npath="res://assets/a.png"')
        self.put("assets/a.png")
        self.put("tests/probe.gd", 'var a: Forgotten')
        self.put("data/asset_manifest.json", '{"path":"assets/a.png"}')
        errors = self.check()
        self.assertEqual(len(errors), 3)
        for name in ("a.gd", "b.tscn", "a.png"):
            self.assertIn(name, str(errors))

    def test_unclassified_windbell_sheet_cannot_be_baked(self):
        sheet = "assets/sprites/windbell/child.png"
        self.put("scenes/main.tscn", f'path="res://{sheet}"')
        self.put(sheet)
        self.assertTrue(any(sheet in error and "category" in error for error in self.check()))

    def test_reachable_classes_uid_editor_and_dynamic_art(self):
        self.put("scenes/main.tscn", 'path="res://scripts/main.gd"')
        self.put("scripts/main.gd", 'var a: Hero\nvar icon = load("uid://abc")')
        self.put("scripts/hero.gd", 'class_name Hero\nconst FACE = "res://assets/sprites/windbell/faces/%s_%s.png"')
        self.put("assets/icon.png.import", '[remap]\nuid="uid://abc"')
        self.put("assets/icon.png")
        self.put("map_editor/editor.tscn", 'path="res://map_editor/theme.tres"')
        self.put("map_editor/theme.tres")
        self.put("assets/jane.png")
        self.put("assets/sprites/windbell/faces/jane_happy.png")
        data = {"npcs": {"npcs": {"npc_jane": {"portrait": "res://assets/jane.png"}}}}
        self.assertEqual(self.check(data), [])
        self.put("assets/sprites/windbell/faces/gone_happy.png")
        self.assertIn("gone_happy.png", str(self.check(data)))

    def test_only_game_media_belongs_in_the_checkout(self):
        self.put("README.md", "[proof](docs/proof.png)")
        paths = ["docs/proof.png", "docs/photo.mp4", "docs/market/source/sheet.svg",
                 "tools/tmp/audio.wav", "docs/demo.ogg", "docs/windbell/lpc/demo.PNG"]
        for path in paths:
            self.put(path)
        errors = self.check()
        for path in paths:
            self.assertIn(path + ": non-runtime media", str(errors))

    def test_only_linked_gallery_is_live(self):
        self.put("README.md", "[guide](docs/guide.md#pictures)")
        self.put("docs/guide.md", "[gallery](./gallery.html)")
        self.put("docs/gallery.html", '<option value="old%20square.png">')
        self.put("docs/old square.png")
        self.assertEqual(cleanup.documents(self.root, {"docs/guide.md", "docs/gallery.html", "docs/old square.png"}), [])
        self.assertIn("docs/old square.png: non-runtime media", str(self.check()))
        self.put("docs/gallery.html", '<option value="old%20square.md">')
        (self.root / "docs/old square.png").rename(self.root / "docs/old square.md")
        self.assertEqual(self.check(), [])
        self.put("docs/unused.md", "![old](proof.png)")
        self.put("docs/proof.png")
        self.put("scripts/helper.gd.bak")
        errors = self.check()
        self.assertEqual(len(errors), 4)
        for name in ("unused.md", "proof.png", "helper.gd.bak"):
            self.assertIn(name, str(errors))

    def test_behavior_review_distinguishes_tests_and_documentation(self):
        changed = {"scripts/core/quest_log.gd", "tests/integration/ui_reel.gd", "docs/api.md"}
        hints = " ".join(cleanup.reviews(changed))
        for topic in ("tests", "documentation", "callers"):
            self.assertIn(topic, hints)
        changed.update({"tests/unit/test_quests.gd", "docs/quests.md"})
        self.assertEqual(len(cleanup.reviews(changed)), 1)
        changed.remove("docs/api.md")
        self.assertEqual(cleanup.reviews(changed), [])
        self.assertEqual(cleanup.reviews({"scripts/core/quest_log.gd.uid", "docs/quests.md"}), [])
        self.assertIn("tests", str(cleanup.reviews({"map_editor/editor.tscn"})))

    def test_agent_guide_length_is_only_a_review_hint(self):
        self.assertFalse(cleanup.reviews({"AGENTS.md"}, guide_length=500))
        self.assertIn("AGENTS.md", str(cleanup.reviews({"AGENTS.md"}, guide_length=501)))

    def test_changed_visuals_request_review(self):
        self.assertFalse(cleanup.reviews({"tools/run_tests.py"}))
        self.assertIn("GALLERY_OUT", str(cleanup.reviews({"scripts/world/player.gd"})))
        self.assertIn("UI_OUT", str(cleanup.reviews({"scenes/ui/menu.tscn"})))
