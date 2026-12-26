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
