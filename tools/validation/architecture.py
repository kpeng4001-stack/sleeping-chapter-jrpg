"""Project-specific dependency checks for named GDScript classes and resource literals."""

from pathlib import Path
import posixpath
import re

REQUIRED_ERRORS = {
    "untyped_declaration", "inference_on_variant", "unsafe_void_return", "narrowing_conversion",
    "int_as_enum_without_cast", "int_as_enum_without_match", "incompatible_ternary", "missing_await",
    "unused_variable", "unused_local_constant", "unused_private_class_variable", "unused_parameter",
    "shadowed_variable", "unreachable_code", "unreachable_pattern", "standalone_expression", "standalone_ternary",
}
AUTOLOADS = {
    "EventBus": "autoload/event_bus.gd",
    "DataManager": "autoload/data_manager.gd",
    "GameState": "autoload/game_state.gd",
}
# A layer can always reference itself. Main composes the scene and tests can exercise every layer.
ALLOWED = {
    "core": set(),
    "combat": {"core"},
    "EventBus": {"core", "combat"},
    "DataManager": {"core"},
    "GameState": {"core", "combat", "DataManager", "EventBus"},
    "systems": {"core", "EventBus"},
    "world": {"core", "DataManager", "GameState", "EventBus"},
    "ui": {"core", "DataManager", "GameState", "EventBus"},
    "battle": {"core", "combat", "DataManager", "GameState", "EventBus"},
}
ALLOWED["main"] = set(ALLOWED)
ALLOWED["tests"] = set(ALLOWED)

ROOTS = {
    "scripts/battle/logic/": "combat", "scripts/battle/": "battle", "scenes/battle/": "battle",
    "scripts/core/": "core", "scripts/systems/": "systems", "scripts/ui/": "ui", "scenes/ui/": "ui",
    "scripts/world/": "world", "scenes/world/": "world", "scenes/entities/": "world",
    "tests/unit/": "tests", "tests/integration/": "tests",
}
ENTRY_POINTS = {path: name for name, path in AUTOLOADS.items()}
ENTRY_POINTS.update({"scripts/main.gd": "main", "scenes/main.tscn": "main",
                     "tests/test_runner.gd": "tests", "tests/test_runner.tscn": "tests"})

STRING = re.compile(r"""(?s)"{3}.*?"{3}|'''.*?'''|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'""")
MUTATION = re.compile(
    r"\b(GameState|DataManager)(?:\s*(?:\.\s*\w+|\[(?:[^\[\]\n]|\[[^\]\n]*\])*\]))*\s*"
    r"(?:(?:[+*/%&|^\-]|<<|>>|\*\*)?=(?!=)|\.\s*(?:append|append_array|assign|clear|erase|fill|"
    r"insert|merge|pop_at|pop_back|pop_front|push_back|push_front|remove_at|resize|reverse|set|"
    r"set_indexed|shuffle|sort|sort_custom)\s*\()"
)
PURE_FORBIDDEN = re.compile(
    r"\b(?:Node|Node2D|Control|SceneTree|Input|Time|OS|Engine|ResourceLoader|PackedScene|"
    r"get_tree|get_node|get_node_or_null|load|randomize|(?<!\.)(?:randf|randf_range|randi|randi_range))\b"
)
INPUT_HANDLER = re.compile(r"\bfunc\s+_(?:input|unhandled_input|unhandled_key_input|shortcut_input)\s*\(")


def layer(path: str) -> str | None:
    if path in ENTRY_POINTS:
        return ENTRY_POINTS[path]
    if not path.startswith("tests/") and path.startswith("scenes/") != path.endswith(".tscn"):
        return None
    return next((value for prefix, value in ROOTS.items() if path.startswith(prefix)), None)


