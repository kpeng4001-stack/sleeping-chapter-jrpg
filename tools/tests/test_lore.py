"""Check the earliest point at which a player can read each journal entry."""

from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import lore, tables


class JournalContinuityTests(unittest.TestCase):
    def setUp(self):
        self.data = tables.load_tables(ROOT)
        self.codex = self.data["codex"]["entries"]
        self.books = self.data["books"]["books"]

    def test_attic_map_does_not_give_away_joes_second_letter(self):
        props = self.data["interactables"]["interactables"]
        unlock = {"type": "unlock_codex", "id": "codex_raine_father"}
        self.assertIn(unlock, props["raine_map_poster"]["path_actions"]["inspect"]["actions"])
        self.assertNotIn("炖菜", str(self.codex["codex_raine_father"]))
        self.assertIn("炖菜", str(self.codex["codex_tavern_recipe"]))
        self.assertNotIn("酒馆账台", str(self.books["book_shield_cooking"]))

    def test_dawn_and_seal_are_separate_discoveries(self):
        self.assertIn("破晓", self.codex["codex_pickle_jar"]["description"])
        self.assertNotIn("借据", str(self.codex["codex_uncle_ba"]))
        self.assertNotIn("青风之印", self.data["items"]["items"]["wind_pickle"]["description"])
        self.assertIn("十二斤半", self.data["items"]["items"]["green_wind_seal"]["roast"])

    def test_mine_information_arrives_in_order(self):
        self.assertNotIn("守阀记录", str(self.books["book_red_forge_history"]))
        self.assertNotIn("小满", str(self.codex["codex_steam_colossus"]))
        self.assertIn("阿葵", self.codex["codex_blaze_seal"]["description"])
        self.assertIn("借调", self.data["items"]["items"]["blaze_wind_seal"]["roast"])

    def test_grass_map_is_readable_without_the_chronicle(self):
        self.assertIn("每年多烧六车木柴", str(self.books["book_sol_chronicle"]))
        entry = self.codex["codex_noah"]
        self.assertNotIn("柴", str(entry))
        self.assertIn("妹妹", str(entry))
        self.assertIn("草", entry["description"])
        self.assertIn("我把红铅笔", entry["roast_note"])

    def test_survival_handbook_numbers_and_recovery_match_gameplay(self):
        pages = self.books["book_battle_memo"]["pages"]
        for index in ("一、", "二、", "三、"):
            self.assertIn(index, pages[2]["body"])
        self.assertIn("救援费", str(pages[2]))
        self.assertIn("石井", str(pages[2]))

    def test_skit_respects_which_hand_is_free(self):
        skits = self.data["skits"]["skits"]
        spoon = str(skits["skit_spoon"]["lines"])
        self.assertNotIn("只能用左手", spoon)
        self.assertIn("值岗", spoon)
        self.assertIn("摸着", str(skits["skit_rivet"]["lines"]))

    def test_shipped_lore_keeps_notes_and_optional_clues_separate(self):
        self.assertEqual(lore.check(self.data), [])

    def test_late_clues_are_rejected_in_early_records_only(self):
        self.codex["codex_raine_father"]["roast_note"] = "铁砧酒馆"
        self.books["book_red_forge_history"]["pages"][0]["footnotes"][0] = "¹ 守阀记录"
        errors = "\n".join(lore.check(self.data))
        self.assertIn("codex.codex_raine_father", errors)
        self.assertIn("books.book_red_forge_history", errors)
        self.assertNotIn("codex_tavern_recipe", errors)

    def test_footnotes_follow_the_same_page_and_match_their_references(self):
        pages = self.books["book_battle_memo"]["pages"]
        pages[0]["footnotes"] = []
        pages[1]["footnotes"] = ["²"]
        pages[2]["footnotes"].append("³ 重复脚注")
        pages[3]["body"] = "没有脚注标记。"
        errors = "\n".join(lore.check(self.data))
        for index in range(len(pages)):
            self.assertIn(f"books.book_battle_memo.pages[{index}]", errors)
