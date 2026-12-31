"""Unit tests for the static anti-AI narrative and pixel-UI lint gate."""

from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import narrative, tables


class NarrativeLintTests(unittest.TestCase):
    def setUp(self):
        self.data = tables.load_tables(ROOT)

    def assert_flagged(self, *fragments):
        errors = narrative.check(self.data, ROOT)
        for fragment in fragments:
            self.assertTrue(any(fragment in err for err in errors), (fragment, errors[:8]))

    def test_shipped_project_passes_narrative_gate(self):
        self.assertEqual(narrative.check(self.data, ROOT), [])

    def test_box_length_and_line_count_limits(self):
        dlg = self.data["dialogues"]["dialogues"]["dlg_road_closed"]["lines"][0]
        dlg["text"] = "风" * 37
        skit = self.data["skits"]["skits"]["skit_cat"]["lines"][0]
        skit["text"] = "第一行\n第二行\n第三行"
        self.assert_flagged("dialogues.dlg_road_closed.lines[0]", "skits.skit_cat.lines[0]")

    def test_ai_cliches_written_connectors_and_fluff_narration(self):
        dlg = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]["lines"]
        dlg[0]["text"] = "某种意义上，这就是残酷的真相。"
        dlg[1]["text"] = "因此，我们不得不说这件事。"
        dlg[2]["text"] = "他面不改色地缓缓合上盖子。"
        self.assert_flagged(
            "banned AI cliché '某种意义上'",
            "banned AI cliché '残酷的真相'",
            "stiff written connector '因此'",
            "AI fluff narration phrase '面不改色'",
            "AI fluff narration phrase '缓缓'",
        )

    def test_tour_guide_transitions_and_punctuation_spam(self):
        dlg = self.data["dialogues"]["dialogues"]["dlg_wheat_town_intro"]["lines"]
        dlg[0]["text"] = "不妨去东边广场看看吧！"
        dlg[1]["text"] = "真的吗！！！"
        self.assert_flagged("mechanical tour-guide transition", "excessive punctuation repetition")

    def test_em_dash_rules_allow_trailing_cutoff_and_reject_mid_sentence(self):
        skit = self.data["skits"]["skits"]["skit_bowl"]["lines"][1]
        self.assertTrue(skit["text"].endswith("——"))
        self.assertEqual(narrative.check(self.data, ROOT), [])
        dlg = self.data["dialogues"]["dialogues"]["dlg_wheat_town_intro"]["lines"][0]
        dlg["text"] = "风铃响了——整条街都在议论。"
        self.assert_flagged("mid-sentence or dense em-dash")

    def test_narration_wall_ratio_and_mutually_exclusive_conditions(self):
        closed = self.data["dialogues"]["dialogues"]["dlg_west_closed"]["lines"]
        self.assertEqual(len(closed), 2)
        self.assertEqual(narrative.check(self.data, ROOT), [])

        wakeup = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]["lines"]
        wakeup[:] = [
            {"speaker": "旁白", "portrait": "narrator", "mood": "neutral", "text": "第一句旁白。"},
            {"speaker": "旁白", "portrait": "narrator", "mood": "neutral", "text": "第二句旁白。"},
            {"speaker": "旁白", "portrait": "narrator", "mood": "neutral", "text": "第三句旁白。"},
            {"speaker": "莱恩", "portrait": "raine", "mood": "neutral", "text": "走吧。"},
        ]
        self.assert_flagged("3 consecutive narration boxes", "narration ratio 3/4")

    def test_monotone_long_lines_exclamation_spam_and_voice_consistency(self):
        scene = self.data["dialogues"]["dialogues"]["dlg_shift_start"]["lines"]
        for i in range(6):
            scene[i] = {
                "speaker": "莱恩",
                "portrait": "raine",
                "mood": "neutral",
                "text": "这句台词故意写成匀速满三十字左右来测试防同质化静态门禁啦！",
            }
        scene[6] = {"speaker": "莱恩改名", "portrait": "raine", "mood": "neutral", "text": "嗨！"}
        for i in range(7, len(scene)):
            scene[i]["text"] = "快走！"
        self.assert_flagged(
            "consecutive long character lines",
            "exclamation ratio",
            "inconsistent speaker names",
        )

    def test_diff_review_flags_long_optional_interactable_additions(self):
        sample_diff = (
            "+++ b/data/regions/greenfield/interactables.json\n"
            '+              "text": "这是一条新加的超过三十六个字的可选环境调查物台词用来测试增量提醒功能有没有生效！"\n'
            '+              "text": "门上挂着铜铃——风一吹就响。"\n'
            '+              "text": "短句不报错。"\n'
        )
        hints = narrative.review_diff_text(sample_diff)
        self.assertEqual(len(hints), 2)
        self.assertIn("exceeds 36 chars", hints[0])
        self.assertIn("mid-sentence em-dash", hints[1])
