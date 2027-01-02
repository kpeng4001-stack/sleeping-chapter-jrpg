"""Mutate copies of the shipped content to verify errors identify the offending record."""

from pathlib import Path
import re
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables
import validate_project as validator
from validation import contracts, schema


class SchemaTests(unittest.TestCase):
    def setUp(self):
        self.data = tables.load_tables(ROOT)
        self.jar = self.data["interactables"]["interactables"]["pickle_jar_01"]
        self.house = self.data["rooms"]["rooms"]["room_raine_house"]

    def assert_rejected(self, *messages):
        errors = schema.check(self.data, ROOT)
        for message in messages:
            self.assertTrue(any(message in e for e in errors), (message, errors[:5]))

    def test_field_meals_and_battle_supplies_are_exclusive(self):
        items = self.data["items"]["items"]
        items["roast_skewer"]["battle_effect"] = items["herb_broth"]["battle_effect"]
        items["orchard_apple"]["meal_effect"]["haste"] = 1
        items["wheat_roll"]["meal_effect"]["value"] = 0
        del items["mint_tonic"]["battle_effect"]
        self.assert_rejected("roast_skewer.meal_effect", "orchard_apple.meal_effect",
                             "wheat_roll.meal_effect", "mint_tonic.battle_effect")

    def test_meals_require_valid_durations_and_bonuses(self):
        items = self.data["items"]["items"]
        del items["roast_skewer"]["meal_effect"]["duration_minutes"]
        items["wheat_roll"]["meal_effect"]["duration_minutes"] = True
        items["apple_loaf"]["meal_effect"]["duration_minutes"] = 0
        items["wind_pickle"]["meal_effect"]["bonuses"] = {}
        items["baked_small_fish"]["meal_effect"]["bonuses"] = {"crit": 101}
        items["orchard_apple"]["meal_effect"]["bonuses"] = {"haste": False}
        items["berry_tart"]["meal_effect"]["bonuses"] = {"attack": 2}
        items["smoked_trout"]["meal_effect"]["bonuses"] = {"atk": 1, "def": -2}
        self.assert_rejected(*(key + ".meal_effect" for key in (
            "roast_skewer", "wheat_roll", "apple_loaf", "wind_pickle", "baked_small_fish",
            "orchard_apple", "berry_tart", "smoked_trout")))

    def test_dialogue_keeps_controls_in_narration_and_fits_one_page(self):
        self.assertEqual(schema.check(self.data, ROOT), [])
        line = self.jar["default"][0]["lines"][0]
        line.update(speaker="旁白", text="按 B 翻书。", emphasis="翻书")
        skit = self.data["skits"]["skits"]["skit_watch"]["lines"][0]
        skit["text"] = "按住我的地图。" + "风" * 48
        self.assertEqual(schema.check(self.data, ROOT), [])
        skit["text"] += "风"
        line.update(speaker="莱恩", text="按 B 键翻书。")
        self.assert_rejected("skits.skit_watch.lines[0].text", "interactables.pickle_jar_01.default[0].lines[0].text")

    def test_profiles_need_a_flag_and_must_fit_the_card(self):
        notes = self.data["characters"]["characters"]["hilda"]["bio_updates"]
        notes[1]["flag"] = None
        notes[2].update(flag="", label="换班房" * 3, text="灯" * 69, mood="frown")
        self.assert_rejected("hilda.bio_updates[1].flag", "hilda.bio_updates[2].flag",
                             "hilda.bio_updates[2].label", "hilda.bio_updates[2].text", "hilda.bio_updates[2].mood")

    def test_codex_people_require_a_real_portrait(self):
        entries = self.data["codex"]["entries"]
        del entries["codex_mia"]["portrait"]
        entries["codex_roland_cape"]["portrait"] = "missing"
        entries["codex_blaze_seal"]["portrait"] = "hilda"
        self.assert_rejected("codex_mia.portrait", "codex_roland_cape.portrait", "codex_blaze_seal.portrait")

    def test_snowy_arrival_checks_collection_ids_and_always_has_dialogue(self):
        arrival = self.data["dialogues"]["dialogues"]["dlg_frost_arrival"]
        arrival["lines"] = [{"text": "那本书。", "requires_book": "missing"},
                            {"text": "那张单子。", "requires_skit": "missing"}]
        self.assert_rejected("lines[0].requires_book", "lines[1].requires_skit", "dialogue may have no visible lines")

    def test_unknown_particle_mode_is_rejected(self):
        for mode in ("", "dust_motes", "wind_petals", "snow", "sea_breeze", "fireflies", "sand_drift", "star_motes"):
            with self.subTest(mode=mode):
                self.data["rooms"]["rooms"]["room_frost_springs"]["ambience"]["particles"] = mode
                self.assertEqual(schema.check(self.data, ROOT), [])
        self.data["rooms"]["rooms"]["room_frost_springs"]["ambience"]["particles"] = "sno"
        self.assert_rejected("room_frost_springs.ambience")

    def test_explicit_dialogue_breaks_must_fit_the_postcard(self):
        line = self.jar["default"][0]["lines"][0]
        line.pop("emphasis", None)
        line.update(text="收信人\n关口七号车\n车夫亲启")
        self.assertEqual(schema.check(self.data, ROOT), [])
        for caption in ("天\n地\n风\n火", "天\n \n地", "天\n", "\n地"):
            line.update(text=caption)
            self.assert_rejected("interactables.pickle_jar_01.default[0].lines[0].text")

    def test_story_sketches_leave_space_for_the_illustration(self):
        scene = self.data["dialogues"]["dialogues"]["dlg_shift_start"]
        line = scene["lines"][0]
        line.update(sketch="lunchbox", paper=["过路簿", "莱恩", "希尔达"])
        self.assertEqual(schema.check(self.data, ROOT), [])
        for symbol in ("roll", "ram", "unknown", ["seven"]):
            line["sketch"] = symbol
            self.assert_rejected("dlg_shift_start.lines[0].sketch")
        line.update(sketch="seven", paper=["七" * 17, "莱恩", "希尔达"])
        self.assert_rejected("dlg_shift_start.lines[0].sketch")
        del line["paper"]
        self.assert_rejected("dlg_shift_start.lines[0].sketch")
        self.jar["default"][0]["lines"][0].update(sketch="home", paper=["烤串", "存根", "取肉"])
        self.assert_rejected("pickle_jar_01.default[0].lines[0].sketch")

    def test_masked_speakers_still_need_an_actor_and_a_short_name(self):
        line = self.data["dialogues"]["dialogues"]["dlg_track"]["lines"][0]
        line["alias"] = "白瓷面具"
        self.assert_rejected("dlg_track.lines[0].alias")
        line.update(speaker="塞恩", portrait="saen", alias="一二三四五六七")
        self.assert_rejected("dlg_track.lines[0].alias")

    def test_reward_illustrations_have_one_known_key_per_caption(self):
        quests = self.data["journey"]["journey"]["quests"]
        quests["letter"]["reward_icons"][0] = "missing"
        quests["badge"]["reward_icons"] = []
        quests["kerchief"]["reward_icons"] = ["gold"]
        self.assert_rejected("letter.reward_icons", "badge.reward_icons", "kerchief.reward_icons")

    def test_walking_npc_needs_directional_tracks(self):
        self.data["npcs"]["npcs"]["npc_lina"]["sprite_frames"] = "res://assets/sprites/windbell/battle/raine.tres"
        self.assert_rejected("npc_lina.sprite_frames", "walk_")

    def test_incomplete_party_stride_and_duplicate_feet(self):
        sheet = ROOT / "assets/sprites/windbell/field/raine.tres"
        text = sheet.read_text()
        line = next(row for row in text.splitlines() if '"walk_left"' in row)
        feet = re.findall(r'SubResource\("\w+"\)', line)
        repeated = line.replace(feet[1], feet[0])
        original = Path.read_text
        for replacement in (repeated, line.replace('"loop": true', '"loop": false')):
            with patch.object(Path, "read_text", lambda path, *a, **kw: text.replace(line, replacement)
                              if path == sheet else original(path, *a, **kw)):
                self.assert_rejected("characters.raine.sprite_frames", "walk_left")

    def test_independent_step_timer_is_retired(self):
        self.data["audio"]["audio"]["step_distance"] = 36
        self.assert_rejected("step_distance")

    def test_station_walks_stay_near_the_interaction(self):
        npc = self.data["rooms"]["rooms"]["room_bell_meadow"]["npcs"][0]
        for value in (0, True, 3.4, -99, "left"):
            with self.subTest(value=value):
                npc["pace_x"] = value
                self.assert_rejected("pace_x")

    def test_enemies_in_every_region_need_an_animation(self):
        for key in ("lost_ram", "steam_colossus", "ore_cart"):
            foe = self.data["enemies"]["enemies"][key]
            with self.subTest(key=key), patch.dict(foe):
                foe.pop("field_walk", None)
                self.assert_rejected(key, "field_walk")

    def test_field_walk_sheet_and_motion(self):
        foes = self.data["enemies"]["enemies"]
        for key, value in (("sheet", foes["mail_mole"]["field_walk"]["sheet"]),
                           ("gait", "slide"), ("stride", 0), ("period_ms", True), ("period_ms", -1)):
            with self.subTest(key=key), patch.dict(foes["lost_ram"]["field_walk"], {key: value}):
                self.assert_rejected("lost_ram.field_walk." + key)
        with patch.dict(foes["lost_ram"]["field_walk"], {"gait": "fly", "stride": 0}):
            self.assert_rejected("lost_ram.field_walk.sheet", "32-frame")
        foes["honey_guard"]["field_walk"]["stride"] = 1
        self.assert_rejected("honey_guard.field_walk.stride")

    def test_bestiary_requires_text_art_and_a_real_encounter(self):
        foe = self.data["enemies"]["enemies"]["geode"]
        original = foe.copy()
        foe.update(faces_left="false", trace=" ", trail_name="", family=7, codex_note="", sprite_path="res://assets/missing.png")
        self.assert_rejected("geode.faces_left", "geode.trace", "geode.trail_name", "geode.family", "geode.codex_note", "geode.sprite_path")
        foe.update(original)
        self.data["encounters"]["encounters"]["canyon_rail"]["enemies"].remove("geode")
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_battle_data(self.data)
            self.assertIn("geode.unreachable bestiary entry", str(errors))

    def test_all_table_shapes(self):
        self.assertEqual(self.data.keys(), schema.CONFIGS.keys() | schema.RECORDS.keys())
        self.assertEqual(schema.check(self.data, ROOT), [])
        for name, document in self.data.items():
            table = next(iter(document.values()))
            record = table if name in schema.CONFIGS else next(iter(table.values()))
            with self.subTest(table=name), patch.dict(record, {"invented_field": True}):
                self.assert_rejected(f"[Schema] {name}", "invented_field")

    def test_commission_targets_and_rotation(self):
        board = self.data["journey"]["journey"]["commissions"]
        board["rotations"][0].append(board["chain"][0])
        board["contacts"].append("missing")
        jobs = board["jobs"]
        jobs["daily_bread"]["target"] = "roland_kerchief"
        jobs["daily_grass"]["target"] = "windmill_guardian"
        jobs["daily_salve"]["target"] = "linen"
        jobs["daily_well"]["qty"] = True
        jobs["forge_fire"]["gold"] = 0
        self.assert_rejected("each job", "contacts", "daily_bread", "daily_grass", "daily_salve", "daily_well", "forge_fire")

    def test_patrol_hunt_target(self):
        encounters = self.data["encounters"]["encounters"]
        encounters["meadow_swarm"]["rotation"]["night"][0] = ["honey_guard", "mail_mole"]
        encounters["road_grass"]["rotation"]["day"][0] = ["lily_frog"]
        self.assert_rejected("patrol must retain", "daily_grass", "daily_swarm")

    def test_commission_stories(self):
        jobs = self.data["journey"]["journey"]["commissions"]["jobs"]
        jobs["daily_well"]["scene"] = []
        jobs["daily_mill"]["issuer"] = "town_well"
        jobs["daily_apple"]["reply"] = " "
        jobs["daily_wax"]["after"] = 123
        jobs["daily_grass"]["scene"] = []
        jobs["forge_fire"]["scene"][0]["actions"] = []
        self.assert_rejected("daily_well", "daily_mill", "daily_apple", "daily_wax", "daily_grass", "forge_fire")

    def test_solo_commissions_keep_roadside_conversations_out_of_town(self):
        jobs = self.data["journey"]["journey"]["commissions"]["jobs"]
        self.assertTrue(any(line["portrait"] == "hilda" for line in jobs["daily_sign"]["scene"]))
        self.assertEqual(schema.check(self.data, ROOT), [])
        jobs["daily_well"]["scene"][0]["portrait"] = "hilda"
        jobs["forge_fire"]["scene"][0]["speaker"] = "希尔达"
        self.assert_rejected("jobs.daily_well.scene[0]", "jobs.forge_fire.scene[0]")

    def test_camp_story_triggers(self):
        skits = self.data["skits"]["skits"]
        skits["skit_cat"]["unlock"] = {"inspect": "missing"}
        skits["skit_watch"]["unlock"] = {"trade": "free"}
        skits["skit_cape"]["unlock"] = {"flag": "flag_x", "trade": "rest"}
        skits["skit_lamp"]["lines"] = skits["skit_lamp"]["lines"][:2]
        skits["skit_shield_egg"]["lines"] = skits["skit_shield_egg"]["lines"] * 2
        self.assert_rejected("skit_cat", "skit_watch", "skit_cape", "skit_lamp", "skit_shield_egg")

    def test_companion_story_contract(self):
        quests = self.data["journey"]["journey"]["quests"]
        quests["hilda_green"]["companion"] = "absent"
        steps = quests["raine_green"]["steps"]
        steps[0]["object"] = "missing"
        steps[0]["lines"][0]["paper"] = ["incomplete"]
        steps[1]["choices"][0]["flag"] = steps[0]["flag"]
        steps[1]["choices"][1]["journal"] = ""
        steps[2]["lines"][0]["condition"] = {"flag": steps[3]["flag"]}
        self.assert_rejected("hilda_green.companion", "steps[0].object", "paper", "unique companion flag",
                             "choices[1].journal", "earlier choice")

    def test_quest_stages(self):
        quests = self.data["journey"]["journey"]["quests"]
        quests["kerchief"]["steps"][0]["has_item"] = "missing"
        quests["letter"]["steps"] = []
        quests["badge"]["steps"][0]["has_item"] = "roast_skewer"
        self.assert_rejected("quests.kerchief.steps", "quests.letter", "quests.badge.steps")

    def test_emphasis_matches_one_phrase(self):
        line = self.jar["default"][0]["lines"][0]
        line.update(text="沿着旧桥去找新桥。", emphasis="新桥")
        self.assertEqual(schema.check(self.data, ROOT), [])
        for term in ("桥", "石桥", "", 2, " 新桥"):
            line["emphasis"] = term
            self.assert_rejected("lines[0].emphasis")

    def test_stage_cues_validate_emote_face_shake_and_pause(self):
        line = self.jar["default"][0]["lines"][0]
        line.update(emote={"raine": "!"}, face={"raine": "right"}, shake=2.5, pause=0.25)
        self.assertEqual(schema.check(self.data, ROOT), [])
        line.update(emote={"raine": "heart"}, face={"raine": "north"}, shake=True, pause=2.5)
        self.assert_rejected("lines[0].emote", "lines[0].face", "lines[0].shake", "lines[0].pause")

    def test_cue_targets_and_types(self):
        line = self.jar["default"][0]["lines"][0]
        line.update(face={"player": "left", "npc_roland": "up"}, emote={"follower": "!", "raine": "?"})
        self.assertEqual(schema.check(self.data, ROOT), [])
        line.update(face={"rianne": "up"}, emote={"../MapRoot": "!"})
        self.assert_rejected("lines[0].face", "lines[0].emote")
        line.update(face={"raine": ["up"]}, emote={"hilda": {}})
        self.assert_rejected("lines[0].face", "lines[0].emote")

    def test_stage_variant_uses_a_prop_settled_in_the_same_scene(self):
        scene = self.data["dialogues"]["dialogues"]["dlg_borrow_seal"]
        receipt = scene["lines"][1]
        self.assertEqual(receipt.get("show_variant"), "pickle_jar_01")
        self.assertEqual(schema.check(self.data, ROOT), [])
        for invalid in ("not_a_prop", "raine_window", "ruin_survey_plate", []):
            receipt["show_variant"] = invalid
            self.assert_rejected("dlg_borrow_seal.lines[1].show_variant")
        receipt["show_variant"] = "pickle_jar_01"
        scene["actions"] = []
        self.assert_rejected("dlg_borrow_seal.lines[1].show_variant")

    def test_delivery_uses_item_name(self):
        self.data["journey"]["journey"]["commissions"]["jobs"]["daily_bread"]["goal"] = "交付麦包 × 2"
        self.assert_rejected("daily_bread.goal")

    def test_side_quest_journal(self):
        quests = self.data["journey"]["journey"]["quests"]
        quests["letter"]["steps"][0]["journal"] = " "
        quests["kerchief"]["steps"][1]["journal"] = "风" * 65
        del quests["badge"]["steps"][0]["journal"]
        self.assert_rejected("letter.steps[0].journal", "kerchief.steps[1].journal", "badge.steps[0]")

    def test_regional_callbacks(self):
        journey = self.data["journey"]["journey"]
        journey["milestones"]["lunchboxes"]["on_arrival"] = 1
        quests = journey["quests"]
        for key, flag in (("upstairs", "flag_tale_hilda_tab"), ("late_supper", "flag_tale_hilda_flip")):
            quests[key]["steps"][0]["lines"][0]["condition"] = {"flag": flag}
        self.assert_rejected("on_arrival must be boolean", "upstairs.steps[0]: callback", "late_supper.steps[0]: callback")

    def test_milestones(self):
        cfg = self.data["journey"]["journey"]
        marks = cfg["milestones"]
        marks["signature"]["steps"][-1]["papers"].clear()
        self.assert_rejected("final step needs a keepsake")
        first = marks["home"]["steps"][0]
        first["papers"][0]["id"] = first["papers"][1]["id"]
        marks["signature"]["steps"][0]["flag"] = first["flag"]
        self.assert_rejected("duplicate story object", "repeated flag")
        cfg["route"].pop()
        self.assert_rejected("journey.route")

    def test_morning_illustration_and_letter_width(self):
        steps = self.data["journey"]["journey"]["morning"]["steps"]
        roll = steps["breakfast"]["lines"][4]
        roll["sketch"] = "roll"
        self.assertEqual(schema.check(self.data, ROOT), [])
        roll["paper"] = ["井边", "咬了一口", "留给爹"]
        self.assert_rejected("breakfast.lines[4].sketch")
        compass = self.data["interactables"]["interactables"]["raine_compass"]["default"][0]["lines"]
        compass[0]["exhibit"] = "bad"
        compass[2]["sketch"] = "bad"
        steps["letter"]["lines"][1]["paper"][0] = "信" * 17
        jar = self.data["interactables"]["interactables"]["pickle_jar_01"]["default"][0]["lines"]
        jar[8]["sketch"] = "buns"
        self.assert_rejected("raine_compass.default[0].lines[0].exhibit", "raine_compass.default[0].lines[2].sketch",
                             "letter.lines[1].sketch", "pickle_jar_01.default[0].lines[8].sketch")

    def test_morning_targets_choices_and_solo_visits(self):
        route = self.data["journey"]["journey"]["morning"]
        route["steps"]["letter"]["target"] = "pickle_jar_01"
        route["steps"]["breakfast"]["choices"][1]["actions"] = [{"type": "add_gold", "amount": 50}]
        route["steps"]["letter"]["lesson"] = "encounter"
        route["steps"]["attic"]["text"] = "长" * 29
        route["friend"]["pos"] = [9999, 300]
        route["asides"].pop("raine_wardrobe")
        self.assert_rejected("morning.steps.letter.target", "breakfast.choices[1]", "morning.steps.letter.lesson",
                             "morning.steps.attic.text", "morning.friend.pos", "morning.asides.raine_wardrobe")

    def test_morning_cannot_show_the_companion_in_the_bedroom(self):
        route = self.data["journey"]["journey"]["morning"]
        route["steps"]["attic"]["lines"][0]["portrait"] = "hilda"
        route["asides"]["raine_desk"][0]["speaker"] = "希尔达"
        route["steps"]["letter"]["choices"][0]["lines"][0]["portrait"] = "hilda"
        route["steps"]["breakfast"]["choices"].clear()
        route["friend"]["collider_size"] = [0, 23]
        self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]["lines"][0]["portrait"] = "hilda"
        self.assert_rejected("morning.steps.attic.lines", "morning.asides.raine_desk", "letter.choices[0].lines",
                             "morning.steps.breakfast.choices", "morning.friend.collider_size", "dlg_prologue_wakeup.lines")

    def test_milestone_first_inspection(self):
        stage = self.data["journey"]["journey"]["milestones"]["signature"]["steps"][1]
        self.assertEqual(schema.check(self.data, ROOT), [])
        stage.pop("first_inspection", None)
        self.assert_rejected("pickle_jar_01.default[0]", "first_inspection")
        for wrong in ("raine_desk", "unknown", []):
            stage["first_inspection"] = wrong
            self.assert_rejected("signature.steps[1].first_inspection")
        stage["first_inspection"] = "pickle_jar_01"
        self.jar["default"][0]["condition"]["inspect_count_eq"] = 2
        self.assert_rejected("signature.steps[1].first_inspection")

    def test_register(self):
        self.data["journey"]["journey"]["register"]["names"].pop()
        self.data["dialogues"]["dialogues"]["dlg_west_farewell"]["lines"].pop()
        self.assert_rejected("journey.register.names", "dlg_west_farewell.register")

    def test_receipt(self):
        self.data["dialogues"]["dialogues"]["dlg_borrow_seal"]["lines"][1]["paper"] = ["x", "", "x"]
        self.assert_rejected("dlg_borrow_seal.lines[1].paper")

    def test_book_page_illustrations_require_existing_assets(self):
        pages = self.data["books"]["books"]["book_sol_chronicle"]["pages"]
        self.assertEqual(len(pages), 4)
        self.assertTrue(all("image" in page for page in pages))
        self.assertEqual(schema.check(self.data, ROOT), [])
        pages[0]["image"] = "res://assets/sprites/ui/missing_plate.png"
        pages[1]["image"] = "/tmp/plate.png"
        self.assert_rejected("books.book_sol_chronicle.pages[0].image", "books.book_sol_chronicle.pages[1].image")

    def test_memory_text_fits_the_portrait_and_direction_strip(self):
        lines = self.data["journey"]["journey"]["prelude"]
        lines["away"][1] = "风" * 28
        lines["promise"][1] = "两行\n台词"
        lines["chart"][0] = "标" * 33
        lines["flash"][1] = "走\t路"
        lines["window"].append("第三行会压住下沿")
        self.assert_rejected("journey.prelude.away", "journey.prelude.promise",
                             "journey.prelude.chart", "journey.prelude.window", "journey.prelude.flash")

    def test_field_guidance_requires_a_local_target_and_fitting_text(self):
        lessons = self.data["tutorials"]["tutorials"]
        self.assertEqual({k for k, v in lessons.items() if "trail" in v},
                         {"walk", "doors", "talk", "run", "encounter", "dial"})
        lessons["walk"]["trail"]["target"] = "living_to_town"
        lessons["doors"]["trail"]["room"] = "missing"
        lessons["talk"]["trail"]["near"] = "分行\n不会显示"
        lessons["run"]["trail"]["via"] = [9999, -7]
        lessons["encounter"]["trail"]["text"] = "长" * 33
        lessons["dial"]["trail"]["heading"] = " "
        self.assert_rejected(*(f"tutorials.{key}.trail" for key in ("walk", "doors", "talk", "run", "encounter", "dial")))

    def test_battle_instruction_fits_one_header_and_one_line(self):
        entries = self.data["tutorials"]["tutorials"]
        self.assertEqual({k for k, v in entries.items() if "cue" in v},
                         {"commands", "target", "skills", "items", "weakness", "break", "boost"})
        entries["commands"]["cue"][0] = "字" * 15
        entries["weakness"]["cue"].append("多一行")
        entries["target"]["cue"][1] = "提示\n多了一行"
        entries["items"]["cue"] = None
        entries["boost"]["cue"] = ["标题", 1]
        self.assert_rejected(*(f"tutorials.{key}.cue" for key in ("commands", "weakness", "target", "items", "boost")))

    def test_attic_exhibit_labels_and_notes_must_fit_their_slots(self):
        journey = self.data["journey"]["journey"]
        self.assertIn("exhibits", journey)
        self.assertEqual(schema.check(self.data, ROOT), [])
        panels = journey["exhibits"]
        panels["sky"][0] = "风" * 42
        panels["pins"].pop()
        panels["plates"][1] = "  "
        panels["compass"][2] = None
        panels["places"][2] = "一行\n两行"
        del panels["traced"]
        self.assert_rejected("journey.exhibits", "traced")
        panels["traced"] = "记下了。"
        self.assert_rejected(*(f"journey.exhibits.{key}" for key in ("sky", "pins", "plates", "compass", "places")))

    def test_prelude(self):
        script = self.data["journey"]["journey"]
        script["prelude"]["lit"] = ["", "x"]
        script["inscription"] = "登"
        self.assert_rejected("journey.prelude.lit", "journey.inscription")
        del script["prelude"]["window"]
        self.assert_rejected("window")

    def test_root_keys_and_prefixes(self):
        self.data["codex"]["codex"] = {}
        self.data["skits"]["skits"]["invented"] = {}
        self.assert_rejected("unknown fields ['codex']", "skits.invented: invalid ID")

    def test_dialogue_exhaustiveness(self):
        lines = self.jar["path_actions"]["inspect"]["lines"]
        flag = {"flag": "flag_seen"}
        lines[:] = [{"text": "A", "condition": flag}, {"text": "B", "condition": flag | {"equals": False}}]
        self.assertEqual(schema.check(self.data, ROOT), [])
        lines[1]["condition"]["has_item"] = "roast_skewer"
        self.assert_rejected("pickle_jar_01.path_actions.inspect.lines: dialogue may have no visible lines")
        lines.clear()
        self.assert_rejected("inspect.lines: dialogue may have no visible lines")

    def test_path_action_costs(self):
        spec = self.jar["path_actions"]["treat"]
        self.assertEqual(schema.check(self.data, ROOT), [])
        for cost in ("", "green_wind_seal", "missing", False, []):
            with self.subTest(cost=cost):
                spec["cost_item"] = cost
                self.assert_rejected("pickle_jar_01.path_actions.treat.cost_item")
        del spec["cost_item"]
        self.assert_rejected("pickle_jar_01.path_actions.treat.cost_item")

    def test_nested_typos_and_actor(self):
        entry = self.jar["default"][0]
        entry["conditon"] = {}
        entry["choices"] = [{"label": "A", "lines": [{"text": "B", "condition": {}}], "actons": []}]
        self.jar["path_actions"]["inspect"]["actor"] = "hilda"
        self.assert_rejected("conditon", "actons", "choices[0].lines[0]: unknown fields", ".inspect.actor")

    def test_invalid_asset_keys_and_paths(self):
        self.jar["default"][0]["lines"][0]["portrait"] = "imaginary_narrator"
        self.jar["sprite_path"] = "/tmp/pixel.png"
        self.house["tileset"] = "res://assets/../assets/tilesets/wheat_town.tres"
        self.assert_rejected(".portrait:", "pickle_jar_01.sprite_path", "room_raine_house.tileset")

    def test_tile_metadata(self):
        self.house["tile_size"] = 16
        self.house["legend"]["w"] = [True, 0]
        self.house["ground_grid"][0] = "?" + self.house["ground_grid"][0][1:]
        self.assert_rejected(".tile_size", ".legend", "ground_grid[0]: unknown symbols")

    def test_duplicate_and_foreign_placement(self):
        objects = self.house["interactables"]
        objects.append(objects[0])
        foreign = self.data["rooms"]["rooms"]["room_wheat_town"]["npcs"][0]
        self.house["npcs"].append(foreign)
        self.assert_rejected("duplicate placement", "misplaced interactable")

    def test_runtime_enums_and_effect_dispatch(self):
        constants = (ROOT / "scripts/core/constants.gd").read_text(encoding="utf8")
        for prefix, array, expected in (("MOOD", "VALID_MOODS", validator.VALID_MOODS),
                                        ("EFFECT", "VALID_EFFECT_TYPES", validator.VALID_ACTIONS)):
            declarations = dict(re.findall(rf'^const ({prefix}_\w+) := "(\w+)"', constants, re.M))
            body = re.search(rf"^const {array}: Array\[String\] = \[(.*?)\]", constants, re.M | re.S)
            self.assertIsNotNone(body)
            self.assertCountEqual(re.findall(r"\w+", body[1]), declarations.keys())
            self.assertCountEqual(declarations.values(), expected)
        rules = (ROOT / "scripts/core/interaction_rules.gd").read_text(encoding="utf8")
        kinds = dict(re.findall(r'^const (EFFECT_\w+) := "(\w+)"', constants, re.M))
        fields = {kinds[key]: set(re.findall(r'"(\w+)"', values))
                  for key, values in re.findall(r"GameConstants\.(EFFECT_\w+): \[(.*?)\]", rules)}
        self.assertEqual(fields, contracts.ACTION_FIELDS)
        state = (ROOT / "autoload/game_state.gd").read_text(encoding="utf8")
        self.assertCountEqual(re.findall(r"^\s*GameConstants\.(EFFECT_\w+):", state, re.M),
                              re.findall(r"^const (EFFECT_\w+) :=", constants, re.M))

    def test_boss_mechanics_contract(self):
        boss = self.data["enemies"]["enemies"]["final_astrolabe"]
        mech = boss["boss_mechanics"]
        self.assertEqual(schema.check(self.data, ROOT), [])
        for bad in ({"phase2_hp_ratio": 1.0}, {"charge_interval": 1}, {"charge_skill": "missing"},
                    {"charge_multiplier": 1.0}, {"phase2_line": ""}, {"extra_flag": True},
                    {"stances": [mech["stances"][0]]},
                    {"stances": [{"name": "错位", "weaknesses": ["fire"]}, mech["stances"][1]]}):
            with self.subTest(bad=bad), patch.dict(mech, bad):
                self.assert_rejected("final_astrolabe.boss_mechanics")
