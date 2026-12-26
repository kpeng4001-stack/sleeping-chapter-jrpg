#!/usr/bin/env python3
"""Static validator enforcing docs/standards.md and zero-hardcode contracts."""

import json
import pathlib
import re
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ERRORS: list[str] = []

VALID_MOODS = {"neutral", "happy", "sweat", "surprise", "angry", "embarrassed"}
VALID_ACTIONS = {
    "add_item",
    "add_gold",
    "unlock_book",
    "unlock_codex",
    "unlock_skit",
    "add_map_progress",
    "set_flag",
    "toast",
}


def strip_strings(line: str) -> str:
    return re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', '""', line)


def check_gd_files() -> None:
    gd_dirs = [ROOT / "autoload", ROOT / "scripts", ROOT / "tests"]
    for d in gd_dirs:
        if not d.exists():
            continue
        for gd in sorted(d.rglob("*.gd")):
            rel = gd.relative_to(ROOT)
            text = gd.read_text(encoding="utf-8")
            for idx, line in enumerate(text.splitlines(), 1):
                cleaned = strip_strings(line)
                if "#" in cleaned:
                    ERRORS.append(f"[NoComments] {rel}:{idx} contains forbidden comment")
                if line.endswith(" ") or line.endswith("\t"):
                    ERRORS.append(f"[Lint] {rel}:{idx} trailing whitespace")
                if line and line[0] == " ":
                    ERRORS.append(f"[Lint] {rel}:{idx} leading spaces instead of tabs")
                if "get_parent().get_parent()" in cleaned:
                    ERRORS.append(f"[AntiAvalanche] {rel}:{idx} chained get_parent().get_parent() forbidden")
                if re.search(r"(/home/|/Users/|[A-Za-z]:\\\\)", line):
                    ERRORS.append(f"[NoHardcode] {rel}:{idx} absolute host path forbidden")
                if str(rel) != "autoload/game_state.gd":
                    if re.search(r"GameState\.(inventory|flags|inspect_counts|path_action_used|region_progress)\s*\[[^\]]+\]\s*=", cleaned):
                        ERRORS.append(f"[AntiAvalanche] {rel}:{idx} direct mutation of GameState dict forbidden")
                    if re.search(r"GameState\.(unlocked_books|unlocked_codex|unlocked_skits|watched_skits|party_ids)\.(append|clear|erase)\b", cleaned):
                        ERRORS.append(f"[AntiAvalanche] {rel}:{idx} direct mutation of GameState array forbidden")
            for banned in ("Image.create", "ImageTexture.create_from_image", "StyleBoxFlat.new", "SystemFont.new"):
                if banned in text:
                    ERRORS.append(f"[NoHardcode] {rel} contains banned runtime builder '{banned}'")


