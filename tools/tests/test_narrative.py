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

    def test_morning_asides_and_core_branches_use_the_short_box(self):
        morning = self.data["journey"]["journey"]["morning"]
        morning["asides"]["inn_stove_01"][0]["text"] = "风" * 37
        props = self.data["interactables"]["interactables"]
        branch = next(row for row in props["npc_roland"]["default"] if "choices" in row)
        branch["choices"][0]["lines"][0]["text"] = "风\n铃\n响"
        props["npc_noah"]["default"][1]["lines"][0]["text"] = "湖边——看那里。"
        props["frost_shepherd"]["default"][2]["choices"][0]["lines"][0]["text"] = "雪" * 37
        self.assert_flagged("morning.asides.inn_stove_01[0]", "choices[0].lines[0]: exceeds 2 lines",
                            "npc_noah.default[1]", "frost_shepherd.default[2].choices[0].lines[0]")

    def test_rhythm_checks_both_flag_values_even_when_answers_are_far_apart(self):
        active = {"condition": {"flag": "seen"}}
        inactive = {"condition": {"flag": "seen", "equals": False}}
        actor = {"speaker": "莱恩", "text": "听。"}
        note = {"speaker": "旁白", "text": "铃响。"}
        scene = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]
        scene["lines"] = [note | active, note, note | inactive, actor, actor]
        self.assertEqual(narrative.check(self.data, ROOT), [])
        scene["lines"] = [actor | active, note | inactive, note, actor, note]
        self.assert_flagged("narration ratio 3/4")

    def test_collection_gates_retain_original_line_numbers_and_do_not_duplicate_errors(self):
        actor = {"speaker": "莱恩", "text": "听。"}
        note = {"speaker": "旁白", "text": "铃响。"}
        scene = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]
        for field in ("requires_skit", "requires_book"):
            scene["lines"] = [note, actor | {field: "one"}, note, note, actor | {field: "two"}]
            matches = [msg for msg in narrative.check(self.data, ROOT) if "consecutive narration" in msg]
            self.assertEqual(len(matches), 1)
            self.assertIn("dlg_prologue_wakeup.lines[3]", matches[0])
            scene["lines"] = [note | {field: "one"}, actor | {field: "one"}, note, note, actor, actor]
            self.assertEqual(narrative.check(self.data, ROOT), [])

    def test_exactly_five_long_lines_and_four_line_boundary(self):
        scene = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]
        actor = {"speaker": "莱恩", "text": "风" * 28}
        scene["lines"] = [actor] * 4
        self.assertEqual(narrative.check(self.data, ROOT), [])
        scene["lines"].append(actor)
        self.assert_flagged("5 consecutive long character lines")

    def test_diff_review_handles_inline_escaped_strings_and_file_boundaries(self):
        sample = (
            "+++ b/data/regions/greenfield/interactables.json\n"
            '+ {"lines":[{"text":"风\\n铃\\n响"},{"text":"风\\u2014\\u2014雨"}]}\n'
            '- {"text":"风——雨"}\n'
            "+++ b/data/regions/greenfield/rooms.json\n"
            '+ {"text":"风——雨"}\n'
        )
        hints = narrative.review_diff_text(sample)
        self.assertEqual(len(hints), 2)
        self.assertIn("exceeds 2 lines", hints[0])
        self.assertIn("mid-sentence em-dash", hints[1])

    def test_rhythm_respects_shared_conditions_and_the_hidden_louder_reply(self):
        scene = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]
        line = {"speaker": "莱恩", "text": "风" * 28}
        for left, right in (({"time_of_day": "night"}, {"time_of_day": "day"}),
                            ({"inspect_count_eq": 0}, {"inspect_count_gte": 1})):
            scene["lines"] = [line | {"condition": left}, *([line] * 3), line | {"condition": right}]
            self.assertEqual(narrative.check(self.data, ROOT), [])
        shout = {"speaker": "莱恩", "text": "快！"}
        quiet = {"speaker": "莱恩", "text": "等等。"}
        scene["lines"] = [quiet | {"condition": {"flag": "seen"}},
                          shout | {"condition": {"flag": "seen", "equals": False}, "requires_book": "one"},
                          quiet, *([shout] * 4)]
        self.assert_flagged("exclamation ratio 5/6")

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
