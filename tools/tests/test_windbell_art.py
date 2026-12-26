"""Consistency of the production brief, skill cues and deliverable atlases."""
import json
import struct
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "docs/windbell"
TOOLS = ROOT / "tools/art/windbell"


def read_json(path):
    return json.loads(path.read_text(encoding="utf8"))


def png_size(path):
    with path.open("rb") as image:
        image.seek(16)
        return struct.unpack(">II", image.read(8))


class WindbellArtTest(unittest.TestCase):
    def test_skill_cues_follow_books(self):
        subprocess.run([sys.executable, "-B", TOOLS / "skill_art.py", "--check"], check=True)

    def test_recruit_sources(self):
        for name, job in read_json(ART / "recruit_prompts.json").items():
            with self.subTest(source=name):
                self.assertTrue((ART / "source" / (name + ".png")).is_file())
                for reference in job["referenced_image_paths"]:
                    self.assertTrue((ROOT / reference).is_file(), reference)
                self.assertTrue(job["prompt"].strip())

    def test_brief_matches_real_assets(self):
        plan = read_json(ART / "party_prompts.json")
        people = plan["成员"]
        self.assertEqual([p["编号"] for p in people], [f"{n:02}" for n in range(1, 18)])
        keys = {p["美术键"] for p in people}
        self.assertEqual(len(keys), len(people))
        self.assertEqual([p["美术键"] for p in people], [
            "raine", "hilda", "noah", "fina", "amu", "kasim", "mia", "eve", "roland", "viola",
            "finn", "tov", "mira", "saen", "moss", "postman_joe", "miye"])
        self.assertEqual(people[16]["搭档"], {"名称": "小白", "美术键": "xiaobai"})
        self.assertEqual(people[7]["搭档"], {"名称": "雪团", "美术键": "xuetuan"})
        books = {ROOT / p["分册"] for p in people if p["分册"]}
        self.assertEqual(len(books), 16)
        self.assertEqual(books, set((ROOT / "docs/skills").glob("*.md")))
        index = (ROOT / "docs/skill_growth.md").read_text(encoding="utf8")
        moods = {"neutral", "happy", "sweat", "surprise", "angry", "embarrassed", "sad", "serious"}
        faces = ROOT / "assets/sprites/windbell/faces"
        for person in people:
            with self.subTest(character=person["角色"]):
                if person["分册"] is None:
                    self.assertEqual(person["编号"], "17")
                else:
                    book = ROOT / person["分册"]
                    self.assertEqual(book.stem, person["美术键"])
                    self.assertIn(f'[{person["角色"]}](skills/{book.name})', index)
                    self.assertTrue(book.read_text(encoding="utf8").startswith("# " + person["角色"] + " · "))
                for asset in person["沿用"]:
                    self.assertTrue((ROOT / asset).is_file(), asset)
                missing = {m for m in moods if not (faces / f'{person["美术键"]}_{m}.png').is_file()}
                self.assertEqual(missing, set(person["缺少表情"]))

    def test_technique_atlas_and_tracks(self):
        cues = read_json(TOOLS / "techniques.json")
        heroes = read_json(ROOT / "data/characters.json")["characters"]
        folder = ROOT / "assets/sprites/windbell/battle"
        self.assertEqual(png_size(folder / "techniques.png"), (4 * 192, (len(cues) + 3) // 4 * 192))
        self.assertCountEqual([(hero, skill) for hero, skill, _, _ in cues],
                              [(hero, skill) for hero, data in heroes.items() for skill in data["skills"]])
        for i, (hero, skill, base, frames) in enumerate(cues):
            with self.subTest(skill=skill):
                self.assertIn(base, range(8))
                limit = 16 if hero in ("raine", "hilda") else 8
                self.assertTrue(set(frames) <= set(range(-1, limit)))
                self.assertIn(-1, frames)
                self.assertEqual(frames[-1], 0)
                resource = (folder / (hero + ".tres")).read_text(encoding="utf8")
                track = next(line for line in resource.splitlines() if f'&"{skill}"' in line)
                self.assertIn(f'SubResource("Frame_{i+8}")', track)
                if skill in ("skill_survey_eye", "skill_skillet_feast"):
                    self.assertEqual(track.count('SubResource("Pose_'), 3)

    def test_recruits_and_companions(self):
        root = ROOT / "assets/sprites/windbell"
        manifest = read_json(ROOT / "data/asset_manifest.json")["assets"]
        registered = {entry["path"] for entry in manifest.values() if entry.get("protected")}
        for key in ("mia", "eve", "miye", "xiaobai", "xuetuan"):
            with self.subTest(key=key):
                size = 96 if key in ("xiaobai", "xuetuan") else 192
                for kind, expected in [("field", (384, 256)), ("battle", (size * 4, size * 2))]:
                    atlas = root / kind / f"{key}.png"
                    self.assertEqual(png_size(atlas), expected)
                    self.assertIn(atlas.relative_to(ROOT).as_posix(), registered)
                    self.assertTrue(atlas.with_suffix(".tres").is_file())
                if size == 192:
                    self.assertEqual(len(list((root / "faces").glob(key + "_*.png"))), 8)
                    self.assertEqual((root / "faces" / f"{key}_neutral.png").read_bytes(),
                                     (root.parent / "portraits" / f"{key}.png").read_bytes())
        self.assertEqual(png_size(root / "battle/party_signals.png"), (192, 144))
