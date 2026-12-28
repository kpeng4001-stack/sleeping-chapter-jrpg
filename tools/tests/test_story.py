"""Continuity of the playable prologue and the personal quests."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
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
        words = str(intro["lines"]) + str(beats["compass"]["lines"])
        for detail in ("星镜海", "十年", "罗盘", book["inscription"]):
            self.assertIn(detail, words)
        self.assertIn("下楼", beats["letter"]["goal"])
        self.assertEqual(intro["lines"][0]["sfx"], "latch")
        self.assertIn("序章", intro["title"])
        town = self.data["dialogues"]["dialogues"]["dlg_wheat_town_intro"]
        self.assertIn("信箱", str(town["lines"]))
        for scene in (intro, town, beats["compass"], beats["letter"], beats["delivery"]):
            self.assertNotIn("hilda", str(scene.get("staging", {})))
            self.assertNotIn("hilda", str(scene["lines"]))
        self.assertIn("霜镜高地", str(beats["letter"]["lines"]))
        self.assertIn("南坡", str(beats["breakfast"]["lines"]))
        self.assertIn("面粉", str(beats["delivery"]["lines"]))
        self.assertIn("南坡", str(beats["answer"]["lines"]))
        for branch in beats["answer"]["choices"]:
            self.assertIn("东门", str(branch["lines"]))
        jar = self.props["pickle_jar_01"]["default"][0]
        self.assertIn("东门", jar["lines"][-1]["text"])

    def test_window_remembers_the_playable_walk_home(self):
        prelude = self.data["journey"]["journey"]["prelude"]
        self.assertIn("家门口", str(prelude["turn"]))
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
            ROOT / "data/regions/greenfield/dialogues.json",
            ROOT / "data/regions/greenfield/interactables.json",
            ROOT / "data/regions/red_canyon/dialogues.json",
            ROOT / "data/regions/red_canyon/interactables.json",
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
