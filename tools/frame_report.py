"""Summarize draw-to-draw measurements from frame_reel.tscn, in microseconds."""

import argparse
from collections import Counter, defaultdict
from dataclasses import dataclass
import json
import math
from pathlib import Path
import re


@dataclass(frozen=True)
class Summary:
    frames: int
    seconds: float
    fps: float
    low: float
    p99: float
    slow: int
    peak: float

    def __str__(self) -> str:
        return (f"{self.frames:6d} {self.seconds:7.2f} {self.fps:7.1f} {self.low:7.1f}"
                f" {self.p99:8.2f} {self.slow:6d} {self.peak:8.2f}")


def summarize(samples: list[int]) -> Summary:
    if not samples or any(type(t) is not int or t <= 0 for t in samples):
        raise ValueError("Expected positive frame intervals in microseconds")
    times = sorted(samples)
    count = len(times)
    seconds = sum(times) / 1_000_000
    worst = math.ceil(count / 100)
    low = 1_000_000 * worst / sum(times[-worst:])
    p99 = times[math.ceil(count * .99) - 1]
    slow = sum(t * 60 > 1_000_000 for t in times)
    return Summary(count, seconds, count / seconds, low, p99 / 1000, slow, times[-1] / 1000)


def load_report(text: str) -> tuple[dict, list[dict]]:
    if re.search("script error|parse error|unicode parsing error|test fail|error:|warning:", text, re.I):
        raise ValueError("Engine errors or warnings in frame log")
    lines = text.splitlines()
    headers = [json.loads(line[6:]) for line in lines if line.startswith("BENCH ")]
    if len(headers) != 1 or lines.count("Replay released") != 1:
        raise ValueError("Expected exactly one completed replay")
    records = [json.loads(line[7:]) for line in lines if line.startswith("FRAMES ")]
    required = {"load0": 5, "load1": 5, "run": 1, "journal": 1}
    if not headers[0]["quick"]:
        required.update(room=headers[0]["rooms"], night=4, interface=15, stress=6, warm0=3, warm1=3,
                        battle=9, dialogue=1)
    if Counter(row["group"] for row in records) != required:
        raise ValueError("Missing or duplicated sets of measurement windows")
    seen = set()
    expected = []
    for row in records:
        group, name = row["group"], row["name"]
        key = f"{group}/{name}"
        if key in seen or any(len(row[field]) != row["frames"] for field in ("us", "process", "render")):
            raise ValueError(f"Duplicated segment or draw count mismatch in {key}")
        seen.add(key)
        duration = summarize(row["us"]).seconds
        if not group.startswith("load") and duration < {"journal": 6, "run": 16, "dialogue": 6}.get(group, 4):
            raise ValueError(f"Truncated interval in {key}")
        expected.append(f'DONE {key} {row["frames"]} {sum(row["us"])}')
        if group.startswith("load") and (row["frames"] != 14 or len(row["actions"]) != 1):
            raise ValueError(f"Incomplete room load in {key}")
        if any(not 0 <= action["frame"] < row["frames"] for action in row["actions"]):
            raise ValueError(f"Action outside the window in {key}")
        if group == "run" and len(row["actions"]) < 11:
            raise ValueError("Inadequate east gate traversal")
        if group == "journal" and len(row["actions"]) != 24:
            raise ValueError("Incomplete journal cycle")
    if expected != [line for line in lines if line.startswith("DONE ")]:
        raise ValueError("Missing or inconsistent measurement windows")
    return headers[0], records


def slowest_second(times: list[int]) -> int:
    interval = start = 0
    slowest = len(times)
    for end, duration in enumerate(times):
        interval += duration
        while interval >= 1_000_000:
            slowest = min(slowest, end - start + int(interval == 1_000_000))
            interval -= times[start]
            start += 1
    return slowest


def report(text: str, detail: bool) -> None:
    environment, rows = load_report(text)
    print(json.dumps(environment, ensure_ascii=False))
    groups = defaultdict(list)
    all_frames = []
    minima = []
    print("Window                            Frames Seconds     FPS  1% Low   P99 ms    Late   Max ms")
    for row in rows:
        group, samples = row["group"], row["us"]
        groups[group].extend(samples)
        if not group.startswith("load"):
            all_frames.extend(samples)
            minima.append((slowest_second(samples), row["name"]))
        if detail or group.startswith("load"):
            key = group + "/" + row["name"]
            note = f'  load_room {row["actions"][0]["us"] / 1000:.2f} ms' if group.startswith("load") else ""
            print(f"{key:33s} {summarize(samples)}{note}")
        if detail and group == "journal":
            for marker in row["actions"]:
                index = marker["frame"]
                print(f'  {marker["action"]:8s} call {marker["us"]/1000:6.2f} ms   frame {samples[index]/1000:6.2f} ms')
    groups["total excluding direct loads"] = all_frames
    for key, samples in groups.items():
        print(f"{key:33s} {summarize(samples)}")
    count, name = min(minima)
    print(f"Fewest draws in a continuous second: {count} ({name}). Late = frame time > 1/60 s.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--detail", action="store_true")
    args = parser.parse_args()
    try:
        report(args.log.read_text(encoding="utf-8"), args.detail)
    except (KeyError, ValueError, TypeError, IndexError, OSError) as err:
        parser.error(str(err))