def check_json_data() -> None:
    required_files = [
        "characters",
        "path_actions",
        "npcs",
        "rooms",
        "interactables",
        "dialogues",
        "books",
        "skits",
        "codex",
        "items",
        "skills",
        "enemies",
    ]
    data: dict[str, dict] = {}
    for name in required_files:
        p = ROOT / "data" / f"{name}.json"
        if not p.exists():
            ERRORS.append(f"[Data] Missing data/{name}.json")
            return
        try:
            data[name] = json.loads(p.read_text(encoding="utf-8"))
        except Exception as exc:
            ERRORS.append(f"[Data] Invalid JSON in data/{name}.json: {exc}")
            return

    characters = data["characters"]["characters"]
    path_actions = data["path_actions"]["path_actions"]
    npcs = data["npcs"]["npcs"]
    rooms = data["rooms"]["rooms"]
    interactables = data["interactables"]["interactables"]
    dialogues = data["dialogues"]["dialogues"]
    books = data["books"]["books"]
    skits = data["skits"]["skits"]
    codex = data["codex"]["entries"]
    items = data["items"]["items"]
    skills = data["skills"]["skills"]
    enemies = data["enemies"]["enemies"]

    def check_res_path(path_str: str, ctx: str) -> None:
        if path_str and path_str.startswith("res://"):
            target = ROOT / path_str.replace("res://", "")
            if not target.exists():
                ERRORS.append(f"[Resource] Missing '{path_str}' referenced in {ctx}")

    def check_lines(lines: list, ctx: str) -> None:
        for i, line in enumerate(lines):
            if not str(line.get("text", "")).strip():
                ERRORS.append(f"[Data] Empty dialogue text at {ctx}[{i}]")
            mood = line.get("mood", "neutral")
            if mood not in VALID_MOODS:
                ERRORS.append(f"[Data] Invalid mood '{mood}' at {ctx}[{i}]")

    def check_actions(actions: list, ctx: str) -> None:
        for act in actions or []:
            t = act.get("type", "")
            if t not in VALID_ACTIONS:
                ERRORS.append(f"[Data] Invalid action type '{t}' at {ctx}")
            elif t == "add_item" and act.get("id") not in items:
                ERRORS.append(f"[FK] Unknown item '{act.get('id')}' at {ctx}")
            elif t == "unlock_book" and act.get("id") not in books:
                ERRORS.append(f"[FK] Unknown book '{act.get('id')}' at {ctx}")
            elif t == "unlock_codex" and act.get("id") not in codex:
                ERRORS.append(f"[FK] Unknown codex '{act.get('id')}' at {ctx}")
            elif t == "unlock_skit" and act.get("id") not in skits:
                ERRORS.append(f"[FK] Unknown skit '{act.get('id')}' at {ctx}")

    for cid, ch in characters.items():
        if ch.get("path_action_id") not in path_actions:
            ERRORS.append(f"[FK] Character '{cid}' unknown path_action_id '{ch.get('path_action_id')}'")
        check_res_path(ch.get("sprite_frames", ""), f"character:{cid}")
        check_res_path(ch.get("hd_sprite", ""), f"character:{cid}")
        check_res_path(ch.get("portrait", ""), f"character:{cid}")
        for sid in ch.get("skills", []):
            if sid not in skills:
                ERRORS.append(f"[FK] Character '{cid}' unknown skill '{sid}'")

    for pid, pa in path_actions.items():
        if pa.get("actor_id") not in characters:
            ERRORS.append(f"[FK] PathAction '{pid}' unknown actor_id '{pa.get('actor_id')}'")
        check_lines(pa.get("fallback_lines", []), f"path_action:{pid}")

    for nid, npc in npcs.items():
        check_res_path(npc.get("sprite_frames", ""), f"npc:{nid}")
        check_res_path(npc.get("hd_sprite", ""), f"npc:{nid}")
        check_res_path(npc.get("portrait", ""), f"npc:{nid}")
        if npc.get("interactable_id") not in interactables:
            ERRORS.append(f"[FK] NPC '{nid}' unknown interactable_id '{npc.get('interactable_id')}'")

    spawned_ids: set[str] = set()
    for rid, room in rooms.items():
        check_res_path(room.get("tileset", ""), f"room:{rid}")
        check_res_path(room.get("backdrop_path", ""), f"room:{rid}")
        w = int(room.get("width_tiles", 0))
        h = int(room.get("height_tiles", 0))
        for grid_key in ("ground_grid", "wall_grid", "overhead_grid"):
            grid = room.get(grid_key, [])
            if grid and len(grid) != h:
                ERRORS.append(f"[Room] {rid}.{grid_key} row count {len(grid)} != {h}")
            for r_i, row in enumerate(grid):
                if len(row) != w:
                    ERRORS.append(f"[Room] {rid}.{grid_key}[{r_i}] width {len(row)} != {w}")
        for obj in room.get("interactables", []):
            oid = obj.get("id", "")
            spawned_ids.add(oid)
            check_res_path(obj.get("hd_sprite", ""), f"room:{rid}:interactable:{oid}")
            if oid not in interactables:
                ERRORS.append(f"[FK] Room '{rid}' references unknown interactable '{oid}'")
        for npc_ref in room.get("npcs", []):
            nid = npc_ref.get("npc_id", "")
            if nid not in npcs:
                ERRORS.append(f"[FK] Room '{rid}' references unknown npc '{nid}'")
            else:
                spawned_ids.add(npcs[nid]["interactable_id"])
        for portal in room.get("portals", []):
            check_res_path(portal.get("sprite_path", ""), f"room:{rid}:portal")
            tr = portal.get("target_room", "")
            if tr not in rooms:
                ERRORS.append(f"[FK] Portal in '{rid}' targets unknown room '{tr}'")
        for dec in room.get("decorations", []):
            check_res_path(dec.get("sprite_path", ""), f"room:{rid}:decor")

    for oid, obj in interactables.items():
        if obj.get("room") not in rooms:
            ERRORS.append(f"[FK] Interactable '{oid}' references unknown room '{obj.get('room')}'")
        if oid not in spawned_ids:
            ERRORS.append(f"[Room] Interactable '{oid}' is defined in interactables.json but not placed in rooms.json")
        check_res_path(obj.get("sprite_path", ""), f"interactable:{oid}")
        for idx, entry in enumerate(obj.get("default", [])):
            check_lines(entry.get("lines", []), f"interactable:{oid}:default[{idx}]")
            check_actions(entry.get("actions", []), f"interactable:{oid}:default[{idx}]")
            for c_i, ch in enumerate(entry.get("choices", [])):
                check_lines(ch.get("lines", []), f"interactable:{oid}:choice[{c_i}]")
                check_actions(ch.get("actions", []), f"interactable:{oid}:choice[{c_i}]")
        for pa_id, pa_spec in obj.get("path_actions", {}).items():
            if pa_id not in path_actions:
                ERRORS.append(f"[FK] Interactable '{oid}' unknown path_action '{pa_id}'")
            cost_item = pa_spec.get("cost_item", "")
            if cost_item and cost_item not in items:
                ERRORS.append(f"[FK] Interactable '{oid}' path_action '{pa_id}' unknown cost_item '{cost_item}'")
            check_lines(pa_spec.get("lines", []), f"interactable:{oid}:pa:{pa_id}")
            check_actions(pa_spec.get("actions", []), f"interactable:{oid}:pa:{pa_id}")

    for did, dlg in dialogues.items():
        check_lines(dlg.get("lines", []), f"dialogue:{did}")
        check_actions(dlg.get("actions", []), f"dialogue:{did}")

    for bid, book in books.items():
        pages = book.get("pages", [])
        if not pages:
            ERRORS.append(f"[Data] Book '{bid}' has no pages")
        for p_i, page in enumerate(pages):
            if not str(page.get("body", "")).strip():
                ERRORS.append(f"[Data] Book '{bid}' page {p_i} has empty body")

    for sid, skit in skits.items():
        for pid in skit.get("participants", []):
            if pid not in characters:
                ERRORS.append(f"[FK] Skit '{sid}' unknown participant '{pid}'")
        check_lines(skit.get("lines", []), f"skit:{sid}")

    for eid, en in enemies.items():
        check_res_path(en.get("sprite_path", ""), f"enemy:{eid}")
        cid = en.get("codex_id", "")
        if cid and cid not in codex:
            ERRORS.append(f"[FK] Enemy '{eid}' unknown codex_id '{cid}'")
        for sk in en.get("skills", []):
            if sk not in skills:
                ERRORS.append(f"[FK] Enemy '{eid}' unknown skill '{sk}'")
        for dr in en.get("drops", []):
            if dr.get("id") not in items:
                ERRORS.append(f"[FK] Enemy '{eid}' unknown drop '{dr.get('id')}'")


