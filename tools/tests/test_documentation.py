"""Check local documentation links and the asset inventory without changing the workspace."""

import json
from pathlib import Path
import re
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from art import sync_manifest


class DocumentationTests(unittest.TestCase):
    def test_greenfield_room_directory(self):
        rooms = json.loads((ROOT / "data/rooms.json").read_text(encoding="utf8"))["rooms"]
        blueprint = (ROOT / "docs/regions/00_greenfield.md").read_text(encoding="utf8")
        rows = re.findall(
            r"^\| `(room_\w+)` \| ([^|]+) \| (\d+) × (\d+) \| [^|]+ \| (.+) \|$",
            blueprint, re.MULTILINE,
        )
        self.assertCountEqual([row[0] for row in rows], [k for k, v in rooms.items() if v["region"] == "greenfield"])
        for key, name, width, height, exits in rows:
            with self.subTest(room=key):
                room = rooms[key]
                self.assertEqual((name, int(width), int(height)), (room["name"], room["width_tiles"], room["height_tiles"]))
                self.assertCountEqual(re.findall(r"`(room_\w+:\w+)`", exits),
                                      [f"{p['target_room']}:{p['target_spawn']}" for p in room["portals"]])

    def test_implemented_collections(self):
        story = (ROOT / "docs/story_bible.md").read_text(encoding="utf8")
        books = json.loads((ROOT / "data/books.json").read_text(encoding="utf8"))["books"]
        skits = json.loads((ROOT / "data/skits.json").read_text(encoding="utf8"))["skits"]
        self.assertCountEqual(re.findall(r"★《([^》]+)》", story),
                              [entry["title"] for entry in [*books.values(), *skits.values()]])
        for book in books.values():
            self.assertIn(f'★《{book["title"]}》 | {book["category"]} |', story)

    def test_local_links(self):
        for page in [ROOT / "README.md", *(ROOT / "docs").rglob("*.md")]:
            for ref in re.findall(r"\]\(([^)]+)\)", page.read_text(encoding="utf8")):
                link = urlsplit(ref)
                if link.scheme in ("http", "https", "mailto") or not link.path:
                    continue
                with self.subTest(page=page.relative_to(ROOT), target=ref):
                    path = Path(unquote(link.path))
                    self.assertFalse(link.scheme or path.is_absolute())
                    target = (page.parent / path).resolve()
                    self.assertTrue(target.is_relative_to(ROOT) and target.exists())

    def test_manifest_round_trip(self):
        original = sync_manifest.MANIFEST_PATH.read_bytes()
        with tempfile.TemporaryDirectory() as tmp:
            copy = Path(tmp) / "asset_manifest.json"
            copy.write_bytes(original)
            with patch.object(sync_manifest, "MANIFEST_PATH", copy):
                sync_manifest.sync_manifest()
            self.assertEqual(json.loads(original), json.loads(copy.read_bytes()))
