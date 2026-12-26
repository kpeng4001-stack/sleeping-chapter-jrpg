"""Consistency of the production brief, skill cues and deliverable atlases."""
import json
import re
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
    def test_current_sheets_match_bake_layout_and_reference_art(self):
        layout = read_json(TOOLS / "layout.json")
        inputs = {name for name, spec in layout.items() if "rows" in spec and "cols" in spec}
        inputs.update(layout["expressions"])
        inputs.update({"road", "dough", "compass"})
        portraits = ROOT / "assets/sprites/portraits"
        for name in layout:
            actor = name.removesuffix("_action")
            if name.endswith("_action") and (portraits / f"{actor}.png").is_file():
                inputs.add(actor + "_faces")
        guide = (ART / "README.md").read_text(encoding="utf8")
        inputs.update(re.findall(r"\(source/(\w+_model)\.png\)", guide))
        source = ART / "source"
        for file in ("hero_prompts.json", "ensemble_prompts.json", "recruit_prompts.json"):
            for job in read_json(ART / file).values():
                for path in job["referenced_image_paths"]:
                    self.assertTrue((ROOT / path).is_file(), path)
        self.assertEqual(set(source.iterdir()), {source / (key + ".png") for key in inputs}
                         | {source / "party_signals.svg", source / "techniques.svg"})

    def test_skill_cues_follow_books(self):
        subprocess.run([sys.executable, "-B", TOOLS / "skill_art.py", "--check"], check=True)

    def test_neutral_expression_uses_only_the_default_portrait(self):
        sprites = ROOT / "assets/sprites"
        faces = sprites / "windbell/faces"
        self.assertEqual(list(faces.glob("*_neutral.png")), [])
        for face in faces.glob("*.png"):
            actor, mood = face.stem.rsplit("_", 1)
            with self.subTest(actor=actor, mood=mood):
                portrait = sprites / "portraits" / f"{actor}.png"
                self.assertNotEqual(face.read_bytes(), portrait.read_bytes())

    def test_recruit_sources(self):
        for name, job in read_json(ART / "recruit_prompts.json").items():
            with self.subTest(source=name):
                self.assertTrue((ART / "source" / (name + ".png")).is_file())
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
        books = {ROOT / p["分册"] for p in people}
        self.assertEqual(len(books), len(people))
        self.assertEqual(books, set((ROOT / "docs/skills").glob("*.md")))
        index = (ROOT / "docs/skill_growth.md").read_text(encoding="utf8")
        moods = {"neutral", "happy", "sweat", "surprise", "angry", "embarrassed", "sad", "serious"}
        faces = ROOT / "assets/sprites/windbell/faces"
        for person in people:
            with self.subTest(character=person["角色"]):
                book = ROOT / person["分册"]
                self.assertEqual(book.stem, person["美术键"])
                self.assertIn(f'[{person["角色"]}](skills/{book.name})', index)
                self.assertTrue(book.read_text(encoding="utf8").startswith("# " + person["角色"] + " · "))
                for asset in person["沿用"]:
                    self.assertTrue((ROOT / asset).is_file(), asset)
                key = person["美术键"]
                paths = {m: faces / f"{key}_{m}.png" for m in moods}
                paths["neutral"] = faces.parent.parent / "portraits" / f"{key}.png"
                missing = {m for m, path in paths.items() if not path.is_file()}
                self.assertEqual(missing, set(person["缺少表情"]))

    def test_skill_design_matches_roster_and_runtime_baseline(self):
        docs = ROOT / "docs"
        growth = (docs / "skill_growth.md").read_text(encoding="utf8")
        party = (docs / "party_combat.md").read_text(encoding="utf8")
        profiles = (docs / "story_bible.md").read_text(encoding="utf8")
        heroes = read_json(ROOT / "data/characters.json")["characters"]
        skills = read_json(ROOT / "data/skills.json")["skills"]
        for person in read_json(ART / "party_prompts.json")["成员"]:
            key = person["美术键"]
            book = (ROOT / person["分册"]).read_text(encoding="utf8")
            with self.subTest(hero=key):
                index = next(line for line in growth.splitlines() if f'(skills/{key}.md)' in line)
                trait = re.search(r"特性「([^」]+)」", book)[1]
                self.assertIn(f"特性「{trait}」", party)
                self.assertIn(f"| {trait} |", index)
                passives = re.findall(r"^\| \*\*(.+?)\*\* \|", book, re.M)
                self.assertIn("、".join(passives), index)
                entries = re.findall(r"^### (.+?) · (.+?)\n\n[^\n]+\n[^\n]+\n\| 一 \| (\d+) SP。(.+?) \|", book, re.M)
                self.assertEqual([kind for _, kind, _, _ in entries],
                                 ["招牌", "招牌", "专长", "进修 Lv.4", "进修 Lv.10", "绝技"])
                for name, kind, sp, effect in entries:
                    source = growth if kind.startswith("进修") else party
                    row = next(line for line in source.splitlines()
                               if f"{name}（{sp}）" in line or f"{name} | {sp} |" in line)
                    self.assertIn(effect.rstrip("。"), row)
                if key in heroes:
                    equipped = [skills[skill] for skill in heroes[key]["skills"]]
                    self.assertCountEqual([(x["name"], x["sp_cost"]) for x in equipped],
                                          [(name, int(sp)) for name, _, sp, _ in entries[:2]])
                    effects = {name: effect for name, _, _, effect in entries[:2]}
                    weapons = {"bow": "弓", "shield": "盾", "staff": "杖", "dagger": "短刃", "sword": "剑"}
                    elements = {"wind": "风", "fire": "火", "ice": "冰", "lightning": "雷",
                                "dark": "暗", "leaf": "草", "none": ""}
                    for skill in equipped:
                        if not skill["hits"]:
                            continue
                        effect = effects[skill["name"]]
                        tags = weapons[skill["weapon_type"]] + elements[skill["element"]]
                        self.assertIn(f'{tags} {skill["power"]:.2f}', effect)
                        hits = re.search(r"× (\d+) 段", effect)
                        self.assertEqual(int(hits[1]) if hits else 1, skill["hits"])
        for key, weapon, element, profile in [
            ("fina", "dagger", "dark", "成对鉴宝短刃｜属性：暗"),
            ("kasim", "sword", "wind", "沙海弯刀（剑类）｜属性：风"),
        ]:
            hero = heroes[key]
            self.assertEqual((hero["weapon_type"], hero["element"]), (weapon, element))
            block = profiles.split(f'{hero["name"]}（{hero["english_name"]}）', 1)[1].split("####", 1)[0]
            self.assertIn(profile, block)
            strike, support = sorted((skills[x] for x in hero["skills"]), key=lambda x: -x["power"])
            self.assertEqual((strike["weapon_type"], strike["element"]), (weapon, element))
            self.assertEqual(support["element"], "none")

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
                    portrait = root.parent / "portraits" / f"{key}.png"
                    expressions = [portrait, *(root / "faces").glob(key + "_*.png")]
                    self.assertEqual(len(expressions), 8)
                    self.assertEqual(len({path.read_bytes() for path in expressions}), 8)
                    for path in expressions:
                        self.assertEqual(png_size(path), (360, 360))
                        self.assertIn(path.relative_to(ROOT).as_posix(), registered)
        self.assertEqual(png_size(root / "battle/party_signals.png"), (192, 144))
