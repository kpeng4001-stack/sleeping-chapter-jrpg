import json
import pathlib
import re
import sys
import tokenize
from io import StringIO

ROOT = pathlib.Path(__file__).resolve().parent.parent
VALID_MOODS = {"neutral", "happy", "sweat", "surprise", "angry", "embarrassed"}
VALID_EFFECT_TYPES = {"give_item", "add_gold", "unlock_book", "unlock_codex", "set_flag", "toast"}
MAX_FUNC_LINES = 85
MAX_LINE_LENGTH = 160
GD_DIRS = ["autoload", "scripts", "tests"]


def strip_gd_strings(line: str) -> str:
    out: list[str] = []
    in_quote: str | None = None
    escaped = False
    for ch in line:
        if escaped:
            escaped = False
            out.append(" ")
            continue
        if in_quote is not None:
            if ch == "\\":
                escaped = True
                out.append(" ")
            elif ch == in_quote:
                in_quote = None
                out.append(ch)
            else:
                out.append(" ")
        else:
            if ch in ("'", '"'):
                in_quote = ch
            out.append(ch)
    return "".join(out)


def check_zero_comments_gd(gd_path: pathlib.Path, errors: list[str]) -> None:
    rel = gd_path.relative_to(ROOT)
    lines = gd_path.read_text(encoding="utf-8").splitlines()
    for lineno, line in enumerate(lines, start=1):
        stripped = strip_gd_strings(line)
        if "#" in stripped:
            errors.append(f"[NO-COMMENT] {rel}:{lineno} contains a comment")


def check_zero_comments_py(py_path: pathlib.Path, errors: list[str]) -> None:
    rel = py_path.relative_to(ROOT)
    src = py_path.read_text(encoding="utf-8")
    tokens = tokenize.generate_tokens(StringIO(src).readline)
    for tok_type, _tok_str, start, _end, _line in tokens:
        if tok_type == tokenize.COMMENT:
            errors.append(f"[NO-COMMENT] {rel}:{start[0]} contains a Python comment")


def check_gd_lint_and_types(gd_path: pathlib.Path, errors: list[str]) -> None:
    rel = gd_path.relative_to(ROOT)
    text = gd_path.read_text(encoding="utf-8")
    lines = text.splitlines()

    func_start: int | None = None
    func_name = ""

    for lineno, raw in enumerate(lines, start=1):
        if raw.endswith(" ") or raw.endswith("\t"):
            errors.append(f"[LINT] {rel}:{lineno} trailing whitespace")

        if raw and raw[0] == " ":
            errors.append(f"[LINT] {rel}:{lineno} leading spaces instead of tabs")

        if len(raw) > MAX_LINE_LENGTH and '"' not in raw:
            errors.append(f"[LINT] {rel}:{lineno} exceeds {MAX_LINE_LENGTH} chars ({len(raw)})")

        if "get_parent().get_parent()" in raw:
            errors.append(f"[ANTI-AVALANCHE] {rel}:{lineno} chained get_parent().get_parent() forbidden")

        if re.search(r'(/home/|/Users/|[A-Za-z]:\\\\)', raw):
            errors.append(f"[NO-HARDCODE] {rel}:{lineno} absolute host path forbidden")

        if str(rel) != "autoload/game_state.gd":
            if re.search(r'GameState\.(inventory|flags|interact_progress|explored_objects)\s*\[', raw):
                if re.search(r'GameState\.(inventory|flags|interact_progress|explored_objects)\s*\[[^\]]+\]\s*=', raw):
                    errors.append(f"[ANTI-AVALANCHE] {rel}:{lineno} direct mutation of GameState internals forbidden")
            if re.search(r'GameState\.(unlocked_books|unlocked_codex)\.(append|clear|erase)\b', raw):
                errors.append(f"[ANTI-AVALANCHE] {rel}:{lineno} direct mutation of GameState arrays forbidden")

        cls_m = re.match(r'^class_name\s+([A-Za-z0-9_]+)', raw)
        if cls_m and not re.match(r'^[A-Z][A-Za-z0-9]*$', cls_m.group(1)):
            errors.append(f"[LINT] {rel}:{lineno} class_name '{cls_m.group(1)}' must be PascalCase")

        const_m = re.match(r'^const\s+([A-Za-z0-9_]+)', raw)
        if const_m and not re.match(r'^[A-Z][A-Z0-9_]*$', const_m.group(1)):
            errors.append(f"[LINT] {rel}:{lineno} const '{const_m.group(1)}' must be SCREAMING_SNAKE_CASE")

        var_m = re.match(r'^(\t*)(?:@export\s+|@onready\s+|static\s+)?var\s+([A-Za-z0-9_]+)(.*)$', raw)
        if var_m:
            rest = var_m.group(3).lstrip()
            if not rest.startswith(":"):
                errors.append(f"[TYPE] {rel}:{lineno} var '{var_m.group(2)}' missing explicit type annotation")

        func_m = re.match(r'^(?:static\s+)?func\s+([A-Za-z0-9_]+)\s*\((.*)\)\s*(->\s*[A-Za-z0-9_.]+)?\s*:$', raw)
        if func_m:
            if func_start is not None:
                length = lineno - func_start
                if length > MAX_FUNC_LINES:
                    errors.append(f"[LINT] {rel}:{func_start} func '{func_name}' too long ({length} > {MAX_FUNC_LINES} lines)")
            func_start = lineno
            func_name = func_m.group(1)
            params_str = func_m.group(2).strip()
            ret_str = func_m.group(3)
            if not re.match(r'^_?[a-z][a-z0-9_]*$', func_name):
                errors.append(f"[LINT] {rel}:{lineno} func '{func_name}' must be snake_case")
            if ret_str is None:
                errors.append(f"[TYPE] {rel}:{lineno} func '{func_name}' missing explicit return type")
            if params_str:
                for p in params_str.split(","):
                    p_clean = p.strip()
                    if p_clean and ":" not in p_clean:
                        errors.append(f"[TYPE] {rel}:{lineno} param '{p_clean}' in '{func_name}' missing type annotation")

    if func_start is not None:
        length = len(lines) - func_start + 1
        if length > MAX_FUNC_LINES:
            errors.append(f"[LINT] {rel}:{func_start} func '{func_name}' too long ({length} > {MAX_FUNC_LINES} lines)")


