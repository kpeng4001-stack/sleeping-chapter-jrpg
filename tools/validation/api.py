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
    "CommissionBoard": "scripts/core/commission_board.gd",
    "FieldStride": "scripts/core/field_stride.gd",
    "HeroGrowth": "scripts/core/hero_growth.gd",
    "InputPrompts": "scripts/core/input_prompts.gd",
    "InteractionRules": "scripts/core/interaction_rules.gd",
    "LessonBook": "scripts/core/lesson_book.gd",
    "MorningRoute": "scripts/core/morning_route.gd",
    "QuestLog": "scripts/core/quest_log.gd",
    "Reforge": "scripts/core/reforge.gd",
    "RegionTables": "scripts/core/region_tables.gd",
    "SaveRecord": "scripts/core/save_record.gd",
    "TownSchedule": "scripts/core/town_schedule.gd",
    "MapGeometry": "scripts/world/map_geometry.gd",
    "WorldMap": "scripts/world/world_map.gd",
    "BattleEngine": "scripts/battle/logic/battle_engine.gd",
    "SaveSystem": "scripts/systems/save_system.gd",
    "PreferenceFile": "scripts/systems/preference_file.gd",
    "TravelPreferences": "scripts/systems/travel_preferences.gd",
    "AudioLayer": "scripts/systems/audio_layer.gd",
    "MusicDirector": "scripts/systems/music_director.gd",
    "SfxPlayer": "scripts/systems/sfx_player.gd",
}
REFERENCE = "docs/api.md"


def signatures(code: str) -> list[str]:
    result = []
    names = set()
    lines = iter(code.splitlines())
    for line in lines:
        declaration = re.match(r"^(?:@onready\s+)?(?:static\s+)?(func|signal|var)\s+(\w+)", line)
        if not declaration:
            continue
        kind, name = declaration.groups()
        if name.startswith("_") and name != "_init":
            continue
        if name in names:
            raise ValueError(f"duplicate public declaration: {name}")
        names.add(name)
        if kind == "var":
            if not re.match(r"^(?:@onready )?(?:static )?var \w+:\s*[A-Za-z_]", line):
                raise ValueError(f"expected a typed public field: {line}")
            result.append(line.split("=", 1)[0].rstrip())
            continue
        if re.match(r"^(?:(?:static )?func|signal) \w+\(", line):
            end = ")" if line.startswith("signal ") else ":"
            while not line.rstrip().endswith(end):
                continuation = next(lines, "").strip()
                if not continuation:
                    break
                join = "" if line.rstrip().endswith("(") or continuation.startswith(")") else " "
                line = line.rstrip() + join + continuation
            line = line.rstrip()
        params = re.match(r"^(?:static )?(?:func|signal) \w+\((.*)\)", line)
        if params:
            body = re.sub(r'"(?:\\.|[^"\\])*"|\[[^\]]*\]|\{[^}]*\}|\([^()]*\)', "", params[1])
            if any(not re.match(r"^\w+:\s*[A-Za-z_]", arg.strip()) for arg in body.split(",") if arg.strip()):
                raise ValueError(f"expected typed public parameters: {line}")
        if kind == "func":
            if not params:
                raise ValueError(f"unsupported public declaration: {line}")
            if not re.search(r"\) -> [A-Za-z_]\w*(?:\.\w+|\[.+\])?:$", line):
                raise ValueError(f"expected a typed public signature: {line}")
            result.append(line[:-1])
        else:
            result.append(line)
    return sorted(result)


def render(root: Path) -> str:
    for script in sorted((root / "scripts/core").rglob("*.gd")):
        path = script.relative_to(root).as_posix()
        if path not in MODULES.values():
            try:
                public = signatures(script.read_text(encoding="utf8"))
            except (OSError, ValueError) as exc:
                raise ValueError(f"{path}: {exc}") from exc
            if public:
                raise ValueError(f"{path}: register this shared interface in api.MODULES")
    lines = [
        "# 公共 API 索引", "",
        "[调用边界和返回约定](architecture.md#21-分层依赖规则) · [变更流程](standards.md#31-运行与排错)", "",
        "本页由 `python3 -B tools/validation/api.py --write` 生成。先检查调用方与兼容性，再更新并审查差异。"
        "签名覆盖下列模块的顶层公开字段、方法、构造函数和信号。枚举和常量见 [GameConstants](../scripts/core/constants.gd)。", "",
        "## 调用前检查", "",
        "- 公开字段供外部读取。按 ID 查询单条配置时，先检查返回的字典是否为空。查询结果可修改，原表只读。",
        "- 游戏状态通过 GameState 方法修改。预览用 `GameState.get_interactable_summary` 或 `GameState.shop_quote`。"
        "`GameState.resolve_path_action` 成功即登记使用并扣除所需物品，对话结束后才结算奖励。",
        "- `GameState.begin_battle` 可能返回 `null`。只有 `GameState.finish_battle` 返回 `true` 才表示本次结算有效。",
        "- `SaveSystem.read_slot` 先检查 `status`，`SaveSystem.write_slot` 检查返回的 `Error`。"
        "旧档与异常路径见[存档回归](../tests/integration/test_saves.gd)。",
        "- 业务代码直接引用单例的公开成员。跨层通知使用 [EventBus 信号表](architecture.md#31-eventbusautoloadevent_busgd全量信号清单)。", "",
    ]
    for name, path in MODULES.items():
        try:
            source = (root / path).read_text(encoding="utf8")
            if not path.startswith("autoload/") and not re.search(rf"^class_name {name}\b", source, re.M):
                raise ValueError(f"expected class_name {name}")
            api = signatures(source)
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
