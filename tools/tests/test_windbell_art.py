"""Consistency of the production brief, skill cues and deliverable atlases."""
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "docs/windbell"
TOOLS = ROOT / "tools/art/windbell"
sys.path.insert(0, str(ROOT / "tools"))
from art import sources


def reference(path):
    if path.startswith("assets/"):
        return (ROOT / path).is_file()
    return path in sources.records()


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
        inputs.update(re.findall(r"`(\w+_model)\.png`", guide))
        source = Path("docs/windbell/source")
        for file in ("hero_prompts.json", "ensemble_prompts.json", "recruit_prompts.json", "family_field_prompts.json"):
            for job in read_json(ART / file).values():
                for path in job["referenced_image_paths"]:
                    self.assertTrue(reference(path), path)
        self.assertEqual({Path(p) for p in sources.records() if Path(p).parent == source}, {source / (key + ".png") for key in inputs}
                         | {source / "party_signals.svg", source / "techniques.svg"})

    def test_motion_tracks_complete_both_half_strides(self):
        sheets = ROOT / "assets/sprites/windbell/field"
        for path in (sheets / "raine.tres", sheets / "hilda.tres", sheets / "roland.tres"):
            for line in path.read_text().splitlines():
                if '"walk_' in line or '"run_' in line:
                    keys = re.findall(r'SubResource\("(\w+)"\)', line)
                    with self.subTest(actor=path.stem, track=line.split('&"')[-1]):
                        self.assertEqual(len(set(keys)), len(keys))
                        self.assertEqual(len(keys), 16)

    def test_all_enemy_cycles_have_two_strips_and_grounded_rest(self):
        for key, foe in read_json(ROOT / "data/enemies.json")["enemies"].items():
            with self.subTest(key=key):
                self.assertIn("field_walk", foe)
                motion = foe["field_walk"]
                sheet = ROOT / motion["sheet"].removeprefix("res://")
                size = 192 if png_size(ROOT / foe["sprite_path"].removeprefix("res://"))[0] == 320 else 128
                self.assertEqual(png_size(sheet), (size * 16, size * (2 if motion["gait"] == "fly" else 4)))

    def test_production_records_and_originals(self):
        catalog = sources.records()
        self.assertTrue(set(sources.EXTRAS) <= catalog.keys())
        for path, item in catalog.items():
            self.assertRegex(item["sha256"], "^[0-9a-f]{64}$")
            self.assertEqual(len(item["size"]), 2)
            self.assertTrue(all(type(n) is int and n > 0 for n in item["size"]))
            self.assertNotIn("..", Path(path).parts)
            self.assertTrue(path.startswith(("docs/windbell/", "docs/market/")))
        for region in ("market", "windbell"):
            layout = read_json(ROOT / "tools/art" / region / "layout.json")
            for name, spec in layout.items():
                if "rows" not in spec or "cols" not in spec:
                    continue
                cuts = catalog[f"docs/{region}/source/{name}.png"]["cuts"]
                self.assertCountEqual(cuts, [",".join(map(str, line)) for line in sources.cuts(spec)])
                self.assertTrue(all(type(n) is int and 0 <= n < 0.28 * 255 for n in cuts.values()))
        if sources.library().exists() or os.environ.get("WIND_ART_ROOT"):
            sources.verify(sources.library(), catalog)

    def test_reject_missing_or_changed_external_art(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            catalog = sources.records()
            with self.assertRaisesRegex(ValueError, "list has changed"):
                sources.verify(folder, catalog)
            with self.assertRaisesRegex(ValueError, "Invalid production"):
                sources.verify(folder, {"../file": {}})
            for key in sources.EXTRAS:
                target = folder / key
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(b"invalid")
            with self.assertRaisesRegex(ValueError, "Changed production input"):
                sources.verify(folder, {key: catalog[key] for key in sources.EXTRAS})

    def test_field_cells_match_the_world_pixel_grid(self):
        sprites = ROOT / "assets/sprites"
        registry = read_json(ROOT / "data/asset_manifest.json")["assets"]
        field = {ROOT / entry["path"] for entry in registry.values() if entry["category"] == "character"}
        sheets = set()
        for folder in (sprites / "windbell/field", sprites / "chimes"):
            for resource in folder.glob("*.tres"):
                with self.subTest(field=resource.stem):
                    text = resource.read_text(encoding="utf8")
                    sheet = ROOT / re.search(r'path="res://([^"]+\.png)"', text)[1]
                    sheets.add(sheet)
                    width, height = png_size(sheet)
                    self.assertIn((width, height), ((2880, 320), (1600, 320)))
                    regions = re.findall(r"region = Rect2\(([^)]+)\)", text)
                    self.assertEqual(len(regions), width * height // 6400)
                    self.assertCountEqual(regions, [f"{x}, {y}, 80, 80" for x in range(0, width, 80)
                                                    for y in range(0, height, 80)])
        for key, rows in (("father", 8), ("young_raine", 4)):
            sheet = sprites / f"windbell/field/{key}.png"
            sheets.add(sheet)
            self.assertEqual(png_size(sheet), (2880, 80 * rows))
        self.assertEqual(sheets, field)

    def test_portraits_have_full_resolution_sources_and_single_owners(self):
        heroes = read_json(ROOT / "data/characters.json")["characters"]
        sprites = ROOT / "assets/sprites"
        rendered = []
        for region in ("windbell", "market"):
            layout = read_json(ROOT / "tools/art" / region / "layout.json")
            pages = layout["expressions"].copy()
            if region == "windbell":
                moods = ("neutral", "happy", "sweat", "surprise", "angry", "embarrassed", "sad", "serious")
                for actor in heroes:
                    pages[actor + "_faces"] = [actor + "/" + mood for mood in moods]
            for name, expressions in pages.items():
                with self.subTest(page=name):
                    width, height = sources.records()[f"docs/{region}/source/{name}.png"]["size"]
                    columns = min(4, len(expressions))
                    rows = (len(expressions) + columns - 1) // columns
                    self.assertGreaterEqual(width, columns * 360)
                    self.assertGreaterEqual(height, rows * 360)
                    self.assertEqual(len(layout[name]["rows"]), rows + 1)
                    for edges in layout[name]["cols"]:
                        self.assertEqual(len(edges), columns + 1)
                for expression in expressions:
                    actor, mood = expression.split("/")
                    rendered.append(sprites / (f"portraits/{actor}.png" if mood == "neutral" else
                                               f"windbell/faces/{actor}_{mood}.png"))
        faces = list((sprites / "windbell/faces").glob("*.png"))
        portraits = [p for p in (sprites / "portraits").glob("*.png")
                     if p.stem not in ("young_raine", "father", "narrator", "august", "bardo", "cora")]
        self.assertCountEqual(rendered, faces + portraits)

    def test_every_battle_actor_has_eight_source_poses(self):
        layout = read_json(TOOLS / "layout.json")
        actors = set(read_json(ROOT / "data/characters.json")["characters"]) | {"xiaobai", "xuetuan"}
        for actor in actors:
            name = actor + "_action"
            with self.subTest(sheet=name):
                self.assertIn(name, layout)
                spec = layout[name]
                self.assertEqual(len(spec["rows"]), 3)
                self.assertEqual([len(row) for row in spec["cols"]], [5, 5])
                self.assertEqual(len(spec["heights"]), 8)
                if actor not in ("xiaobai", "xuetuan"):
                    self.assertEqual(len(spec["offsets"]), 8)

    def test_monster_pose_columns(self):
        layout = read_json(TOOLS / "layout.json")
        for key, spec in layout["monsters"].items():
            with self.subTest(monster=key):
                columns = spec.get("flip_columns", [])
                self.assertIsInstance(columns, list)
                self.assertTrue(all(type(i) is int and 0 <= i < 4 for i in columns))
                self.assertEqual(len(columns), len(set(columns)))

    def test_skill_cues_follow_books(self):
        report = subprocess.check_output([sys.executable, "-B", TOOLS / "skill_art.py", "--check"], text=True)
        self.assertEqual(report.strip(), "17 traits, 119 active skills, 102 passives, 442 rank V endings")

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
                self.assertTrue(reference("docs/windbell/source/" + name + ".png"))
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
                    self.assertTrue(reference(asset), asset)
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
                self.assertEqual(len(set(passives)), 6)
                self.assertIn("、".join(passives), index)
                entries = re.findall(r"^### (.+?) · (.+?)\n\n[^\n]+\n[^\n]+\n\| 一 \| (\d+) SP。(.+?) \|", book, re.M)
                self.assertEqual([kind for _, kind, _, _ in entries],
                                 ["招牌", "招牌", "专长", "进修 Lv.4", "进修 Lv.6", "进修 Lv.10", "绝技"])
                for name, kind, sp, effect in entries:
                    source = growth if kind.startswith("进修") else party
                    row = next(line for line in source.splitlines()
                               if f"{name}（{sp}）" in line or f"{name} | {sp} |" in line)
                    self.assertIn(effect.rstrip("。"), row)
                self.assertIn(key, heroes)
                hero = heroes[key]
                trained = [hero["study_skill"], *hero.get("advanced", [])]
                level_six = [skills[sid] for sid in trained if skills[sid]["learn_level"] == 6]
                self.assertEqual([(move["name"], move["sp_cost"], move["learn_cost"]) for move in level_six],
                                 [(entries[4][0], int(entries[4][2]), 2)])
                self.assertLessEqual(set(passives[-2:]), {v["name"] for v in hero["talents"].values()})
                equipped = [skills[skill] for skill in hero["skills"]]
                self.assertCountEqual([(x["name"], x["sp_cost"]) for x in equipped],
                                      [(name, int(sp)) for name, _, sp, _ in entries[:2]])
                effects = {name: effect for name, _, _, effect in entries}
                weapons = {"bow": "弓", "shield": "盾", "staff": "杖", "dagger": "短刃", "sword": "剑", "axe": "斧"}
                elements = {"wind": "风", "fire": "火", "ice": "冰", "lightning": "雷",
                            "dark": "暗", "leaf": "草", "none": ""}
                for skill in equipped + level_six:
                    if not skill["hits"]:
                        continue
                    effect = effects[skill["name"]].replace("短刃基础", "短刃")
                    tags = weapons[skill["weapon_type"]] + elements[skill["element"]]
                    self.assertIn(f'{tags} {skill["power"]:.2f}', effect)
                    effect = effect.split("改为")[0]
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
        skills = read_json(ROOT / "data/skills.json")["skills"]
        expected = []
        for hero, data in heroes.items():
            expected.extend((hero, skill) for skill in data["skills"])
            courses = [data["study_skill"], *data.get("advanced", [])]
            expected.extend((hero, skill) for skill in courses if skills[skill]["learn_level"] == 6)
        self.assertEqual(len(expected), 51)
        self.assertCountEqual([(hero, skill) for hero, skill, _, _ in cues], expected)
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
                for kind, expected in [("field", (2880, 320)), ("battle", (size * 4, size * 2))]:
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
