"""Reject bad audio routes before the player reaches the affected room."""

from pathlib import Path
from struct import iter_unpack
import sys
import unittest
import wave

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables
from validation import audio


class AudioContracts(unittest.TestCase):
    def setUp(self):
        self.data = tables.load_tables(ROOT)
        self.cfg = self.data["audio"]["audio"]

    def assert_fields(self, *fields):
        messages = "\n".join(audio.check(self.data, ROOT))
        for field in fields:
            self.assertIn(field, messages)

    def test_new_room_requires_zone_and_unplaced_encounter_can_use_default(self):
        self.data["encounters"]["encounters"]["another"] = {}
        self.assertEqual(audio.check(self.data, ROOT), [])
        self.data["rooms"]["rooms"]["room_new"] = {}
        self.cfg["rooms"]["room_wheat_town"] = "typo"
        self.cfg["zones"]["town"].update(steps=[], music="unknown", ambience=[])
        self.assert_fields("rooms.room_new", "rooms.room_wheat_town", "town.steps", "town.music", "town.ambience")

    def test_morning_sound_and_its_text_anchor_must_exist(self):
        step = self.data["journey"]["journey"]["morning"]["steps"]["letter"]
        step["lines"][0].update(sfx="missing", sfx_at="missing")
        self.assert_fields("journey.morning.steps.letter.lines[0].sfx", "letter.lines[0].sfx_at")

    def test_ordinary_encounters_follow_the_room(self):
        routes = self.cfg["battle_rooms"]
        routes.pop("room_bell_meadow")
        routes.update(room_fake="battle", room_ember_hall="missing", room_wind_cellar=[])
        self.assert_fields("battle_rooms.room_bell_meadow", "battle_rooms.room_fake",
                           "battle_rooms.room_ember_hall", "battle_rooms.room_wind_cellar")

    def test_boss_tracks_are_exclusive(self):
        routes = self.cfg["encounters"]
        routes.pop("windmill_guardian")
        self.assert_fields("encounters.windmill_guardian")
        routes["windmill_guardian"] = routes["ember_colossus"]
        self.assert_fields("encounters.windmill_guardian", "encounters.ember_colossus")
        routes["windmill_guardian"] = "guardian"
        self.cfg["battle_rooms"]["room_wind_cellar"] = "guardian"
        self.assert_fields("encounters.windmill_guardian")

    def test_boss_exclusivity_checks_the_recording_not_only_the_key(self):
        self.cfg["tracks"]["colossus"]["path"] = self.cfg["tracks"]["battle"]["path"]
        self.assert_fields("encounters.ember_colossus")

    def test_opening_theme_resolves_to_a_dedicated_recording(self):
        for track in ("missing", [], "town", "memory", "guardian"):
            self.cfg["opening_track"] = track
            self.assert_fields("opening_track")

    def test_prelude_and_pipe_signal_require_resolved_audio(self):
        self.cfg["prelude_zone"] = "missing"
        for key in ("pipe_call", "pipe_last", "lid_reply"):
            del self.cfg["sfx"][key]
        self.assert_fields("prelude_zone", "sfx.pipe_call", "sfx.pipe_last", "sfx.lid_reply",
                           "interactables.canyon_pot")

    def test_each_move_has_audio(self):
        self.assertEqual(audio.check(self.data, ROOT), [])
        del self.cfg["skills"]["skill_tailwind"]
        self.assert_fields("skills.skill_tailwind")

    def test_story_knock_counts(self):
        for key, expected in (("knock", 3), ("pipe_call", 6), ("pipe_last", 1), ("lid_reply", 2)):
            path = ROOT / self.cfg["sfx"][key].removeprefix("res://")
            with wave.open(str(path)) as cue:
                self.assertEqual((cue.getnchannels(), cue.getsampwidth()), (1, 2))
                pcm = cue.readframes(cue.getnframes())
                minimum_gap = cue.getframerate() // 10
            attacks = []
            for frame, (value,) in enumerate(iter_unpack("<h", pcm)):
                if abs(value) > 6000 and (not attacks or frame - attacks[-1] > minimum_gap):
                    attacks.append(frame)
            self.assertEqual(len(attacks), expected, key)
            if key == "pipe_call":
                self.assertGreater(attacks[3] - attacks[2], 1.5 * (attacks[1] - attacks[0]))

    def test_line_cues_need_a_unique_anchor_and_safe_gain(self):
        lines = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]["lines"]
        lines[0].update(sfx_at="不在原文", sfx_db=1)
        lines[1] = {"text": "只有音量", "sfx_db": -3}
        lines[2].update(sfx="impact", sfx_at="声", text="钟声与风声")
        lines[3].update(sfx="impact", sfx_at="color", text="[color=blue]蓝色[/color]")
        self.assert_fields("lines[0].sfx_at", "lines[0].sfx_db", "lines[1].sfx_db", "lines[2].sfx_at", "lines[3].sfx_at")

    def test_night_requires_a_valid_overnight_interval_and_routes(self):
        night = self.cfg["night"]
        for start, end in ((0, 300), (1140, 1140), (1440, 300), (1140, True), (1140, -1)):
            night.update(start=start, end=end)
            self.assert_fields("night.hours")
        night.update(start=1140, end=300, fade_seconds=0)
        night["music"].update(town="birds", typo="town")
        night["ambience"].update(birds=[], wind="wind")
        self.assert_fields("night.fade_seconds", "night.music.town", "night.music.typo",
                           "night.ambience.birds", "night.ambience.wind")
        night["music"] = []
        del night["ambience"]
        self.assert_fields("night.music", "night.ambience")

    def test_night_matches_world_clock(self):
        self.assertEqual(audio.check(self.data, ROOT), [])
        self.cfg["night"]["end"] += 1
        self.assert_fields("night.clock")

    def test_score_rejects_unplayable_grids_and_duplicate_tracks(self):
        score = self.cfg["score"]
        score["town"].update(bpm=True, bar=0, alternates=["market", "market"], flag="flag_unknown")
        score["road"]["alternates"] = ["town", "missing"]
        score["battle"]["parts"] = ["charge"]
        self.cfg["tracks"]["charge"]["bpm"] = 0
        self.cfg["tracks"]["lamplight"]["downbeat"] = -1
        self.assert_fields("town.bpm", "town.bar", "town.alternates", "town.flag", "road.alternates",
                           "battle.parts", "charge.bpm", "lamplight.downbeat")

    def test_score_requires_region_and_encounter_routes(self):
        score = self.cfg["score"]
        del score["guardian"]
        score["town"]["alternates"] = []
        score["canyon"]["parts"] = ["town"]
        score["ruin"]["parts"] = [{}]
        score["battle"] = []
        self.assert_fields("score.guardian", "town.alternates", "canyon.parts", "ruin.parts", "score.battle")

    def test_invalid_playback_timing(self):
        self.cfg.update(typing_interval=0, clause_pause=-1, target_delay=True, bridge_delay=3, victory_duck_db=1)
        self.assert_fields("typing_interval", "clause_pause", "target_delay", "bridge_delay", "victory_duck_db")

    def test_missing_workshop_and_writing_cues(self):
        for key in ("forge", "alchemy", "quill"):
            self.cfg["sfx"].pop(key)
        self.assert_fields("sfx.forge", "sfx.alchemy", "sfx.quill")

    def test_assets_cannot_escape_audio_tree(self):
        self.cfg["sfx"]["coin"] = "res://assets/audio/sfx/../sfx/sfx_coin.wav"
        self.cfg["ambience"]["birds"]["path"] = "res://assets/audio/ambience/missing.ogg"
        self.cfg["tracks"]["road"]["path"] = "res://assets/audio/ambience/water.ogg"
        self.assert_fields("coin.path", "birds.path", "road.path")

    def test_invalid_levels_and_number_types(self):
        self.cfg.update(duck_db=5, fade_seconds=0, typing_interval=float("nan"))
        self.cfg["levels"].update(effects=True, music=101)
        self.cfg["tracks"]["town"]["gain_db"] = float("-inf")
        self.assert_fields("duck_db", "fade_seconds", "typing_interval", "levels.effects", "levels.music", "town.gain_db")

    def test_tracks_have_a_distinct_recording_and_a_route(self):
        self.assertEqual(audio.check(self.data, ROOT), [])
        tracks = self.cfg["tracks"]
        tracks["market"]["path"] = tracks["loaves"]["path"]
        tracks["orphan"] = dict(tracks["copper"])
        tracks["orphan_stem"] = dict(tracks["charge"])
        self.cfg["ambience"]["unused"] = dict(self.cfg["ambience"]["water"])
        self.assert_fields("tracks.market.path", "tracks.orphan.route", "tracks.orphan_stem.route",
                           "ambience.unused.route")

    def test_audio_fields_and_cue_shapes(self):
        self.cfg["tracks"]["town"]["down_beat"] = 1
        self.cfg["ambience"]["birds"]["bpm"] = 140
        self.cfg["zones"]["town"]["step"] = "step_stone"
        self.cfg["sfx"]["cursor"] = []
        self.assert_fields("tracks.town", "ambience.birds", "zones.town", "sfx.cursor.path")

    def test_unknown_references(self):
        self.cfg["story"]["bad_dialogue"] = "town"
        self.cfg["encounters"]["windmill_guardian"] = "absent"
        self.cfg["weapons"]["unknown"] = "bow"
        self.cfg["skills"]["skill_pan_flip"] = {}
        self.cfg["sfx"].pop("confirm")
        self.cfg["sfx"].pop("seal_resonance")
        self.assert_fields("story.bad_dialogue", "encounters.windmill_guardian", "weapons.unknown",
                           "skills.skill_pan_flip", "sfx.confirm", "dialogues.dlg_borrow_seal")

    def test_malformed_zone_and_table(self):
        self.cfg["zones"]["town"] = []
        self.assert_fields("zones.town")
        self.cfg["tracks"] = None
        self.assert_fields("tracks")
