"""Generate or verify the reviewable contract for the interfaces shared by gameplay systems."""

import argparse
import difflib
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
MODULES = {
    "DataManager": "autoload/data_manager.gd",
    "GameState": "autoload/game_state.gd",
    "EventBus": "autoload/event_bus.gd",
    "TownSchedule": "scripts/core/town_schedule.gd",
    "BattleEngine": "scripts/battle/logic/battle_engine.gd",
    "SaveSystem": "scripts/systems/save_system.gd",
    "SfxPlayer": "scripts/systems/sfx_player.gd",
}
REFERENCE = "docs/api.md"


def signatures(code: str) -> list[str]:
    result = []
    lines = iter(code.splitlines())
    for line in lines:
        if re.match(r"^(?:(?:static )?func|signal) \w+\(", line):
            end = ")" if line.startswith("signal ") else ":"
            while not line.rstrip().endswith(end):
                continuation = next(lines, "").strip()
                if not continuation:
                    break
                join = "" if line.rstrip().endswith("(") or continuation.startswith(")") else " "
                line = line.rstrip() + join + continuation
            line = line.rstrip()
        if re.match(r"^(?:static )?func (?:[a-zA-Z]\w*|_init)\(", line):
            if not line.endswith(":") or " -> " not in line:
                raise ValueError(f"expected a typed public signature: {line}")
            result.append(line[:-1])
        elif line.startswith("signal "):
            result.append(line)
        elif re.match(r"^var [a-zA-Z]", line):
            result.append(line.split("=", 1)[0].rstrip())
    return sorted(result)


def render(root: Path) -> str:
    lines = [
        "# 公共 API 索引", "",
        "[调用边界和返回约定](architecture.md#21-分层依赖规则) · [变更流程](standards.md#31-运行与排错)", "",
        "本页由 `python3 -B tools/validation/api.py --write` 生成。先检查调用方与兼容性，再更新并审查差异。"
        "下列公开字段供外部读取，游戏状态通过 GameState 方法修改。", "",
    ]
    for name, path in MODULES.items():
        try:
            api = signatures((root / path).read_text(encoding="utf8"))
        except (OSError, ValueError) as exc:
            raise ValueError(f"{path}: {exc}") from exc
        if not api:
            raise ValueError(f"{path}: no public interface found")
        lines.extend([f"## [{name}](../{path})", "", "```gdscript", *api, "```", ""])
    return "\n".join(lines)


def check(root: Path) -> list[str]:
    try:
        expected = render(root)
        current = (root / REFERENCE).read_text(encoding="utf8")
    except (OSError, ValueError) as exc:
        return [f"[API] {exc}"]
    if current == expected:
        return []
    diff = difflib.unified_diff(current.splitlines(), expected.splitlines(), REFERENCE, "source", n=1)
    return ["[API] Check callers and compatibility before regenerating docs/api.md\n" + "\n".join(diff)]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="Regenerate docs/api.md after reviewing the change")
    if parser.parse_args().write:
        (ROOT / REFERENCE).write_text(render(ROOT), encoding="utf8")
    else:
        issues = check(ROOT)
        if issues:
            raise SystemExit("\n".join(issues))