def validate_json_and_refs(errors: list[str]) -> dict:
    data: dict = {}
    for name in ["interactables", "rooms", "dialogues", "books", "codex", "items", "enemies"]:
        path = ROOT / "data" / f"{name}.json"
        if not path.exists():
            errors.append(f"[DATA] Missing required JSON file: data/{name}.json")
            continue
        try:
            data[name] = json.loads(path.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"[DATA] Invalid JSON in data/{name}.json: {exc}")

    if len(data) < 7:
        return data

    items = data["items"].get("items", {})
    books = data["books"].get("books", {})
    codex = data["codex"].get("entries", {})
    inter = data["interactables"].get("interactables", {})
    inter_rooms = data["interactables"].get("rooms", {})
    room_layouts = data["rooms"].get("rooms", {})
    dialogues = data["dialogues"].get("dialogues", {})
    enemies = data["enemies"].get("enemies", {})

    def validate_lines(lines_arr: list, src: str) -> None:
        if not isinstance(lines_arr, list) or not lines_arr:
            errors.append(f"[SCHEMA] Empty or invalid lines in {src}")
            return
        for idx, line in enumerate(lines_arr):
            if not isinstance(line, dict):
                errors.append(f"[SCHEMA] Line {idx} is not an object in {src}")
                continue
            if not str(line.get("speaker", "")).strip():
                errors.append(f"[SCHEMA] Missing speaker in {src}[{idx}]")
            if not str(line.get("text", "")).strip():
                errors.append(f"[SCHEMA] Missing text in {src}[{idx}]")
            mood = str(line.get("mood", "neutral"))
            if mood not in VALID_MOODS:
                errors.append(f"[SCHEMA] Invalid mood '{mood}' in {src}[{idx}]")

    def validate_effects(effects_arr: list, src: str) -> None:
        for idx, eff in enumerate(effects_arr or []):
            if not isinstance(eff, dict):
                errors.append(f"[SCHEMA] Effect {idx} is not an object in {src}")
                continue
            etype = str(eff.get("type", ""))
            if etype not in VALID_EFFECT_TYPES:
                errors.append(f"[SCHEMA] Unknown effect type '{etype}' in {src}[{idx}]")
                continue
            if etype == "give_item" and eff.get("item_id") not in items:
                errors.append(f"[FK] Missing item_id '{eff.get('item_id')}' in {src}")
            if etype == "unlock_book" and eff.get("book_id") not in books:
                errors.append(f"[FK] Missing book_id '{eff.get('book_id')}' in {src}")
            if etype == "unlock_codex" and eff.get("codex_id") not in codex:
                errors.append(f"[FK] Missing codex_id '{eff.get('codex_id')}' in {src}")

    for dlg_id, dlg in dialogues.items():
        validate_lines(dlg.get("lines", []), f"dialogues:{dlg_id}")
        validate_effects(dlg.get("effects", []), f"dialogues:{dlg_id}")

    for oid, obj in inter.items():
        if obj.get("id") != oid:
            errors.append(f"[CONSISTENCY] interactable key '{oid}' != id '{obj.get('id')}'")
        if obj.get("room") not in inter_rooms:
            errors.append(f"[FK] interactable '{oid}' references unknown room '{obj.get('room')}'")
        if not obj.get("stages"):
            errors.append(f"[SCHEMA] interactable '{oid}' has no stages")
        for st in obj.get("stages", []) + obj.get("override_stages", []):
            src = f"interactable:{oid}:{st.get('stage_id', '?')}"
            validate_lines(st.get("lines", []), src)
            validate_effects(st.get("effects", []), src)
            for c_idx, ch in enumerate(st.get("choices", [])):
                if not str(ch.get("label", "")).strip():
                    errors.append(f"[SCHEMA] Empty choice label in {src}[{c_idx}]")
                validate_lines(ch.get("lines", []), f"{src}:choice[{c_idx}]")
                validate_effects(ch.get("effects", []), f"{src}:choice[{c_idx}]")

    for rid, layout in room_layouts.items():
        if rid not in inter_rooms:
            errors.append(f"[FK] rooms.json defines unknown room '{rid}' missing in interactables.json")
        spawned_ids = [str(entry.get("id", "")) for entry in layout.get("interactables", [])]
        if len(spawned_ids) != len(set(spawned_ids)):
            errors.append(f"[CONSISTENCY] Duplicate interactable id in room layout '{rid}'")
        for sid in spawned_ids:
            if sid not in inter:
                errors.append(f"[FK] room layout '{rid}' spawns unknown interactable '{sid}'")
        declared_in_room = {oid for oid, obj in inter.items() if obj.get("room") == rid}
        for oid in declared_in_room:
            if oid not in spawned_ids:
                errors.append(f"[CONSISTENCY] interactable '{oid}' in room '{rid}' not placed in rooms.json")

    for bid, book in books.items():
        if not book.get("pages"):
            errors.append(f"[SCHEMA] book '{bid}' has empty pages")

    for eid, enemy in enemies.items():
        cid = str(enemy.get("codex_id", ""))
        if cid and cid not in codex:
            errors.append(f"[FK] enemy '{eid}' references unknown codex_id '{cid}'")
        for drop in enemy.get("drops", []):
            if drop.get("item_id") not in items:
                errors.append(f"[FK] enemy '{eid}' drops unknown item_id '{drop.get('item_id')}'")

    return data


