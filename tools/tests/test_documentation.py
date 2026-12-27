"""Check local documentation links and the asset inventory without changing the workspace."""

import hashlib
import json
from pathlib import Path
import re
import sys
import tempfile
import unittest
import unicodedata
from unittest.mock import patch
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables
from art import sync_manifest
from art.image_size import image_size
from validation import api, architecture


class DocumentationTests(unittest.TestCase):
    def test_atlas_edition_matches_game(self):
        name = re.search(r'^config/name="(.+)"', (ROOT / "project.godot").read_text(), re.M)[1]
        atlas = (ROOT / "scenes/ui/atlas_index.tscn").read_text()
        self.assertIn(name + "/旅人手账", "".join(atlas.split()))

    def test_public_name_and_legacy_directory(self):
        name = re.search(r'^config/name="(.+)"', (ROOT / "project.godot").read_text(), re.M)[1]
        journey = tables.load_table(ROOT, "journey")["journey"]
        self.assertEqual(journey["register"]["band"], name)
        self.assertEqual((ROOT / "README.md").read_text().splitlines()[0], "# " + name)
        constants = ROOT / "scripts/core/constants.gd"
        legacy = re.search(r'^const LEGACY_PROJECT_NAME := "(.+)"', constants.read_text(), re.M)[1].split("：")[0]
        for folder in ("scripts", "scenes", "data", "assets", "docs", "map_editor", "autoload", "tools/art"):
            for path in (ROOT / folder).rglob("*"):
                if path.suffix not in {".tscn", ".gd", ".svg", ".json", ".md", ".html", ".tres", ".py"}:
                    continue
                text = path.read_text()
                if path == constants:
                    text = re.sub(r"^const LEGACY_PROJECT_NAME := .*", "", text, flags=re.M)
                self.assertNotIn(legacy, "".join(text.split()), str(path.relative_to(ROOT)))

    def test_greenfield_room_directory(self):
        rooms = tables.load_table(ROOT, "rooms")["rooms"]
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

    def test_market_directory_matches_retail_stock(self):
        shops = tables.load_table(ROOT, "shops")["shops"]
        items = tables.load_table(ROOT, "items")["items"]
        market = (ROOT / "docs/market/README.md").read_text(encoding="utf8")
        rows = re.findall(r"^\| \[([^\]]+)\]\([^)]+\) \| [^|]+ \| ([^|]+) \|$", market, re.MULTILINE)
        retail = [shop for shop in shops.values() if not shop["rest"]]
        self.assertCountEqual([name for name, _ in rows], [shop["name"] for shop in retail])
        for shop in retail:
            with self.subTest(shop=shop["name"]):
                pages = [shop["goods"], *shop.get("shelves", [])]
                goods = [items[key] for page in pages for key in page]
                entries = re.split("[、。]", dict(rows)[shop["name"]].rstrip("。"))
                names = [entry.split("，")[0].split(" ")[0] for entry in entries]
                self.assertCountEqual(names, [item["name"] for item in goods])
                for item in goods:
                    entry = entries[names.index(item["name"])]
                    price = re.search(r"(\d+) G", entry)
                    if price:
                        self.assertEqual(int(price[1]), item["price"])

    def test_implemented_collections(self):
        story = (ROOT / "docs/story_bible.md").read_text(encoding="utf8")
        books = tables.load_table(ROOT, "books")["books"]
        skits = tables.load_table(ROOT, "skits")["skits"]
        self.assertCountEqual(re.findall(r"★《([^》]+)》", story),
                              [entry["title"] for entry in [*books.values(), *skits.values()]])
        for book in books.values():
            self.assertIn(f'★《{book["title"]}》 | {book["category"]} |', story)

    def test_event_bus_directory(self):
        bus = (ROOT / "autoload/event_bus.gd").read_text(encoding="utf8")
        signals = dict(re.findall(r"^signal (\w+)(\(.*\))$", bus, re.M))
        routes = {name: {"emit": set(), "connect": set()} for name in signals}
        for folder in ("autoload", "scripts"):
            for script in (ROOT / folder).rglob("*.gd"):
                source = script.read_text(encoding="utf8")
                named = re.search(r"^class_name (\w+)", source, re.M)
                owner = named[1] if named else script.stem.title().replace("_", "")
                for name, action in re.findall(r"\bEventBus\.(\w+)\.(emit|connect)\(", source):
                    routes[name][action].add(owner)

        guide = (ROOT / "docs/architecture.md").read_text(encoding="utf8")
        section = guide.split("### 3.1 `EventBus`", 1)[1].split("### ", 1)[0]
        listed = []
        for line in section.splitlines():
            if not line.startswith("| `"):
                continue
            names, signature, senders, listeners = line.strip("|").split("|")
            for name in re.findall(r"`(\w+)`", names):
                listed.append(name)
                with self.subTest(signal=name):
                    self.assertEqual(signature.strip(" `"), signals[name])
                    self.assertCountEqual(re.findall(r"`(\w+)`", senders), routes[name]["emit"])
                    self.assertCountEqual(re.findall(r"`(\w+)`", listeners), routes[name]["connect"])
        self.assertCountEqual(listed, signals.keys())

    def test_documented_member_references_exist(self):
        sources = {**api.MODULES, **architecture.PUBLIC_OWNERS}
        declared = {owner: {key for _, key in architecture.DECLARATION.findall((ROOT / path).read_text(encoding="utf8"))}
                    for owner, path in sources.items()}
        for owner in api.MODULES.keys() - architecture.AUTOLOADS.keys():
            declared[owner].add("new")
        reference = re.compile(r"\b(" + "|".join(sources) + r")\.(\w+)\b(?!\*)")
        for page in [*ROOT.glob("*.md"), *(ROOT / "docs").rglob("*.md")]:
            for owner, member in reference.findall(page.read_text(encoding="utf8")):
                with self.subTest(page=page.relative_to(ROOT), owner=owner, member=member):
                    self.assertIn(member, declared[owner])

    def test_schema_examples(self):
        guide = (ROOT / "docs/data_schema.md").read_text(encoding="utf8")
        examples = [json.loads(block) for block in re.findall(r"```json\n(.*?)\n```", guide, re.S)]
        props = tables.load_table(ROOT, "interactables")["interactables"]
        self.assertIn({"town_south_sign": props["town_south_sign"]}, examples)

    def test_literal_project_paths(self):
        for page in [*ROOT.glob("*.md"), *(ROOT / "docs").rglob("*.md")]:
            current = page.read_text(encoding="utf8").partition("## 4. 规划新增数据表")[0]
            for name in re.findall(r"`((?:tests|tools|scripts|scenes|assets|docs|autoload|data)/[a-z_0-9./-]+\.[a-z]+)`",
                                   current):
                with self.subTest(page=page.relative_to(ROOT), path=name):
                    self.assertTrue((ROOT / name).is_file())

    def test_local_links(self):
        def slug(heading):
            title = re.sub(r"\[([^]]*)\]\(.*?\)", r"\1", heading).strip().lower()
            return "".join(c if c != " " else "-" for c in title
                           if c in " -_" or unicodedata.category(c)[0] in "LN")

        linked = set()
        for page in [*ROOT.glob("*.md"), *(ROOT / "docs").rglob("*.md")]:
            for ref in re.findall(r"\]\(([^)]+)\)", page.read_text(encoding="utf8")):
                link = urlsplit(ref)
                if link.scheme in ("http", "https", "mailto"):
                    continue
                with self.subTest(page=page.relative_to(ROOT), target=ref):
                    path = Path(unquote(link.path))
                    self.assertFalse(link.scheme or path.is_absolute())
                    target = (page.parent / path).resolve() if link.path else page.resolve()
                    self.assertTrue(target.is_relative_to(ROOT) and target.exists())
                    linked.add(target)
                    if link.fragment and target.suffix == ".md":
                        headings = re.findall(r"^#+ (.+)", target.read_text(encoding="utf8"), re.M)
                        self.assertIn(unquote(link.fragment), {slug(h) for h in headings})

        for section in ("ui", "windbell"):
            for proof in (ROOT / "docs" / section / "proof").rglob("*"):
                if proof.is_file():
                    self.assertTrue(proof in linked, f"Unlinked proof: {proof.relative_to(ROOT)}")

    def test_market_gallery_covers_current_screenshots(self):
        market = ROOT / "docs/market"
        gallery = (market / "gallery.html").read_text(encoding="utf8")
        listed = re.findall(r'<option value="([^"]+)"', gallery)
        self.assertCountEqual(listed, [p.relative_to(market).as_posix()
                                       for p in (market / "proof").rglob("*.png")])
        sections = set(re.findall(r'<optgroup id="([^"]+)"', gallery))
        for page in market.glob("*.md"):
            for anchor in re.findall(r"\(gallery\.html#([^)]+)\)", page.read_text(encoding="utf8")):
                self.assertIn(anchor, sections, page.name)

    def test_field_photos_are_distinct_and_full_size(self):
        proof = ROOT / "docs/market/proof"
        overviews = {proof / "commons/town.png": "room_wheat_town",
                     proof / "ridge/full.png": "room_old_windmill_ruin",
                     proof / "ridge/cellar.png": "room_wind_cellar"}
        rooms = tables.load_table(ROOT, "rooms")["rooms"]
        seen = {}
        for photo in [*proof.rglob("*.png"), ROOT / "docs/chimes/meadow.png"]:
            with self.subTest(photo=photo.relative_to(ROOT)):
                size = (1080, 960)
                if photo in overviews:
                    room = rooms[overviews[photo]]
                    size = (room["width_tiles"] * room["tile_size"], room["height_tiles"] * room["tile_size"])
                self.assertEqual(image_size(photo), size)
                digest = hashlib.sha256(photo.read_bytes()).digest()
                self.assertNotIn(digest, seen, f"Duplicate of {seen.get(digest)}")
                seen[digest] = photo

    def test_manifest_round_trip(self):
        original = sync_manifest.MANIFEST_PATH.read_bytes()
        with tempfile.TemporaryDirectory() as tmp:
            copy = Path(tmp) / "asset_manifest.json"
            copy.write_bytes(original)
            with patch.object(sync_manifest, "MANIFEST_PATH", copy):
                sync_manifest.sync_manifest()
            self.assertEqual(json.loads(original), json.loads(copy.read_bytes()))