def check_scenes_and_resources() -> None:
    files = list(ROOT.rglob("*.tscn")) + list(ROOT.rglob("*.tres")) + list(ROOT.rglob("*.gd")) + [ROOT / "project.godot"]
    for p in files:
        if ".godot" in p.parts:
            continue
        txt = p.read_text(encoding="utf-8")
        for m in re.finditer(r'"\*?res://([^"]+)"', txt):
            rel = m.group(1)
            if "%" in rel:
                continue
            if not (ROOT / rel).exists():
                ERRORS.append(f"[ResPath] Missing 'res://{rel}' referenced in {p.relative_to(ROOT)}")

    for tscn in sorted(ROOT.rglob("*.tscn")):
        if ".godot" in tscn.parts:
            continue
        txt = tscn.read_text(encoding="utf-8")
        m = re.search(r"\[gd_scene load_steps=(\d+) format=3\]", txt)
        ext_ids = re.findall(r'\[ext_resource [^\]]*id="([^"]+)"\]', txt)
        sub_ids = re.findall(r'\[sub_resource [^\]]*id="([^"]+)"\]', txt)
        expected = len(ext_ids) + len(sub_ids) + 1
        if m and int(m.group(1)) != expected:
            ERRORS.append(f"[Scene] {tscn.relative_to(ROOT)} load_steps={m.group(1)} != {expected}")
        for ref in re.findall(r'ExtResource\("([^"]+)"\)', txt):
            if ref not in ext_ids:
                ERRORS.append(f"[Scene] {tscn.relative_to(ROOT)} missing ExtResource '{ref}'")
        for ref in re.findall(r'SubResource\("([^"]+)"\)', txt):
            if ref not in sub_ids:
                ERRORS.append(f"[Scene] {tscn.relative_to(ROOT)} missing SubResource '{ref}'")

        nodes: set[str] = set()
        root_script = None
        ext_map = {
            eid: path
            for path, eid in re.findall(r'\[ext_resource [^\]]*path="([^"]+)"[^\]]*id="([^"]+)"\]', txt)
        }
        for block in re.split(r"\n(?=\[)", txt):
            header = block.splitlines()[0] if block.splitlines() else ""
            if header.startswith("[node "):
                nm = re.search(r'name="([^"]+)"', header)
                pm = re.search(r'parent="([^"]+)"', header)
                if pm is None:
                    sm = re.search(r'script = ExtResource\("([^"]+)"\)', block)
                    if sm:
                        root_script = ext_map.get(sm.group(1))
                elif nm is not None:
                    parent = pm.group(1)
                    name = nm.group(1)
                    nodes.add(name if parent == "." else f"{parent}/{name}")
            if "anchor_right = 1.0" in block:
                om = re.search(r"offset_right = ([0-9.]+)", block)
                if om and float(om.group(1)) > 0:
                    ERRORS.append(f"[Scene] {tscn.relative_to(ROOT)} positive offset_right with anchor_right=1.0")

        if root_script and root_script.startswith("res://"):
            gd_path = ROOT / root_script.replace("res://", "")
            if gd_path.exists():
                gd_txt = gd_path.read_text(encoding="utf-8")
                for pm in re.finditer(r"\$([A-Za-z0-9_/]+)", gd_txt):
                    np = pm.group(1)
                    if np not in nodes:
                        ERRORS.append(f"[Scene] {gd_path.relative_to(ROOT)} uses '${np}' missing in {tscn.relative_to(ROOT)}")

    proj_txt = (ROOT / "project.godot").read_text(encoding="utf-8")
    for am in re.finditer(r'^([A-Za-z0-9_]+)="\*res://([^"]+)"', proj_txt, re.M):
        sname, spath = am.group(1), am.group(2)
        stxt = (ROOT / spath).read_text(encoding="utf-8")
        if re.search(rf"^\s*class_name\s+{sname}\b", stxt, re.M):
            ERRORS.append(f"[Autoload] Singleton '{sname}' shadowed by class_name in {spath}")

    for uid_file in ROOT.rglob("*.uid"):
        if ".godot" in uid_file.parts:
            continue
        target = uid_file.with_suffix("")
        if not target.exists():
            ERRORS.append(f"[UID] Orphan uid file: {uid_file.relative_to(ROOT)}")


