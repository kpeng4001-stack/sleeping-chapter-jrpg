"""Run the same content checks that protect exports against progression dead ends."""

from pathlib import Path
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import validate_project as validator
from validation import tables


class ProgressionTests(unittest.TestCase):
    def setUp(self):
        self.data = tables.load_tables(ROOT)
        self.objects = self.data["interactables"]["interactables"]
        self.rooms = self.data["rooms"]["rooms"]

    def errors(self):
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_loaded_data(self.data)
        return errors

    def test_current_routes_and_dynamic_sources(self):
        self.assertEqual(self.errors(), [])
        self.assertEqual(self.data, tables.load_tables(ROOT))

    def test_mandatory_story_checkpoints_are_ordered(self):
        steps = self.data["journey"]["journey"]["milestones"]["signature"]["steps"]
        steps[-4], steps[-3] = steps[-3], steps[-4]
        self.assertIn("unordered story checkpoints in windmill_guardian", str(self.errors()))

    def test_railcar_only_moves_staged_riders_together(self):
        scene = self.data["dialogues"]["dialogues"]["dlg_track"]
        stage = scene["staging"]
        car = stage["railcar"]
        cast = self.data["characters"]["characters"]
        for riders in ([], ["raine", "raine"], ["noah"], [None], "raine"):
            with patch.object(validator, "ERRORS", []) as errors:
                stage["railcar"] = dict(car, riders=riders)
                validator.check_staging("dlg_track", scene, cast)
                self.assertIn("railcar", str(errors))
        stage["railcar"] = car
        scene["lines"][0]["motion"]["hilda"] = [234, 215]
        with patch.object(validator, "ERRORS", []) as errors:
            validator.check_staging("dlg_track", scene, cast)
            self.assertIn("Invalid motion", str(errors))

    def test_interaction_rejects_a_duplicate_actor(self):
        entry = self.objects["frost_shepherd"]["default"][-1]
        actor = {"id": "raine", "pos": [290, 245], "facing": "up"}
        entry["staging"] = {"focus": [288, 240], "actors": [actor, actor]}
        self.assertIn("Invalid or repeated actor in frost_shepherd.default", str(self.errors()))

    def test_hint_for_a_later_stage_cannot_be_shadowed(self):
        rows = self.rooms["room_ember_hall"]["hints"]
        rows[0], rows[1] = rows[1], rows[0]
        self.assertIn("shadowed hint in room_ember_hall", str(self.errors()))

    def test_side_quest_cannot_become_an_implied_milestone(self):
        steps = self.data["journey"]["journey"]["milestones"]["lunchboxes"]["steps"]
        steps.insert(1, {"flag": "flag_meadow_home", "goal": "回到牧场。", "papers": []})
        self.assertIn("optional milestone flag_meadow_home", str(self.errors()))

    def test_missing_precondition_for_arrival(self):
        steps = self.data["journey"]["journey"]["milestones"]["lunchboxes"]["steps"]
        steps[:] = [s for s in steps if s["flag"] != "flag_ch1_valve"]
        self.assertIn("unordered arrival checkpoints in room_ember_hall", str(self.errors()))

    def test_profiles_use_distinct_main_story_steps_in_order(self):
        notes = self.data["characters"]["characters"]["hilda"]["bio_updates"]
        for flag in (notes[0]["flag"], notes[-1]["flag"], "flag_meadow_home"):
            notes[1]["flag"] = flag
            self.assertIn("characters.hilda.bio_updates", str(self.errors()))

    def test_key_behind_own_gate(self):
        gate = next(p for p in self.rooms["room_wheat_town"]["portals"] if p["target_room"] == "room_windbell_road")
        gate["requires_flag"] = "flag_boss_windmill_defeated"
        self.assertIn("unreachable room room_windbell_road", str(self.errors()))

    def test_room_has_no_return_route(self):
        self.rooms["room_ember_hall"]["portals"].clear()
        self.assertIn("no return route from room_ember_hall", str(self.errors()))

    def test_hidden_branch_and_repeat_payout(self):
        self.objects["raine_bed"]["default"][0].pop("condition")
        rack = self.objects["canyon_boxes"]["default"]
        repeat = next(row for row in rack if row.get("condition", {}).get("flag") == "flag_ch1_boxes")
        repeat["condition"] = {"flag": "flag_ch1_signal"}
        payout = next(i for i, row in enumerate(rack) if row.get("actions"))
        errors = str(self.errors())
        self.assertIn("raine_bed.default[1]: shadowed", errors)
        self.assertIn(f"canyon_boxes.default[{payout}]: repeatable reward", errors)

    def test_item_and_camp_story_have_no_source(self):
        actions = self.objects["cat_dough"]["path_actions"]["treat"]["actions"]
        actions[:] = [a for a in actions if a.get("id") != "old_copper_coin"]
        self.objects["notice_board_01"]["default"][0]["actions"].clear()
        errors = str(self.errors())
        self.assertIn("no source for items.old_copper_coin", errors)
        self.assertIn("no source for skits.skit_noah_lost", errors)

    def test_impossible_quest_dependencies(self):
        stage = self.objects["npc_postman_joe"]["default"][0]
        stage["condition"]["flag"] = "flag_joe_letter_01_done"
        self.assertIn("quests.letter: unreachable flag_joe_letter_01_started", str(self.errors()))

    def test_conditional_fallback_cannot_give_a_reward(self):
        self.objects["raine_bed"]["default"][-1]["condition"] = {"inspect_count_gte": 4}
        self.objects["raine_bed"]["default"][-1]["actions"] = [{"type": "add_gold", "amount": 1}]
        self.assertIn("raine_bed.default[2]: unsafe fallback", str(self.errors()))

    def test_repeatable_choice_and_illogical_exploration(self):
        branch = self.objects["ruin_survey_plate"]["default"][0]["choices"][0]
        branch["actions"] = [{"type": "add_item", "id": "old_copper_coin"}]
        self.objects["raine_bed"]["default"][1]["condition"]["min_explored_objects"] = 1000
        errors = str(self.errors())
        self.assertIn("ruin_survey_plate.default[0]: repeatable reward", errors)
        self.assertIn("raine_bed.default[1]: shadowed", errors)

    def test_condition_on_earlier_row_is_a_real_dependency(self):
        rows = self.objects["npc_tov"]["default"]
        rows[0]["condition"]["flag"] = "flag_meadow_home"
        rows[0]["condition"]["time_of_day"] = "night"
        rows[1]["condition"] = {"flag": "flag_meadow_home", "equals": False, "time_of_day": "day"}
        rows.append({"lines": rows[-1]["lines"]})
        self.assertIn("npc_tov.default[4]: shadowed", str(self.errors()))

    def test_circular_crafting_recipe(self):
        shops = self.data["shops"]["shops"]
        shops["npc_orio"]["service"]["offers"]["tonic"]["costs"] = {"apple_juice": 1}
        shops["npc_rowan"]["service"]["offers"]["juice"]["costs"] = {"mint_tonic": 1}
        errors = str(self.errors())
        self.assertIn("no source for items.apple_juice", errors)
        self.assertIn("no source for items.mint_tonic", errors)

    def test_missing_initial_or_malformed_economy_values(self):
        for field in ("initial_qty", "price"):
            for value in (False, "1", 1.5, -1, None):
                with self.subTest(field=field, value=value):
                    with patch.dict(self.data["items"]["items"]["old_copper_coin"], {field: value}):
                        self.assertIn("items.old_copper_coin." + field, str(self.errors()))

    def test_entry_constants_must_still_point_into_the_campaign(self):
        original = Path.read_text

        def changed(path, *args, **kwargs):
            source = original(path, *args, **kwargs)
            if path.name == "constants.gd":
                return source.replace('INTRO_DIALOGUE_ID := "dlg_prologue_wakeup"', 'INTRO_DIALOGUE_ID: String = "missing"')
            return source

        with patch.object(Path, "read_text", changed):
            self.assertIn("invalid entry INTRO_DIALOGUE_ID", str(self.errors()))

    def test_irrelevant_item_and_safe_fallback_do_not_mask_legal_stages(self):
        rows = self.objects["raine_bed"]["default"]
        rows.insert(0, {"condition": {"has_item": "old_gear"}, "lines": rows[-1]["lines"]})
        rows[-1]["condition"] = {"inspect_count_gte": 5}
        self.assertEqual(self.errors(), [])

    def test_registered_flags_are_in_readable_markdown_tables(self):
        original = Path.read_text
        self.assertEqual(self.errors(), [])

        def interrupted(path, *args, **kwargs):
            source = original(path, *args, **kwargs)
            if path.name == "flag_registry.md":
                return source.replace("| `flag_seen_pickle_seal`", "\nNotes\n| `flag_seen_pickle_seal`")
            return source

        with patch.object(Path, "read_text", interrupted):
            self.assertIn("outside a registry table", str(self.errors()))
