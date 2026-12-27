"""Validate one editor draft and patch its regional document without reformatting other records."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import tempfile

import validate_project as validator
from validation import tables

EDITABLE = {"ground_grid", "wall_grid", "overhead_grid", "collision_rects", "decorations",
            "npcs", "interactables", "encounters", "portals", "spawn_points", "player_spawn"}


def _same(left, right):
    """Godot may serialize a whole float as an integer. A boolean is never a number."""
    if isinstance(left, dict) and isinstance(right, dict):
        return left.keys() == right.keys() and all(_same(value, right[key]) for key, value in left.items())
    if isinstance(left, list) and isinstance(right, list):
        return len(left) == len(right) and all(_same(a, b) for a, b in zip(left, right))
    return isinstance(left, bool) == isinstance(right, bool) and left == right


def patch_json(source: str, document: dict) -> str:
    """Walk the original tokens. Only replace changed leaves or resized collections."""
    decoder = json.JSONDecoder()
    edits = []

    def skip(i):
        return re.compile(r'[\s,:]*').match(source, i).end()

    def visit(start, value, depth):
        old, end = decoder.raw_decode(source, start)
        if _same(old, value):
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
    if not _same(json.loads(source), document):
        raise ValueError("导出复核失败")
    return source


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
    if any(k not in base or k not in room or not _same(base[k], room[k])
           for k in (base.keys() | room.keys()) - EDITABLE):
        raise ValueError("草稿包含布局以外的修改")
    document["rooms"][key] = room
    result = patch_json(source.decode("utf-8"), document).encode("utf-8")
    data["rooms"]["rooms"][key] = json.loads(result)["rooms"][key]
    validator.ERRORS.clear()
    validator.check_loaded_data(data)
    if validator.ERRORS:
        raise ValueError("\n".join(validator.ERRORS))
    return path, source, result


def _write(stream, result):
    if stream.write(result) != len(result):
        raise OSError("地域文件写入不完整")
    stream.flush()
    os.fsync(stream.fileno())


def save(path, source, result):
    def verify():
        if path.read_bytes() != source:
            raise ValueError("地域文件已修改，保存取消")

    if source == result:
        verify()
        return
    draft = tempfile.NamedTemporaryFile(dir=path.parent, delete=False)
    temp = Path(draft.name)
    try:
        with draft:
            _write(draft, result)
        temp.chmod(path.stat().st_mode)
        verify()
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)


def export(path, result):
    out = path.open("xb")
    try:
        with out:
            _write(out, result)
    except OSError:
        path.unlink(missing_ok=True)
        raise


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
            export(args.export, result)
        print("逐字节一致" if result == source else "布局校验通过")
    except (ValueError, OSError, KeyError, TypeError, AttributeError, IndexError) as error:
        raise SystemExit(str(error)) from None


if __name__ == "__main__":
    main()
