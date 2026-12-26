"""Export the art cues only. The sixteen skill books are read-only inputs."""
import json
import re
from argparse import ArgumentParser
from pathlib import Path

DOCS = Path(__file__).resolve().parents[3] / "docs"
OUTPUT = DOCS / "windbell/skill_art.md"


def ending(cell):
    name, _, detail = cell.removeprefix("**").partition("**")
    cue = detail.rpartition("。")[2].strip()
    if not name or "。" not in detail or not cue:
        raise ValueError(cell)
    return f"{name} · {cue}"


def book(person):
    number = person["编号"]
    path = DOCS.parent / person["分册"]
    text = path.read_text(encoding="utf8")
    name = text.splitlines()[0].split(" · ")[0].removeprefix("# ")
    trait = re.search(r"特性「([^」]+)」", text)[1]
    active, passive = [], []
    levels = ["一", "二", "三", "四", "五甲", "五乙"]
    for line in text.splitlines():
        if line.startswith("### "):
            active.append([line[4:].split(" · ")[0]])
        if not line.startswith("| "):
            continue
        cells = [x.strip() for x in line.strip("|").split("|")]
        if cells[0].startswith("**"):
            label, _, icon, left, right = cells
            passive.append([label.strip("*"), icon, ending(left), ending(right)])
        elif cells[0].split(" · ")[0] in levels:
            rank, _, cue = cells
            row = active[-1]
            if not cue or rank.split(" · ")[0] != levels[len(row) - 1]:
                raise ValueError(f"{path}: {line}")
            row.append(cue if len(row) < 5 else rank.split(" · ")[1].strip("*") + " · " + cue)
    if len(active) != 6 or len(passive) != 4 or any(len(r) != 7 for r in active):
        raise ValueError(f"Incomplete cues in {path}")
    if any(r[-2].split(" · ")[-1] == r[-1].split(" · ")[-1] for r in active + passive):
        raise ValueError(f"Indistinguishable endings in {path}")
    return [
        f"## {number} {name} · [{trait}](../skills/{path.name})", "",
        "| 主动 | 一 · 起手与方向 | 二 · 接触 | 三 · 生效 | 四 · 轨迹 | 五甲 · 收招 | 五乙 · 收招 |",
        "|---|---|---|---|---|---|---|",
        *["| " + " | ".join(row) + " |" for row in active], "",
        "| 被动 | 触发图案 | 五甲 · 收尾 | 五乙 · 收尾 |", "|---|---|---|---|",
        *["| " + " | ".join(row) + " |" for row in passive], "",
    ]


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    people = json.loads((DOCS / "windbell/party_prompts.json").read_text(encoding="utf8"))["成员"]
    count = len(people)
    lines = [
        "# 伙伴技能美术分镜清单", "",
        f"由 `tools/art/windbell/skill_art.py` 读取 {count} 份技能分册生成。每节标题链接到原分册。这里只登记表现需求，实际制作进度见[美术审查](party_art_review.md)。", "",
        "每人前五招为常规招式，第六招为绝技。五阶两列为二选一的触发收尾。被动前四阶沿同一图案加外缘刻度。条件、结算与例外以[成长规则](../skill_growth.md)和分册为准。", "",
    ]
    for person in people:
        lines.extend(book(person))
    result = "\n".join(lines)
    if args.check:
        if result != OUTPUT.read_text(encoding="utf8"):
            raise SystemExit("Stale art cues. Run python3 -B tools/art/windbell/skill_art.py")
    else:
        OUTPUT.write_text(result, encoding="utf8")
    print(f"{count} traits, {count * 6} active skills, {count * 4} passives, {count * 20} rank V endings")


if __name__ == "__main__":
    main()