def validate_scenes_and_resources(data: dict, errors: list[str]) -> None:
    for path in list(ROOT.rglob("*.tscn")) + list(ROOT.rglob("*.gd")) + [ROOT / "project.godot"]:
        if ".godot" in path.parts:
            continue
        txt = path.read_text(encoding="utf-8")
        for m in re.finditer(r'"\*?res://([^"]+)"', txt):
            rel = m.group(1)
            if not (ROOT / rel).exists():
                errors.append(f"[RES] Missing res://{rel} referenced in {path.relative_to(ROOT)}")

    for tscn in ROOT.rglob("*.tscn"):
        if ".godot" in tscn.parts:
            continue
        rel = tscn.relative_to(ROOT)
        txt = tscn.read_text(encoding="utf-8")
        m = re.search(r'\[gd_scene load_steps=(\d+) format=3\]', txt)
        ext_ids = re.findall(r'\[ext_resource [^\]]*id="([^"]+)"\]', txt)
        sub_ids = re.findall(r'\[sub_resource [^\]]*id="([^"]+)"\]', txt)
        expected_steps = len(ext_ids) + len(sub_ids) + 1
        if m and int(m.group(1)) != expected_steps:
            errors.append(f"[SCENE] {rel}: load_steps={m.group(1)} != expected {expected_steps}")

        for ref in re.findall(r'ExtResource\("([^"]+)"\)', txt):
            if ref not in ext_ids:
                errors.append(f"[SCENE] {rel}: missing ExtResource '{ref}'")
        for ref in re.findall(r'SubResource\("([^"]+)"\)', txt):
            if ref not in sub_ids:
                errors.append(f"[SCENE] {rel}: missing SubResource '{ref}'")

        nodes: set[str] = set()
        root_script: str | None = None
        ext_map = dict(re.findall(r'\[ext_resource [^\]]*path="([^"]+)"[^\]]*id="([^"]+)"\]', txt))
        ext_map_rev = {v: k for k, v in ext_map.items()}
        for block in re.split(r'\n(?=\[)', txt):
            header = block.splitlines()[0] if block.splitlines() else ""
            if header.startswith("[node "):
                nm = re.search(r'name="([^"]+)"', header)
                pm = re.search(r'parent="([^"]+)"', header)
                name = nm.group(1) if nm else None
                parent = pm.group(1) if pm else None
                if parent is None:
                    sm = re.search(r'script = ExtResource\("([^"]+)"\)', block)
                    if sm:
                        root_script = ext_map_rev.get(sm.group(1))
                elif name is not None:
                    nodes.add(name if parent == "." else f"{parent}/{name}")
            if "anchor_right = 1.0" in block:
                om = re.search(r'offset_right = ([0-9.]+)', block)
                if om and float(om.group(1)) > 0:
                    errors.append(f"[SCENE] {rel}: positive offset_right with anchor_right = 1.0")

        if root_script and root_script.startswith("res://"):
            gd_path = ROOT / root_script.replace("res://", "")
            gd_txt = gd_path.read_text(encoding="utf-8")
            for pm in re.finditer(r'\$([A-Za-z0-9_/]+)', gd_txt):
                np = pm.group(1)
                if np not in nodes:
                    errors.append(f"[SCENE] {gd_path.relative_to(ROOT)}: '${np}' not found in {rel}")

    proj_txt = (ROOT / "project.godot").read_text(encoding="utf-8")
    for am in re.finditer(r'^([A-Za-z0-9_]+)="\*res://([^"]+)"', proj_txt, re.M):
        sname, spath = am.group(1), am.group(2)
        stxt = (ROOT / spath).read_text(encoding="utf-8")
        if re.search(rf'^\s*class_name\s+{sname}\b', stxt, re.M):
            errors.append(f"[AUTOLOAD] Singleton '{sname}' collides with class_name in {spath}")

    for uid_file in ROOT.rglob("*.uid"):
        if ".godot" in uid_file.parts:
            continue
        target = uid_file.with_suffix("")
        if not target.exists():
            errors.append(f"[UID] Orphan uid file: {uid_file.relative_to(ROOT)}")

    pa_path = ROOT / "scripts/core/pixel_art.gd"
    pa_txt = pa_path.read_text(encoding="utf-8")
    for idx, arr_m in enumerate(re.finditer(r'rows\s*(?::\s*Array)?\s*=\s*\[(.*?)\]', pa_txt, re.S)):
        row_lens = {len(lit) for line in arr_m.group(1).splitlines() for lit in re.findall(r'"([^"]+)"', line)}
        if len(row_lens) > 1:
            errors.append(f"[PIXELART] ASCII array #{idx} inconsistent row lengths: {row_lens}")

    for f in re.split(r'\nstatic func ', pa_txt)[1:]:
        fname = f.split("(")[0]
        if "_from_ascii" not in f:
            continue
        pm = re.search(r'var pal\s*:\s*Dictionary\s*=\s*\{(.*?)\}', f, re.S)
        keys = set(re.findall(r'"([^"]+)":', pm.group(1))) if pm else set()
        for arr_m in re.finditer(r'rows\s*(?::\s*Array)?\s*=\s*\[(.*?)\]', f, re.S):
            for line in arr_m.group(1).splitlines():
                for lit in re.findall(r'"([^"]+)"', line):
                    for ch in lit:
                        if ch not in (".", " ") and ch not in keys:
                            errors.append(f"[PIXELART] Unknown palette key '{ch}' in {fname}")

    inter = data.get("interactables", {}).get("interactables", {})
    for oid, obj in inter.items():
        skey = str(obj.get("sprite_key", oid))
        if f'"{skey}":' not in pa_txt:
            errors.append(f"[PIXELART] Sprite key '{skey}' for '{oid}' missing in pixel_art.gd")


def main() -> int:
    errors: list[str] = []

    gd_files: list[pathlib.Path] = []
    for d in GD_DIRS:
        dir_path = ROOT / d
        if dir_path.exists():
            gd_files.extend(sorted(dir_path.rglob("*.gd")))

    for gd_file in gd_files:
        check_zero_comments_gd(gd_file, errors)
        check_gd_lint_and_types(gd_file, errors)

    py_files = sorted((ROOT / "tools").rglob("*.py")) if (ROOT / "tools").exists() else []
    for py_file in py_files:
        check_zero_comments_py(py_file, errors)

    data = validate_json_and_refs(errors)
    validate_scenes_and_resources(data, errors)

    if errors:
        print(f"STATIC VALIDATION FAILED ({len(errors)} issue(s)):")
        for err in errors:
            print(f"  - {err}")
        return 1

    print(f"STATIC VALIDATION PASSED ({len(gd_files)} .gd files, {len(py_files)} .py files, 7 JSON files)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
