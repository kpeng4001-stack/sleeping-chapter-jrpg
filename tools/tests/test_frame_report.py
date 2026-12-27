"""Frame metrics require completed, unique, draw-counted samples."""

from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from frame_report import load_report, report, slowest_second, summarize


class FrameReportTests(unittest.TestCase):
    def test_tail_is_mean_of_slowest_percent(self):
        samples = [10000] * 198 + [20000, 40000]
        result = summarize(samples)
        self.assertEqual(result.frames, 200)
        self.assertAlmostEqual(result.seconds, 2.04)
        self.assertAlmostEqual(result.fps, 200 / 2.04)
        self.assertAlmostEqual(result.low, 1000 / 30)
        self.assertEqual((result.slow, result.p99, result.peak), (2, 10, 40))
        self.assertEqual(summarize([16666, 16667]).slow, 1)

    def test_time_windows_and_bad_samples(self):
        self.assertEqual(slowest_second([100000] * 10), 10)
        self.assertEqual(slowest_second([100000] * 10 + [500001] + [100000] * 10), 5)
        self.assertEqual(slowest_second([1000001, 200000]), 0)
        for samples in ([], [-1], [0], [False], [1.0]):
            with self.assertRaises(ValueError):
                summarize(samples)

    def fixture(self):
        lines = ['BENCH {"quick":true}']
        for group, count in (("load0", 5), ("load1", 5), ("journal", 1), ("run", 1)):
            for i in range(count):
                n = 14 if group.startswith("load") else 32
                actions = [{"frame": j, "action": "move", "us": 100}
                           for j in range({"journal": 24, "run": 11}.get(group, 1))]
                row = {"group": group, "name": str(i), "frames": n, "us": [500000] * n,
                       "process": [2000] * n, "render": [3000] * n, "actions": actions}
                lines.append(f"DONE {group}/{i} {n} {sum(row['us'])}")
                lines.append("FRAMES " + json.dumps(row))
        return "\n".join(lines + ["Replay released"])

    def test_quick_replay_with_report(self):
        text = self.fixture()
        self.assertEqual(len(load_report(text)[1]), 12)
        stream = io.StringIO()
        with redirect_stdout(stream):
            report(text, True)
        self.assertIn("total excluding direct loads", stream.getvalue())
        self.assertIn("load_room 0.10 ms", stream.getvalue())

    def test_partial_or_invalid_replay(self):
        text = self.fixture()
        for broken in (text + "\nWARNING: leak", text + "\nUnicode parsing error, sample",
                       text.replace("Replay released", ""), text + "\n" + text,
                       text.replace("load0", "load1"), text.replace('"frames": 14', '"frames": 13'),
                       text.replace("DONE load0/2", "DONE load0/3"), text.replace('"frame": 2,', '"frame": 55,'),
                       text.replace("500000", "2000"), text.replace('"name": "2"', '"name": "3"')):
            with self.assertRaises(ValueError):
                load_report(broken)
