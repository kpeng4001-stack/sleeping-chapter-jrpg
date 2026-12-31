"""Read the same route variants as a player arriving with or without optional clues."""

from itertools import product
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables


def pages(scene, *flags):
    result = []
    for line in scene["lines"]:
        cond = line.get("condition", {})
        if not cond or (cond["flag"] in flags) == cond.get("equals", True):
            result.append(line)
    return result


def text(lines, portrait=None):
    return "".join(line["text"] for line in lines if portrait is None or line["portrait"] == portrait)


class JourneyContinuity(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        data = tables.load_tables(ROOT)
        cls.scenes = data["dialogues"]["dialogues"]
        cls.props = data["interactables"]["interactables"]
        cls.journey = data["journey"]["journey"]
        cls.book = cls.journey["register"]
        cls.skits = data["skits"]["skits"]

    def test_convoy_and_return_cart_survive_missing_intro_or_survey_clue(self):
        for intro, inspected in product((True, False), repeat=2):
            flags = [k for k, on in (("flag_roland_headed_to_ruin", intro),
                                     ("flag_compass_inspected", inspected)) if on]
            redraw = pages(self.scenes["dlg_redraw_bridge"], *flags)
            loan = pages(self.scenes["dlg_borrow_seal"], *flags)
            with self.subTest(intro=intro, inspected=inspected):
                self.assertEqual("星纹" in text(redraw), inspected)
                self.assertEqual(sum("bridge_survey" in line for line in redraw), 1)
                self.assertIn("南坡", text(redraw, "roland"))
                self.assertIn("麦包", text(redraw, "roland"))
                self.assertIn("牙印", text(redraw, "roland"))
                self.assertIn("大司南仪", text(redraw, "raine"))
                self.assertIn("回麦穗镇", text(redraw, "roland"))
                self.assertIn("平底锅", text(loan, "uncle_ba"))
                self.assertIn("十二斤半", text(loan, "uncle_ba"))
                self.assertIn("赤铜峡谷", text(loan, "raine"))
                self.assertIn("三年前", text(loan, "hilda"))
                self.assertIn(self.book["place"], text(loan, "hilda"))
                self.assertIn("敲", text(loan, "hilda"))
                self.assertNotIn("升井", text(loan))
                self.assertEqual(len(redraw), 8 + int(inspected))
                self.assertGreaterEqual(len(loan), 12)
                self.assertLessEqual(len(loan), 15)

    def test_the_friends_decide_to_go_together_before_turning_the_slip(self):
        lines = pages(self.scenes["dlg_west_farewell"])
        address = next(i for i, line in enumerate(lines) if line.get("register") == "address")
        before = lines[:address]
        self.assertIn("南坡", text(before, "uncle_ba"))
        self.assertIn("焦边", text(before))
        self.assertIn(self.book["town"], text(before, "hilda"))
        self.assertIn("敲", text(before, "raine"))
        self.assertIn("画", text(before, "raine"))
        self.assertIn("背地图筒", text(lines[address + 1:], "raine"))

    def test_recognition_and_promises_pay_off_in_order(self):
        morning = self.journey["morning"]
        breakfast = text(morning["steps"]["breakfast"]["lines"])
        self.assertIn("小羊", breakfast)
        self.assertIn("小羊", text(morning["steps"]["letter"]["lines"]))
        self.assertNotIn("鱼干", text(morning["asides"]["inn_display"]))
        first = text(pages(self.scenes["dlg_borrow_seal"]))
        self.assertIn("平底锅", first)
        self.assertIn("钩", first)
        arrival = text(pages(self.scenes["dlg_shift_start"]))
        self.assertIn("钩", arrival)
        self.assertIn("封井钟", arrival)
        self.assertIn("七天假条", arrival)

    def test_canyon_papers_match_the_props_the_characters_recognize(self):
        def illustrated(lines, symbol):
            matches = [line for line in lines if line.get("sketch") == symbol]
            self.assertEqual(len(matches), 1, symbol)
            return matches[0]

        order = illustrated(pages(self.scenes["dlg_borrow_seal"]), "seven")
        self.assertIn("七份", "".join(order["paper"]))
        self.assertIn("钩", order["text"])
        copy = illustrated(pages(self.scenes["dlg_shift_start"]), "lunchbox")
        for name in [self.book["band"], self.book["place"], *self.book["names"]]:
            self.assertIn(name, "".join(copy["paper"]))
        self.assertIn("瘪", copy["text"])
        register = illustrated(pages(self.scenes["dlg_loan"]), "prints")
        self.assertIn("借调", "".join(register["paper"]))
        self.assertIn("七个", register["text"])
        ticket = illustrated(pages(self.scenes["dlg_track"]), "tickets")
        rolls = self.props["canyon_rolls"]["default"]
        self.assertEqual(rolls[0]["condition"], {"flag": "flag_ch1_seal_obtained"})
        revisit = illustrated(pages(rolls[0]), "tickets")
        self.assertIn("三张", ticket["text"])
        self.assertEqual(ticket["paper"], revisit["paper"])
        self.assertIn("右角", revisit["text"])
        self.assertNotIn("tickets", str(rolls[-1]))

    def test_optional_shared_route_ends_at_the_well(self):
        route = text(pages(self.skits["skit_menu"]))
        self.assertIn("石井", route)
        self.assertNotIn("我家", route)
        self.assertIn("面团", route)

    def test_track_switch_opens_before_the_rescue_car_crosses(self):
        scene = self.scenes["dlg_track"]
        stage = scene.get("staging", {})
        self.assertEqual({actor["id"] for actor in stage.get("actors", [])}, {"raine", "hilda", "saen"})
        self.assertEqual(stage["railcar"]["riders"], ["raine", "hilda"])
        lines = pages(scene)
        masked = [line for line in lines if line["portrait"] == "saen"]
        self.assertTrue(masked)
        self.assertTrue(all(line.get("alias") == "白瓷面具" for line in masked))
        self.assertNotIn("塞恩", text(lines))
        self.assertIn("担架", text(masked))
        switch = next(i for i, line in enumerate(lines) if "points" in line.get("motion", {}))
        self.assertLess(lines.index(masked[0]), switch)
        self.assertEqual(lines[switch]["sfx"], "latch")
        points = lines[switch]["motion"]["points"]
        ride = [(i, line["motion"]["railcar"][1]) for i, line in enumerate(lines)
                if "railcar" in line.get("motion", {})]
        self.assertLess(ride[0][1], points[1])
        self.assertGreater(ride[-1][1], points[1])
        self.assertTrue(all(y < points[1] or i > switch for i, y in ride))
        self.assertEqual(scene["actions"], [{"type": "set_flag", "key": "flag_ch1_track"}])

    def test_old_signed_save_reaches_mia_with_no_extras(self):
        door = pages(self.scenes["dlg_shift_start"])
        self.assertIn("敲门", text(door, "narrator"))
        self.assertIn(self.book["place"], "".join(p for line in door for p in line.get("paper", ())))
        self.assertIn("全员升井", text(door, "raine"))
        self.assertNotIn("借调", text(door))
        rack = pages(self.props["canyon_boxes"]["default"][-1])
        for worker in ("阿葵", "老石", "双胞胎", "小钳", "舟", "小满"):
            self.assertIn(worker, text(rack))
        self.assertIn("借调", text(rack, "mia"))
        self.assertIn("炽风之印", text(rack, "mia"))
        self.assertIn("盾", text(rack, "mia"))
        self.assertIn("灶膛", text(rack, "raine"))
        self.assertEqual(text(rack).count("灶膛"), 1)

    def test_detours_before_and_after_the_signal(self):
        door = self.scenes["dlg_valve_first"]
        self.assertIn("锅", text(pages(door)))
        tapped = ["flag_ch1_signal"]
        self.assertIn("左下角", text(pages(door, *tapped)))
        for key in ("canyon_boxes", "npc_mia"):
            entry = self.props[key]["default"]
            repeat = next(row for row in entry if row.get("condition", {}).get("flag") == "flag_ch1_boxes")
            self.assertIn("铁砧酒馆", text(pages(repeat)))
            self.assertIn("阀", text(pages(repeat, *tapped)))
        pot = self.props["canyon_pot"]["default"][1]
        self.assertIn("阀", text(pages(pot, *tapped)))
        self.assertIn("矿轨", text(pages(pot, *tapped, "flag_ch1_valve")))

    def test_canyon_backtracking_distinguishes_open_valve_and_finished_crossing(self):
        flags = ["flag_ch1_boxes", "flag_ch1_signal", "flag_ch1_valve"]
        for crossed in (False, True):
            if crossed:
                flags.append("flag_ch1_track")
            for key in ("canyon_boxes", "canyon_valve", "npc_mia"):
                with self.subTest(key=key, crossed=crossed):
                    block = next(row for row in self.props[key]["default"]
                                 if row.get("condition", {}).get("flag") in flags)
                    shown = text(pages(block, *flags))
                    self.assertNotIn("还没拧开", shown)
                    self.assertIn("巨像" if crossed else "矿轨", shown)
                    if crossed:
                        self.assertNotIn("松刹", shown)
                    self.assertFalse(block.get("actions"))

    def test_tale_callbacks_never_gate_the_rescue(self):
        for choice in ("", "fish", "ruts"):
            pot = pages(self.props["canyon_pot"]["default"][-1], "flag_tale_raine_" + choice)
            self.assertEqual([line["sfx"] for line in pot if "sfx" in line],
                             ["pipe_call", "pipe_last", "lid_reply"])
            self.assertIn("旧矿轨", text(pot))
            self.assertIn("阀", text(pot))
            self.assertEqual("鱼" in text(pot), choice == "fish")
            self.assertEqual("车辙" in text(pot), choice == "ruts")
        for choice in ("", "tab", "seam"):
            valve = pages(self.props["canyon_valve"]["default"][2], "flag_tale_hilda_" + choice)
            self.assertIn("五串", text(valve, "mia"))
            self.assertEqual("纸耳" in text(valve), choice == "tab")
            self.assertEqual("横缝" in text(valve), choice == "seam")

    def test_crew_and_captain_each_get_an_answer(self):
        rescue = pages(self.scenes["dlg_rescue"])
        loan = pages(self.scenes["dlg_loan"])
        self.assertIn("第七副", text(rescue))
        self.assertIn("停", text(rescue))
        self.assertIn("封井钟", text(loan))
        self.assertIn("全员升井", text(loan, "mia"))
        self.assertIn("炉心", text(loan, "raine"))
        self.assertIn("新支管", text(loan, "raine"))
        self.assertIn("七个", text(loan))
        self.assertIn("换班房", text(loan, "mia"))
        self.assertTrue(any(line["speaker"] == "矿工阿葵" and line["portrait"] == "" for line in loan))
        supper = pages(self.props["npc_mia"]["default"][1])
        order = ("后门", "对不起", "副队……希尔达", "守阀记录", "写信", "洗完")
        positions = [text(supper).rindex(word) for word in order]
        self.assertEqual(positions, sorted(positions))
        self.assertNotIn("明早往北", text(supper))
        self.assertNotIn("停在半空", text(supper))
        self.assertIn("寒钟修道院", text(supper, "raine"))
        self.assertIn("辣油", text(supper))
        track = pages(self.scenes["dlg_track"])
        self.assertIn("井下早空了", text(track, "raine"))
        cat_narr = text([line for row in self.props["cat_soot"]["default"] for line in row["lines"]], "narrator")
        self.assertNotIn("你", cat_narr)
        self.assertNotIn("铁灰矿猫缩成颗滚圆的铁灰", cat_narr)

    def test_two_distinct_decisions_on_the_roll_and_loan_form(self):
        rescue = pages(self.scenes["dlg_rescue"])
        apprentice = [line for line in rescue if line["speaker"] == "矿工小满"]
        self.assertIn("闸柄", text(apprentice))
        self.assertTrue(all(line["portrait"] == "" for line in apprentice))
        loan = pages(self.scenes["dlg_loan"])
        record = next(i for i, line in enumerate(loan) if line.get("sketch") == "prints")
        vote = next(i for i, line in enumerate(loan) if line["speaker"] == "矿工阿葵")
        signed = next(i for i, line in enumerate(loan) if "借出单" in "".join(line.get("paper", [])))
        self.assertLess(record, vote)
        self.assertLess(vote, signed)
        self.assertIn("借调", loan[record]["text"])
        self.assertIn("借", loan[vote]["text"])
        self.assertNotIn("焊回井下了", loan[vote]["text"])
        self.assertIn("七人", "".join(loan[signed]["paper"]))

    def test_return_to_the_attic_is_after_the_departure(self):
        lamp = self.skits["skit_lamp"]
        self.assertEqual(lamp["unlock"]["requires_flag"], "flag_prologue_completed")
        scene = text(pages(lamp))
        self.assertNotIn("早上看你", scene)
        self.assertIn("黄窗", scene)

    def test_revisits_wait_for_the_matching_tale(self):
        for name, flag, after in (("canyon_lift", "flag_tale_raine_levels", "后门"),
                                  ("canyon_route", "flag_tale_raine_levels", "小葵"),
                                  ("canyon_basket", "flag_tale_hilda_supper", "针脚")):
            room = self.props[name]["default"][-1]
            before = pages(room, "flag_ch1_completed")
            later = pages(room, "flag_ch1_completed", flag)
            with self.subTest(name=name):
                self.assertTrue(before)
                self.assertNotIn(after, text(before))
                self.assertIn(after, text(later))
                self.assertNotIn(before[0], later)

    def test_early_skits_share_the_inn_history_without_a_home_visit(self):
        eggs = text(pages(self.skits["skit_shield_egg"]))
        self.assertIn("三个月", eggs)
        self.assertIn("要是", eggs)
        book = text(pages(self.skits["skit_noah_lost"]))
        self.assertNotIn("你家", book)
        self.assertIn("四个月", book)
        self.assertIn("红笔", book)
        self.assertIn("念叨", book)

    def test_frost_springs_recognition_and_portraitless_speakers(self):
        arrival = self.scenes["dlg_frost_arrival"]["lines"]
        for has_skit, has_book in product((False, True), repeat=2):
            shown = [
                line for line in arrival
                if (not line.get("requires_skit") or has_skit)
                and (not line.get("requires_book") or has_book)
            ]
            with self.subTest(has_skit=has_skit, has_book=has_book):
                self.assertIn("诺亚", text(shown, "raine"))
                self.assertIn("莱恩", text(shown, "noah"))
                self.assertTrue(any(line["speaker"] == "门内老板娘" and line["portrait"] == "" for line in shown))
                self.assertNotIn("风铃驿站", text(shown))
                if has_book:
                    self.assertIn("阁楼书架", text(shown, "raine"))
                    self.assertIn("每年多烧六车木柴", text(shown, "noah"))

        shepherd = self.props["frost_shepherd"]["default"]
        first_talk = shepherd[-1]
        self.assertTrue(any(line["speaker"] == "牧童" and line["portrait"] == "" for line in first_talk["lines"]))
        self.assertIn("麦包", text(first_talk["lines"], "hilda"))
        self.assertNotIn("我的蛋", text(first_talk["lines"]))
        shore_revisit = next(row for row in shepherd if row.get("condition", {}).get("flag") == "flag_ch2_shore")
        self.assertTrue(any(line["speaker"] == "牧童" and line["portrait"] == "" for line in shore_revisit["lines"]))
        self.assertNotIn("明早来放羊的是我妹妹", text(shore_revisit["lines"]))

        noah_draw = next(row for row in self.props["npc_noah"]["default"]
                         if row.get("condition", {}).get("flag") == "flag_ch2_shore")
        self.assertTrue(any(line["speaker"] == "牧童" and line["portrait"] == "" and line["text"] == "这面呢？"
                            for line in noah_draw["lines"]))

    def test_first_visit_has_evidence_and_the_guide_checks_it_on_return(self):
        crossing = self.props["frost_shepherd"]["default"][-1]
        self.assertIn("热", text(crossing["lines"]))
        self.assertIn("冰", text(crossing["choices"][0]["lines"]))
        self.assertIn("泥", text(crossing["choices"][2]["lines"]))
        pool = self.props["frost_pool"]["default"]
        before = text(pages(pool[-1]))
        after = text(pages(pool[0], "flag_ch2_shore", "flag_ch2_grass"))
        self.assertNotEqual(before, after)
        self.assertIn("南", before)
        self.assertNotIn("兴许", after)
        chart = next(row for row in self.props["npc_noah"]["default"]
                     if row.get("condition", {}).get("flag") == "flag_ch2_shore")
        self.assertIn("水印", text(chart["lines"], "noah"))
        self.assertIn("妹妹", text(chart["lines"], "noah"))

    def test_neighbors_distinguish_the_morning_from_the_return(self):
        jar = self.journey["morning"]["jar"]
        self.assertTrue(any(line["speaker"] == "柴房老巴叔" and line["portrait"] == "" for line in jar))
        bench = self.props["square_bench"]["default"]
        self.assertTrue(any(line["speaker"] == "广场小姑娘" and line["portrait"] == "" for line in bench[0]["lines"]))
        self.assertTrue(any(line["speaker"] == "夜班信使" and line["portrait"] == "" for line in bench[1]["lines"]))
        mayor = text(pages(self.props["npc_mayor_barton"]["default"][2]))
        self.assertIn("划掉", mayor)
        self.assertIn("添回来", mayor)
        rider = text(pages(self.props["npc_roland"]["default"][-1]))
        self.assertIn("路钟", rider)
        self.assertNotIn("我去请", rider)
        for key, after in (("npc_bess", "南坡"), ("npc_postman_joe", "红袜子")):
            visit = self.props[key]["default"][-1]
            with self.subTest(person=key):
                self.assertNotIn(after, text(pages(visit)))
                self.assertIn(after, text(pages(visit, "flag_prologue_completed")))
