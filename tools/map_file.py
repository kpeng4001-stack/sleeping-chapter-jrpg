"""Validate one editor draft and patch its regional document without reformatting other records."""

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import tempfile

import validate_project as validator
from validation import tables

EDITABLE = {"ground_grid", "wall_grid", "overhead_grid", "collision_rects", "decorations",
            "npcs", "interactables", "encounters", "portals", "spawn_points", "player_spawn"}


def patch_json(source: str, document: dict) -> str:
    """Walk the original tokens. Only replace changed leaves or resized collections."""
    decoder = json.JSONDecoder()
    edits = []

    def skip(i):
        return re.compile(r'[\s,:]*').match(source, i).end()

    def visit(start, value, depth):
        old, end = decoder.raw_decode(source, start)
        if old == value:
            return end
        if isinstance(old, dict) and isinstance(value, dict) and old.keys() <= value.keys():
            cursor = start + 1
            for name in old:
                _, cursor = decoder.raw_decode(source, skip(cursor))
                cursor = visit(skip(cursor), value[name], depth + 1)
            for i, name in enumerate(value):
                if name not in old:
                    text = (',' if old or i else '') + '\n' + '  ' * (depth + 1)
                    text += json.dumps(name) + ': ' + json.dumps(value[name], ensure_ascii=False)
                    edits.append((cursor, cursor, text))
            return end
        if isinstance(old, list) and isinstance(value, list) and len(old) == len(value):
            cursor = start + 1
            for item in value:
                cursor = visit(skip(cursor), item, depth + 1)
            return end
        text = json.dumps(value, indent=2, ensure_ascii=False, allow_nan=False)
        edits.append((start, end, text.replace('\n', '\n' + '  ' * depth)))
        return end

    visit(skip(0), document, 0)
    for start, end, text in reversed(edits):
        source = source[:start] + text + source[end:]
    if json.loads(source) != document:
        raise ValueError("导出复核失败")
    return source


def check_layout(room):
    def coordinates(values, size):
        return (isinstance(values, list) and len(values) == size
                and all(type(n) in (int, float) and math.isfinite(n) for n in values))

    width = room["width_tiles"] * room["tile_size"]
    height = room["height_tiles"] * room["tile_size"]
    if room["spawn_points"].get("default") != room["player_spawn"]:
        raise ValueError("player_spawn 与 default 出生点不一致")
    for rect in room.get("collision_rects", []):
        if (not coordinates(rect, 4) or min(rect[:2]) < 0 or min(rect[2:]) <= 0
                or rect[0] + rect[2] > width or rect[1] + rect[3] > height):
            raise ValueError(f"碰撞框越界或无效 {rect}")
    for group in ("npcs", "interactables", "encounters", "portals"):
        seen = set()
        for item in room.get(group, []):
            key = item.get("npc_id" if group == "npcs" else "id")
            pos = item.get("pos")
            if not key or key in seen:
                raise ValueError(f"{group} ID 缺失或重复 {key}")
            seen.add(key)
            if not coordinates(pos, 2) or not 0 <= pos[0] < width or not 0 <= pos[1] < height:
                raise ValueError(f"{group}/{key} 坐标越界 {pos}")
            if group == "portals" and (not coordinates(item.get("size"), 2) or min(item["size"]) <= 0):
                raise ValueError(f"传送门尺寸无效 {key}")


def prepare(room, revision, root=validator.ROOT):
    region = tables.region_dirs(root)[room["region"]]
    path = root / region / "rooms.json"
    source = path.read_bytes()
    if hashlib.sha256(source).hexdigest() != revision:
        raise ValueError("地域文件已在外部修改，请重新打开编辑器")
    data = tables.load_tables(root)
    document = tables.read_json(path)
    key = room["id"]
    base = document["rooms"][key]
    if any(base.get(k) != room.get(k) for k in (base.keys() | room.keys()) - EDITABLE):
        raise ValueError("草稿包含布局以外的修改")
    check_layout(room)
    document["rooms"][key] = room
    result = patch_json(source.decode("utf-8"), document).encode("utf-8")
    data["rooms"]["rooms"][key] = json.loads(result)["rooms"][key]
    validator.ERRORS.clear()
    validator.check_loaded_data(data)
    if validator.ERRORS:
        raise ValueError("\n".join(validator.ERRORS))
    return path, source, result


def save(path, source, result):
    if source == result:
        return
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as draft:
        temp = Path(draft.name)
        try:
            draft.write(result)
            draft.flush()
            os.fsync(draft.fileno())
            temp.chmod(path.stat().st_mode)
            if path.read_bytes() != source:
                raise ValueError("地域文件已修改，保存取消")
            os.replace(temp, path)
        finally:
            temp.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("draft", type=Path)
    parser.add_argument("revision")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--export", type=Path)
    mode.add_argument("--save", action="store_true")
    args = parser.parse_args()
    try:
        path, source, result = prepare(tables.read_json(args.draft), args.revision)
        if args.save:
            save(path, source, result)
        elif args.export:
            with args.export.open("xb") as stream:
                stream.write(result)
        print("逐字节一致" if result == source else "布局校验通过")
    except (ValueError, OSError, KeyError, TypeError, AttributeError, IndexError) as error:
        raise SystemExit(str(error)) from None


if __name__ == "__main__":
    main()