def check_sources(files: dict[str, str]) -> list[str]:
    errors = []
    owners = dict(AUTOLOADS)
    clean = {}
    for path, text in files.items():
        if not layer(path):
            errors.append(f"[Layout] {path}: unknown script/scene directory, see docs/architecture.md")
            continue
        if path.endswith(".tscn"):
            continue
        clean[path] = STRING.sub(lambda m: '""' + '\n' * m[0].count('\n'), text)
        for name in re.findall(r"^class_name\s+(\w+)", clean[path], re.MULTILINE):
            if name in owners:
                errors.append(f"[Class] {path}: {name} already owned by {owners[name]}")
            owners[name] = path

    for path, raw in files.items():
        source = layer(path)
        if not source:
            continue

        def dependency(target: str, line: int) -> None:
            dest = layer(target)
            if dest != source and dest not in ALLOWED[source]:
                errors.append(f"[Dependency] {path}:{line}: {source} cannot depend on {target} ({dest})")

        for match in STRING.finditer(raw):
            ref = match[0][1:-1]
            if ref.endswith((".gd", ".tscn")) and ref.startswith(("res://", "./", "../")):
                target = ref[6:] if ref.startswith("res://") else posixpath.join(posixpath.dirname(path), ref)
                dependency(posixpath.normpath(target), raw.count("\n", 0, match.start()) + 1)
        if path not in clean:
            continue
        code = clean[path]
        for match in MUTATION.finditer(code):
            if path != AUTOLOADS[match[1]]:
                number = code.count("\n", 0, match.start()) + 1
                errors.append(f"[State] {path}:{number}: direct write to {match[1]}, use GameState methods")
        for number, line in enumerate(code.splitlines(), 1):
            line = re.sub(r"\$[\w/]+", "", line)
            for name in sorted(set(re.findall(r"\b\w+\b", line)) & owners.keys()):
                dependency(owners[name], number)
            if re.search(r"\bfunc\s+\w+\s*\([^()]*\)\s*:", line) or re.search(r"\bvar\s+\w+\s*(?:=|$)", line):
                errors.append(f"[Type] {path}:{number}: missing variable or return type")
            if "@warning_ignore" in line:
                errors.append(f"[Lint] {path}:{number}: fix warnings instead of suppressing them")
            if source == "tests":
                continue
            if re.search(r"\b(?:GameState|EventBus|DataManager)\s*\.\s*_\w+", line):
                errors.append(f"[API] {path}:{number}: private autoload member, see docs/api.md")
            if source != "main" and INPUT_HANDLER.search(line):
                errors.append(f"[Input] {path}:{number}: route global input through scripts/main.gd")
            if source not in {"DataManager", "systems"} and re.search(r"\b(FileAccess|DirAccess)\b", line):
                errors.append(f"[IO] {path}:{number}: file access belongs in DataManager or systems")
            if source in {"core", "combat"} and PURE_FORBIDDEN.search(line):
                errors.append(f"[Pure] {path}:{number}: keep rules independent of scenes, time and global random state")
    return errors


def check_project(root: Path, files: set[str]) -> list[str]:
    sources = {name: (root / name).read_text(encoding="utf8")
               for name in sorted(files) if name.endswith((".gd", ".tscn"))}
    errors = check_sources(sources)
    project = (root / "project.godot").read_text(encoding="utf8")
    debug = project.partition("[debug]")[2].split("\n[", 1)[0]
    settings = dict(re.findall(r"^gdscript/warnings/(\w+)=(\S+)", debug, re.MULTILINE))
    for key, value in {"enable": "true", **dict.fromkeys(sorted(REQUIRED_ERRORS), "2")}.items():
        if settings.get(key) != value:
            errors.append(f"[Type] project.godot: expected gdscript/warnings/{key}={value}")
    section = project.partition("[autoload]")[2].split("\n[", 1)[0]
    entries = re.findall(r'^\s*(\w+)\s*=\s*"\*res://([^"]+)"', section, re.MULTILINE)
    if (entries != list(AUTOLOADS.items()) or not set(AUTOLOADS.values()) <= sources.keys()
            or len(re.findall(r"^\s*\w+\s*=", section, re.MULTILINE)) != len(entries)):
        errors.append(f"[Autoload] expected startup order and paths {AUTOLOADS}, found {entries}")
    return errors
