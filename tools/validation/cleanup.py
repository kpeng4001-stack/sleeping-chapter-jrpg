"""Report files unreachable from shipping, editor, art and documentation entry points."""
import json
from pathlib import Path
import posixpath
import re
import subprocess
import unicodedata
from urllib.parse import unquote

from .api import REFERENCE
from .architecture import STRING
if __package__.startswith("tools."):
    from ..art.windbell.frames import PETS, RECRUITS, SHEET_CATEGORIES
else:
    from art.windbell.frames import PETS, RECRUITS, SHEET_CATEGORIES

MEDIA = {".png", ".svg", ".jpg", ".jpeg", ".webp", ".mp4", ".ogg", ".wav"}
TEXT = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres"}
LINK = re.compile(r"""\]\(([^)]+)\)|\b(?:href|src|value)=["']([^"']+)["']""")
SPRITES = "assets/sprites/windbell/"
PROJECT_DIRS = ("autoload", "scripts", "scenes", "assets", "data", "map_editor", "tests")
SOURCE = TEXT | {".py", ".json", ".sh", ".html", ".md", ".godot", ".import", ".uid", ".svg", ".txt", ".cfg"}
CONFLICT = re.compile(r"^(?:<{7,}|>{7,}|\|{7,})(?:\s|$)")


def unreachable(files, roots, links):
    remaining = set(files)
    pending = list(roots)
    while pending:
        name = pending.pop()
        if name in remaining:
            remaining.remove(name)
            pending.extend(links(name))
    return sorted(remaining)


def runtime(root, files, data, moods):
    targets = {name for name in files if name.startswith(("scripts/", "autoload/", "scenes/", "assets/", "map_editor/"))
               and Path(name).suffix.lower() in TEXT | MEDIA | {".ttf", ".otf"}}
    sources = {name: (root / name).read_text(encoding="utf-8")
               for name in targets if Path(name).suffix in TEXT}
    classes = {}
    uids = {}
    for name, text in sources.items():
        if name.endswith(".gd") and (match := re.search(r"^class_name\s+(\w+)", text, re.M)):
            classes[match[1]] = name
        if match := re.match(r'\[gd_(?:scene|resource) [^\n]*?uid="(uid://\w+)"', text):
            uids[match[1]] = name
    for name in files:
        if name.endswith((".uid", ".import")) and posixpath.splitext(name)[0] in targets:
            meta = (root / name).read_text(encoding="utf-8")
            if match := re.search(r'^(?:uid=")?(uid://\w+)', meta, re.M):
                uids[match[1]] = posixpath.splitext(name)[0]

    heroes = data.get("characters", {}).get("characters", {})
    enemies = data.get("enemies", {}).get("enemies", {})
    npcs = data.get("npcs", {}).get("npcs", {})
    codex = data.get("codex", {}).get("entries", {})
    portraits = ({Path(row["portrait"]).stem for row in (*heroes.values(), *npcs.values())
                  if isinstance(row.get("portrait"), str)}
                 | {row["portrait"] for row in codex.values()
                    if isinstance(row.get("portrait"), str) and row["portrait"]}
                 | RECRUITS.keys())
    # Match the same finite sets as DataManager and BattlePoses, never a directory wildcard.
    templates = {
        "assets/sprites/portraits/%s.png": portraits,
        SPRITES + "faces/%s_%s.png": [(key, mood) for key in portraits for mood in moods - {"neutral"}],
        SPRITES + "battle/%s.tres": heroes.keys(),
        SPRITES + "battle/%s.png": enemies.keys(),
    }

    def references(text, name):
        for match in STRING.finditer(text):
            value = match[0][1:-1].removeprefix("*")
            if value.startswith("uid://"):
                yield uids.get(value)
            elif value.startswith("res://"):
                path = value[6:]
                if path in templates:
                    for key in templates[path]:
                        yield path % key
                else:
                    yield posixpath.normpath(path)
            elif value.startswith(("./", "../")):
                yield posixpath.normpath(posixpath.join(posixpath.dirname(name), value))
        if name.endswith(".gd"):
            for token in set(re.findall(r"\b\w+\b", STRING.sub("", text))) & classes.keys():
                yield classes[token]

    roots = {"map_editor/editor.tscn"}
    roots.update(references((root / "project.godot").read_text(encoding="utf-8"), "project.godot"))
    roots.update(references(json.dumps(data, ensure_ascii=False), ""))
    # Offline guest previews use the same roster as the frame generator.
    roots.update(f"{SPRITES}{kind}/{key}.tres" for key in RECRUITS.keys() | PETS.keys() for kind in ("field", "battle"))
    roots.update(f"assets/sprites/portraits/{key}.png" for key in RECRUITS)
    return unreachable(targets, roots, lambda name: references(sources.get(name, ""), name))


def documents(root, files):
    def links(name):
        if name.endswith((".md", ".html")):
            for match in LINK.finditer((root / name).read_text(encoding="utf-8")):
                path = unquote(re.split(r"[?#]", match[1] or match[2])[0])
                yield posixpath.normpath(posixpath.join(posixpath.dirname(name), path))

    targets = {name for name in files if Path(name).suffix.lower() in MEDIA | {".md", ".html"}}
    return unreachable(targets | {"README.md"}, {"README.md"}, links)