def _read_png_size(path: pathlib.Path) -> tuple[int, int] | None:
    try:
        header = path.read_bytes()[:24]
        if len(header) < 24 or header[:8] != b"\x89PNG\r\n\x1a\n":
            return None
        w, h = struct.unpack(">II", header[16:24])
        return (w, h)
    except Exception:
        return None


def check_asset_manifest() -> None:
    manifest_path = ROOT / "data" / "asset_manifest.json"
    if not manifest_path.exists():
        ERRORS.append("[AssetManifest] Missing data/asset_manifest.json")
        return
    try:
        doc = json.loads(manifest_path.read_text(encoding="utf-8"))
    except Exception as exc:
        ERRORS.append(f"[AssetManifest] Invalid JSON: {exc}")
        return

    assets = doc.get("assets", {})
    valid_tiers = {"procedural", "ai_processed", "final"}
    registered_paths: set[str] = set()

    for key, entry in assets.items():
        rel = str(entry.get("path", "")).replace("\\", "/")
        tier = str(entry.get("tier", ""))
        if not rel:
            ERRORS.append(f"[AssetManifest] Entry '{key}' missing path")
            continue
        registered_paths.add(rel)
        if tier not in valid_tiers:
            ERRORS.append(f"[AssetManifest] Entry '{key}' invalid tier '{tier}'")
        target = ROOT / rel
        if not target.exists():
            ERRORS.append(f"[AssetManifest] Entry '{key}' missing file '{rel}'")
            continue
        if target.suffix.lower() == ".png":
            expected = entry.get("expected_size")
            actual = _read_png_size(target)
            if actual is None:
                ERRORS.append(f"[AssetManifest] Invalid PNG header: {rel}")
            elif not isinstance(expected, list) or len(expected) != 2 or (int(expected[0]), int(expected[1])) != actual:
                ERRORS.append(f"[AssetManifest] {rel} size {actual} != expected {expected}")

    assets_root = ROOT / "assets"
    for p in sorted(list(assets_root.rglob("*.png")) + list(assets_root.rglob("*.wav")) + list(assets_root.rglob("*.ogg"))):
        rel = str(p.relative_to(ROOT)).replace("\\", "/")
        if rel not in registered_paths:
            ERRORS.append(f"[AssetManifest] Untracked asset '{rel}' not in data/asset_manifest.json")

    for imp in sorted(assets_root.rglob("*.png.import")):
        txt = imp.read_text(encoding="utf-8")
        if "mipmaps/generate=true" in txt:
            ERRORS.append(f"[Import] {imp.relative_to(ROOT)} has mipmaps enabled (must be false for pixel art)")
        if "compress/mode=0" not in txt:
            ERRORS.append(f"[Import] {imp.relative_to(ROOT)} must use Lossless compress/mode=0")


def main() -> None:
    check_gd_files()
    check_json_data()
    check_scenes_and_resources()
    check_asset_manifest()
    if ERRORS:
        print(f"VALIDATION FAILED ({len(ERRORS)} issues):")
        for e in ERRORS:
            print(" -", e)
        sys.exit(1)
    print("STATIC VALIDATION PASSED (zero comments, zero hardcoding, all data/scenes/assets verified)!")


if __name__ == "__main__":
    main()
