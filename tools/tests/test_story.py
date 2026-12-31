"""Continuity of the playable prologue and the personal quests."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import story_report
from validation import tables


class StoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = tables.load_tables(ROOT)
        cls.props = cls.data["interactables"]["interactables"]

    def test_skipping_keeps_the_family_and_the_decree_in_view(self):
        intro = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]
        book = self.data["journey"]["journey"]
        beats = book["morning"]["steps"]
        compass = self.props["raine_compass"]["default"][0]["lines"]
        window = self.props["raine_window"]["default"][0]["lines"]
        words = str(intro["lines"]) + str(beats["attic"]["lines"]) + str(compass) + str(window)
        for detail in ("星镜海", "十年", "罗盘", book["inscription"]):
            self.assertIn(detail, words)
        self.assertIn("下楼", beats["letter"]["goal"])
        self.assertTrue(any(line.get("sfx") == "latch" for line in intro["lines"]))
        self.assertIn("序章", intro["title"])
        town = self.data["dialogues"]["dialogues"]["dlg_wheat_town_intro"]
        self.assertIn("信箱", str(town["lines"]))
        for scene in (intro, town, beats["attic"], beats["letter"]):
            self.assertNotIn("hilda", str(scene.get("staging", {})))
            self.assertNotIn("hilda", str(scene["lines"]))
        self.assertIn("霜镜高地", str(beats["letter"]["lines"]))
        self.assertIn("南坡", str(beats["breakfast"]["lines"]))
        for branch in beats["breakfast"]["choices"]:
            self.assertIn("腌菜缸", str(branch["lines"]))
        jar = self.props["pickle_jar_01"]["default"][0]
        self.assertIn("面粉", str(jar["lines"]))
        self.assertIn("南坡", str(jar["lines"]))
        self.assertIn("东门", jar["lines"][-1]["text"])

    def test_menu_clue_survives_skipping_the_window_without_early_spoilers(self):
        story = self.data["journey"]["journey"]
        first = self.props["raine_compass"]["default"][0]["lines"]
        self.assertNotIn("六风归位", first[0]["text"])
        self.assertNotIn("半圈", str(first))
        for lines in (story["morning"]["asides"]["raine_desk"], self.props["raine_bookshelf"]["default"][0]["lines"]):
            self.assertNotRegex(str(lines), "天上那八字|缺角|「登」")
        intro = self.data["dialogues"]["dialogues"]["dlg_wheat_town_intro"]
        for clue in (story["inscription"], "菜单", "「登」"):
            self.assertIn(clue, str(intro["lines"]))
        menu = next(paper for paper in story["milestones"]["home"]["steps"][0]["papers"] if paper["id"] == "menu")
        self.assertIn(story["inscription"], menu["note"])
        self.assertNotIn("慢半拍", menu["note"])
        self.assertIn("慢半拍", str(story["morning"]["steps"]["breakfast"]["lines"]))

    def test_road_bell_and_meadow_revisits_keep_events_in_order(self):
        journal = self.data["journey"]["journey"]["milestones"]["signature"]["steps"]
        bell = next(p for step in journal for p in step["papers"] if p["id"] == "bell")
        self.assertIn("东门", bell["note"])
        jar = self.props["pickle_jar_01"]["default"][0]["lines"]
        redraw = self.data["dialogues"]["dialogues"]["dlg_redraw_bridge"]["lines"]
        self.assertIn("锤", str(jar))
        self.assertNotIn("红铅笔", str(redraw))
        inference = next(line for line in redraw if "大司南仪" in line["text"])
        self.assertTrue(inference["text"].endswith("？"))
        self.assertNotIn("压了一宿", str(self.props["npc_uncle_ba"]))
        self.assertNotIn("一模一样", str(self.props["supply_display"]))
        for entry in self.props["road_signpost_01"]["default"]:
            lines = entry["lines"]
            self.assertIn("旧风车岭", str(lines))
        rescue = next(line for entry in self.props["road_signpost_01"]["default"]
                      for line in entry["lines"] if "罗兰" in line["text"])
        self.assertEqual(rescue["condition"], {"flag": "flag_roland_headed_to_ruin", "equals": False})
        tov = self.props["npc_tov"]["default"]
        ending = next(e for e in tov if "choices" in e)
        self.assertIn("两拍", str(ending["lines"]))
        for choice in ending["choices"]:
            self.assertIn("两拍", choice["lines"][0]["text"])
            self.assertIn("小七", str(choice["lines"]))
            self.assertIn("第七声", str(choice["lines"]))

    def test_window_remembers_the_playable_walk_home(self):
        prelude = self.data["journey"]["journey"]["prelude"]
        self.assertIn("家门口", str(prelude["chart"]))
        window = self.props["raine_window"]["quest"]
        self.assertNotIn("只画到桥头", str(window))
        self.assertIn("家门口", str(window["lines"]))

    def test_characters_do_not_announce_skill_unlocks_or_controls(self):
        for key, prop in self.props.items():
            for choice in prop.get("quest", {}).get("choices", []):
                self.assertNotIn("EX「", str(choice["lines"]), key)
                self.assertNotIn("等在关口签了名", str(choice["lines"]), key)
        self.assertNotIn("JRPG", str(self.props["town_well"]))
        for scene in self.data["dialogues"]["dialogues"].values():
            for line in scene["lines"]:
                if line.get("speaker") != "旁白":
                    self.assertNotRegex(line["text"], r"按 (Z|Tab|M)")
        for prop_id in ("ruin_mural_01", "town_market_sign"):
            for stage in self.props[prop_id]["default"]:
                for line in stage["lines"]:
                    self.assertNotRegex(line["text"], r"按 (Z|Tab|M)", prop_id)
        west_bed = self.props["inn_west_bed"]["default"][0]["lines"][0]["text"]
        east_bed = self.props["inn_east_bed"]["default"][0]["lines"][0]["text"]
        self.assertNotEqual(west_bed, east_bed)
        for prop_id in ("cat_dough", "home_dairy"):
            narr = "".join(
                line["text"] for stage in self.props[prop_id]["default"]
                for line in stage["lines"] if line.get("portrait") == "narrator"
            )
            self.assertNotIn("你", narr, prop_id)
        self.assertNotIn("手欠", str(self.props["home_dairy"]))

    def test_character_ages_and_wait_captions_fit_setting(self):
        joe = self.data["characters"]["characters"]["postman_joe"]
        self.assertGreaterEqual(joe["age"], 50)
        benches = [shop["caption"] for shop in self.data["shops"]["shops"].values() if shop.get("wait_only")]
        self.assertEqual(len(benches), len(set(benches)))
        mia_char = self.data["characters"]["characters"]["mia"]
        mia_npc = self.data["npcs"]["npcs"]["npc_mia"]
        self.assertEqual(mia_char["title"], mia_npc["title"])

    def test_narrative_texts_avoid_ai_slang_and_template_bloat(self):
        banned = (
            "爽点", "高潮设计", "核心钩子", "自行脑补", "温馨提示", "严肃警告",
            "超隔热", "女大佬", "喜剧战神", "纸片人", "优秀游戏", "化学反应",
            "全场沸腾", "鸦雀无声", "直冲天灵盖", "得意扬扬", "热情小蜜蜂", "失联",
        )
        targets = [
            ROOT / "docs/story_bible.md",
            ROOT / "docs/regions/00_greenfield_story.md",
            ROOT / "docs/regions/01_copper.md",
            ROOT / "docs/regions/02_frost.md",
            ROOT / "docs/regions/03_coral.md",
            ROOT / "docs/regions/04_forest.md",
            ROOT / "docs/regions/05_sand.md",
            ROOT / "docs/regions/06_starisland.md",
            ROOT / "data/items.json",
            ROOT / "data/books.json",
            ROOT / "data/codex.json",
            ROOT / "data/characters.json",
            ROOT / "data/path_actions.json",
            ROOT / "data/shops.json",
            ROOT / "data/skits.json",
            ROOT / "data/journey.json",
            ROOT / "data/town_life.json",
            *sorted((ROOT / "data/regions").glob("*/dialogues.json")),
            *sorted((ROOT / "data/regions").glob("*/interactables.json")),
        ]
        for path in targets:
            content = path.read_text(encoding="utf8")
            for term in banned:
                self.assertNotIn(term, content, f"{path.relative_to(ROOT)} contains {term}")
        items_text = (ROOT / "data/items.json").read_text(encoding="utf8")
        self.assertLessEqual(items_text.count("！"), 5)
        for key, action in self.data["path_actions"]["path_actions"].items():
            self.assertGreaterEqual(len(action["description"]), 14, key)
        for doc in sorted((ROOT / "docs/regions").glob("0[0-6]_*.md")):
            self.assertLessEqual(doc.read_text(encoding="utf8").count("——"), 3, doc.name)
        self.assertLessEqual((ROOT / "docs/story_bible.md").read_text(encoding="utf8").count("——"), 8)

    def test_speaker_names_and_cross_chapter_continuity(self):
        speakers_by_portrait = {}

        def collect(node):
            if isinstance(node, dict):
                if "text" in node and node.get("portrait") and node.get("speaker"):
                    speakers_by_portrait.setdefault(node["portrait"], set()).add(node["speaker"])
                for value in node.values():
                    collect(value)
            elif isinstance(node, list):
                for item in node:
                    collect(item)

        for key in ("dialogues", "interactables", "journey", "skits", "path_actions"):
            collect(self.data[key])
        for portrait, names in speakers_by_portrait.items():
            if portrait != "narrator":
                self.assertEqual(len(names), 1, f"{portrait} has inconsistent speaker names: {sorted(names)}")

        amu_bio = self.data["characters"]["characters"]["amu"]["bio"]
        self.assertNotIn("守了六十年", amu_bio)
        for doc in (ROOT / "docs/story_bible.md", ROOT / "docs/regions/04_forest.md"):
            self.assertNotIn("守了六十年", doc.read_text(encoding="utf8"), doc.name)

        chronicle = self.data["books"]["books"]["book_sol_chronicle"]["pages"][0]["footnotes"][0]
        self.assertIn("近三年", chronicle)
        self.assertIn("六车木柴", chronicle)
        chronicle_p4 = self.data["books"]["books"]["book_sol_chronicle"]["pages"][3]["body"]
        self.assertIn("仅余十字", chronicle_p4)
        self.assertNotIn("仅余八字", chronicle_p4)

        chars = self.data["characters"]["characters"]
        self.assertNotIn("复核人", chars["noah"]["bio"])
        self.assertNotIn("签下自己名字", chars["noah"]["bio"])
        self.assertNotIn("白瓷面具", chars["saen"]["bio"])
        self.assertNotIn("撬开道岔", chars["saen"]["bio"])
        hilda_frost = next(
            row["text"] for row in chars["hilda"]["bio_updates"] if row["flag"] == "flag_ch2_arrived"
        )
        self.assertNotIn("纸袋", hilda_frost)
        self.assertIn("袖口", hilda_frost)

        compass_revisit = self.props["raine_compass"]["default"][1]["lines"]
        self.assertTrue(any(line.get("condition", {}).get("flag") == "flag_prologue_seal_obtained"
                            and line.get("condition", {}).get("equals") is True for line in compass_revisit))

        for npc_id, keyword in (("npc_brann", "山口工坊"), ("npc_maud", "红烟堡"),
                                ("npc_soren", "赤铜峡谷"), ("npc_piper", "红烟堡")):
            lines = self.props[npc_id]["default"][1]["lines"]
            self.assertTrue(any(line.get("condition", {}).get("flag") == "flag_prologue_completed"
                                and line.get("condition", {}).get("equals", True) is True
                                and keyword in line["text"] for line in lines), npc_id)

        mia_after = self.props["npc_mia"]["default"][0]["lines"]
        xiaokui = next(line for line in mia_after if line.get("condition", {}).get("flag") == "flag_tale_raine_levels")
        self.assertIn("小葵", xiaokui["text"])
        self.assertNotIn("小学徒", xiaokui["text"])

        seventh = self.data["skits"]["skits"]["skit_seventh_note"]["lines"]
        self.assertNotIn("sad", [line["mood"] for line in seventh])

    def test_character_titles_and_chapter1_additions_match_story_bible(self):
        chars = self.data["characters"]["characters"]
        self.assertEqual(chars["hilda"]["title"], "流浪大厨 / 前盾卫副队长")
        self.assertEqual(chars["noah"]["title"], "寒钟修道院占星学徒")
        self.assertEqual(chars["kasim"]["title"], "退隐沙舟老手")
        self.assertEqual(chars["saen"]["title"], "极风教团外勤修士")
        self.assertEqual(chars["roland"]["title"], self.data["npcs"]["npcs"]["npc_roland"]["title"])
        self.assertEqual(chars["finn"]["title"], self.data["npcs"]["npcs"]["npc_finn"]["title"])
        for table_file in (ROOT / "data").rglob("*.json"):
            content = table_file.read_text(encoding="utf8")
            self.assertNotIn("银币", content, str(table_file.relative_to(ROOT)))
            self.assertNotIn("金币", content, str(table_file.relative_to(ROOT)))
            self.assertNotIn("白面具修士", content, str(table_file.relative_to(ROOT)))
        for doc_file in [ROOT / "README.md", *(ROOT / "docs").rglob("*.md")]:
            text = doc_file.read_text(encoding="utf8")
            self.assertNotIn("白面具修士", text, str(doc_file.relative_to(ROOT)))
            if doc_file != ROOT / "docs/story_bible.md":
                self.assertNotIn("金币", text, str(doc_file.relative_to(ROOT)))
                self.assertNotIn("银币", text, str(doc_file.relative_to(ROOT)))

        books = self.data["books"]["books"]
        for bid, title in (("book_canyon_elevator", "蒸汽电梯防跳层生存手册"),
                           ("book_shield_cooking", "盾牌的九十九种烹饪可能"),
                           ("book_red_forge_history", "红烟堡矿脉热力学简史")):
            self.assertEqual(books[bid]["title"], title)
        self.assertEqual(self.data["skits"]["skits"]["skit_rail_grill"]["title"], "为什么矿车轨道旁边要装烧烤架")
        blaze = self.data["items"]["items"]["blaze_wind_seal"]["passive"]
        self.assertEqual(blaze, {"slot": "resonance", "type": "boost_blaze", "min_bp": 2, "damage_percent": 18, "burn_turns": 2})
        self.assertIn("cat_soot", self.props)
        self.assertIn("tavern_counter", self.props)
        self.assertIn("letter_canyon", self.data["journey"]["journey"]["quests"])
        for npc_id in ("npc_brann", "npc_maud", "npc_bess", "npc_soren", "npc_piper"):
            lines = self.props[npc_id]["default"][1]["lines"]
            self.assertTrue(any(line.get("condition", {}).get("flag") == "flag_ch1_completed" for line in lines), npc_id)

    def test_dialogue_cadence_and_voice_diversity(self):
        report = story_report.analyze(self.data)
        self.assertIn("文本风格体检报告", story_report.format_report(report))
        self.assertGreaterEqual(report["characters"]["short15_ratio"], 0.12)
        self.assertGreaterEqual(report["characters"]["short10"], 30)
        self.assertLessEqual(report["narration"]["note_ratio"], 0.10)
        mia = report["speakers"]["米娅"]
        raine = report["speakers"]["莱恩"]
        self.assertLess(mia["avg_len"], raine["avg_len"] - 3.0)
        self.assertGreaterEqual(mia["short15_ratio"], 0.20)
        lengths = report["skit_lengths"]
        self.assertGreaterEqual(len(set(lengths)), 4)
        self.assertGreaterEqual(max(lengths) - min(lengths), 4)
        for bid, info in report["book_pages"].items():
            self.assertGreaterEqual(info["pages"], 4, bid)

    def test_prologue_and_chapter1_pixel_ui_and_anti_ai_guardrails(self):
        ai_cliches = ("某种意义上", "仿佛", "不得不说", "命运", "残酷的真相")
        morning = self.data["journey"]["journey"]["morning"]
        buckets = []
        for step_id, step in morning["steps"].items():
            buckets.append((f"morning.steps.{step_id}", step["lines"]))
            for idx, branch in enumerate(step.get("choices", [])):
                buckets.append((f"morning.steps.{step_id}.choices[{idx}]", branch["lines"]))
        for key in ("early", "jar"):
            buckets.append((f"morning.{key}", morning[key]))
        for did, dlg in self.data["dialogues"]["dialogues"].items():
            if did in ("dlg_frost_arrival", "dlg_snow_cart"):
                continue
            buckets.append((f"dialogues.{did}", dlg["lines"]))
        core_props = (
            "raine_window", "raine_compass", "raine_map_poster", "raine_bookshelf",
            "home_kettle", "home_map_tube", "home_door_chime",
            "pickle_jar_01", "npc_uncle_ba", "npc_roland", "npc_postman_joe", "road_signpost_01",
            "copper_bellows", "copper_anvil", "canyon_boxes", "canyon_pot", "canyon_valve", "canyon_rolls", "npc_mia",
        )
        for pid in core_props:
            for idx, block in enumerate(self.props[pid]["default"]):
                buckets.append((f"interactables.{pid}.default[{idx}]", block["lines"]))
        cued_lines = 0
        for label, lines in buckets:
            for idx, line in enumerate(lines):
                text = line["text"]
                self.assertLessEqual(len(text), 36, f"{label}[{idx}] exceeds 36 chars ({len(text)}): {text}")
                self.assertNotIn("——", text, f"{label}[{idx}] uses em-dash: {text}")
                for term in ai_cliches:
                    self.assertNotIn(term, text, f"{label}[{idx}] contains AI cliche {term}: {text}")
                if {"emote", "face", "shake", "pause"} & line.keys():
                    cued_lines += 1
        self.assertGreaterEqual(cued_lines, 25)
