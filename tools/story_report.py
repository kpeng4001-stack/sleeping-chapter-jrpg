"""Audit dialogue cadence, speaker voice separation, and narrative habits."""

from collections import defaultdict
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT / "tools") not in sys.path:
    sys.path.insert(0, str(ROOT / "tools"))

from validation import tables

NOTE_PATTERN = re.compile(r"纸条|便条|写着|小字|留着一行|字条|纸片")
TEXT_TABLES = ("dialogues", "interactables", "skits", "journey")


def _walk_lines(node, out):
    if isinstance(node, dict):
        text = node.get("text")
        speaker = node.get("speaker")
        if isinstance(text, str) and isinstance(speaker, str):
            out.append((speaker, text.strip()))
        for value in node.values():
            _walk_lines(value, out)
    elif isinstance(node, list):
        for item in node:
            _walk_lines(item, out)


def analyze(data: dict) -> dict:
    all_lines: list[tuple[str, str]] = []
    for name in TEXT_TABLES:
        _walk_lines(data[name], all_lines)

    by_speaker: dict[str, list[str]] = defaultdict(list)
    narr_lines: list[str] = []
    char_lines: list[str] = []
    for speaker, text in all_lines:
        by_speaker[speaker].append(text)
        if speaker == "旁白":
            narr_lines.append(text)
        else:
            char_lines.append(text)

    def summarize(items: list[str]) -> dict:
        total = len(items)
        if not total:
            return {"count": 0, "avg_len": 0.0, "short10": 0, "short15": 0, "short15_ratio": 0.0}
        lengths = [len(item) for item in items]
        short10 = sum(length <= 10 for length in lengths)
        short15 = sum(length <= 15 for length in lengths)
        return {
            "count": total,
            "avg_len": round(sum(lengths) / total, 1),
            "short10": short10,
            "short15": short15,
            "short15_ratio": round(short15 / total, 3),
        }

    note_hits = sum(bool(NOTE_PATTERN.search(text)) for text in narr_lines)
    skit_lengths = sorted(len(skit["lines"]) for skit in data["skits"]["skits"].values())
    book_pages = {
        bid: {
            "pages": len(book["pages"]),
            "avg_body_len": round(sum(len(p["body"]) for p in book["pages"]) / max(1, len(book["pages"])), 1),
        }
        for bid, book in data["books"]["books"].items()
    }
    return {
        "characters": summarize(char_lines),
        "narration": {
            **summarize(narr_lines),
            "note_hits": note_hits,
            "note_ratio": round(note_hits / max(1, len(narr_lines)), 3),
        },
        "speakers": {name: summarize(items) for name, items in by_speaker.items()},
        "skit_lengths": skit_lengths,
        "book_pages": book_pages,
    }


def format_report(report: dict) -> str:
    chars = report["characters"]
    narr = report["narration"]
    lines = [
        "=== 风信旅团 · 文本风格体检报告 ===",
        f"角色对白：{chars['count']} 句，均长 {chars['avg_len']} 字，"
        f"<=10 字 {chars['short10']} 句，<=15 字 {chars['short15']} 句 ({chars['short15_ratio'] * 100:.1f}%)",
        f"旁白描述：{narr['count']} 句，均长 {narr['avg_len']} 字，"
        f"纸条/便条/小字类 {narr['note_hits']} 句 ({narr['note_ratio'] * 100:.1f}%)",
        f"营火剧场句数分布：{report['skit_lengths']}",
        "主要角色声口统计：",
    ]
    ranked = sorted(report["speakers"].items(), key=lambda kv: -kv[1]["count"])[:10]
    for speaker, stats in ranked:
        lines.append(
            f"  {speaker:<6} {stats['count']:3d} 句 | 均长 {stats['avg_len']:4.1f} | "
            f"<=15 字 {stats['short15']:2d} ({stats['short15_ratio'] * 100:4.1f}%)"
        )
    lines.append("藏书页数与单页均长：")
    for bid, info in report["book_pages"].items():
        lines.append(f"  {bid:<24} {info['pages']} 页 | 正文均长 {info['avg_body_len']} 字")
    return "\n".join(lines)


def main() -> None:
    data = tables.load_tables(ROOT)
    print(format_report(analyze(data)))


if __name__ == "__main__":
    main()
