"""Reject bad audio routes before the player reaches the affected room."""

from pathlib import Path
import sys
import unittest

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

    def test_new_room_requires_zone_but_encounter_can_use_default(self):
        self.data["encounters"]["encounters"]["another"] = {}
        self.assertEqual(audio.check(self.data, ROOT), [])
        self.data["rooms"]["rooms"]["room_new"] = {}
        self.cfg["rooms"]["room_wheat_town"] = "typo"
        self.cfg["zones"]["town"].update(steps=[], music="unknown", ambience=[])
        self.assert_fields("rooms.room_new", "rooms.room_wheat_town", "town.steps", "town.music", "town.ambience")

    def test_line_cues_need_a_unique_anchor_and_safe_gain(self):
        lines = self.data["dialogues"]["dialogues"]["dlg_prologue_wakeup"]["lines"]
        lines[0].update(sfx_at="不在原文", sfx_db=1)
        lines[1] = {"text": "只有音量", "sfx_db": -3}
        lines[2].update(sfx="impact", sfx_at="声", text="钟声与风声")
        lines[3].update(sfx="impact", sfx_at="color", text="[color=blue]蓝色[/color]")
        self.assert_fields("lines[0].sfx_at", "lines[0].sfx_db", "lines[1].sfx_db", "lines[2].sfx_at", "lines[3].sfx_at")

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
        self.cfg.update(duck_db=5, fade_seconds=0, step_distance=float("nan"))
        self.cfg["levels"].update(effects=True, music=101)
        self.cfg["tracks"]["town"]["gain_db"] = float("-inf")
        self.assert_fields("duck_db", "fade_seconds", "step_distance", "levels.effects", "levels.music", "town.gain_db")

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