def _source_issues(root, files, docs):
    names = set(files) | docs
    for directory in (*PROJECT_DIRS, "tools"):
        names.update(p.relative_to(root).as_posix() for p in (root / directory).rglob("*")
                     if p.is_file() and "__pycache__" not in p.parts)
    seen = {}
    for name in sorted(names):
        path = Path(name)
        folded = unicodedata.normalize("NFC", name).casefold()
        if folded in seen:
            yield f"{name}: path collision with {seen[folded]}"
        seen[folded] = name
        if folded.endswith((".bak", ".old", ".orig", ".rej", ".backup", ".tmp")):
            yield f"{name}: remove obsolete backup."
        suffix = path.suffix.lower()
        if suffix in MEDIA | {".mov", ".webm", ".gif", ".flac", ".mp3", ".avi"} and path.parts[0] != "assets":
            yield f"{name}: non-runtime media must be kept outside the project"
        if (path.parts[0] in PROJECT_DIRS and (name not in files or path.name.startswith("."))
                and suffix in TEXT | MEDIA | {".json", ".uid", ".import", ".ttf", ".otf"}):
            yield f"{name}: hidden from Godot discovery"
        if suffix not in SOURCE:
            continue
        try:
            source = (root / name).read_text(encoding="utf-8")
        except (OSError, UnicodeError) as exc:
            yield f"{name}: unreadable source ({exc})"
            continue
        for index, line in enumerate(source.splitlines(), 1):
            if CONFLICT.match(line):
                yield f"{name}:{index}: unresolved merge marker"


def check(root: Path, files: set[str], data: dict | None, moods: set[str]) -> list[str]:
    docs = {p.relative_to(root).as_posix() for p in (root / "docs").rglob("*") if p.is_file()}
    errors = []
    if data is not None:
        errors.extend(f"[Cleanup] {name}: no game, editor or art entry point. Check dynamic loads or remove."
                      for name in runtime(root, files, data, moods))
    errors.extend(f"[Cleanup] {name}: unreachable from README.md. Link or remove."
                  for name in documents(root, docs))
    errors.extend(f"[Cleanup] {name}: unknown Windbell sheet category. Use a folder defined by frames.py."
                  for name in sorted(files) if name.startswith(SPRITES) and name.endswith(".png")
                  and Path(name).parent.name not in SHEET_CATEGORIES)
    errors.extend(f"[Cleanup] {issue}" for issue in _source_issues(root, files, docs))
    return errors


def reviews(changed: set[str], *, guide_length: int = 0) -> list[str]:
    hints = []
    if "AGENTS.md" in changed and guide_length > 500:
        hints.append(f"AGENTS.md has {guide_length} characters. Keep core rules here and link to docs/standards.md.")
    if any(p.startswith(("scripts/ui/bestiary.", "scenes/ui/bestiary.", "data/enemies.json", "data/encounters.json"))
           for p in changed):
        hints.append("Review bestiary.png, tracks.png and foes.png against the active roster and poses.")
    if "data/skits.json" in changed or "scripts/ui/book_reader_ui.gd" in changed:
        hints.append("Check report.png and empty_collection.png for journal tabs without counters.")
    if any(p.startswith(("scripts/ui/shop_menu.", "scenes/ui/shop_menu.", "data/shops.json")) for p in changed):
        hints.append("Compare smith.png and alchemy.png with the current shop services.")
    if any(p.startswith(("scripts/battle/", "scenes/battle/", "tests/integration/battle_reel.", "data/encounters.json"))
           for p in changed):
        hints.append("Check battle.png, guardian-intent.mp4 and roster.mp4 for current stages and commands.")
    if REFERENCE in changed:
        hints.append("Check public API callers, failure paths and save compatibility.")
    if any(p.startswith(("autoload/", "scripts/", "scenes/", "map_editor/")) and p.endswith((".gd", ".tscn"))
           for p in changed):
        if not any(p.startswith(("tests/", "tools/tests/")) and Path(p).name.startswith("test_")
                   and p.endswith((".gd", ".py")) for p in changed):
            hints.append("No tests changed. Verify existing coverage or add regression cases for changed behavior.")
        if not any(p == "README.md" or (p.startswith("docs/") and p.endswith(".md") and p != REFERENCE)
                   for p in changed):
            hints.append("No documentation changed outside the API index. Check any behavior changes.")
    if any(p.startswith(("scripts/world/", "assets/sprites/market/", "scripts/ui/hud_overlay.",
                         "scenes/ui/hud_overlay.", "tests/integration/street_gallery.", "data/regions/"))
           for p in changed):
        hints.append("Inspect the external GALLERY_OUT captures, including meadow.png, against current street scenes.")
    if any(p.startswith(("scripts/ui/", "scenes/ui/", "scripts/battle/", "assets/sprites/ui/", "assets/themes/"))
           for p in changed):
        hints.append("Inspect the external UI_OUT captures against current screens.")
    if "project.godot" in changed or any(Path(p).suffix in MEDIA for p in changed):
        hints.append("Check visible titles, superseded art and near-duplicate views.")
    return hints


def review_changes(root: Path) -> None:
    if (root / ".git").exists():
        diff = subprocess.check_output(["git", "diff", "--no-renames", "--name-only", "-z", "HEAD", "--"], cwd=root)
        new = subprocess.check_output(["git", "ls-files", "--others", "--exclude-standard", "-z"], cwd=root)
        changed = set((diff + new).decode(errors="replace").split("\0"))
        guide = root / "AGENTS.md"
        length = len(guide.read_text(encoding="utf-8")) if "AGENTS.md" in changed and guide.is_file() else 0
        for hint in reviews(changed, guide_length=length):
            print("[Review]", hint)
