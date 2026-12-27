"""Project-specific dependency checks for named GDScript classes and resource literals."""

from pathlib import Path
import posixpath
import re

REQUIRED_ERRORS = {
    "unassigned_variable", "unassigned_variable_op_assign", "deprecated_keyword",
    "static_called_on_instance", "shadowed_variable_base_class", "shadowed_global_identifier",
    "get_node_default_without_onready", "confusable_local_declaration", "confusable_identifier",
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
ALLOWED["editor_io"] = {"DataManager"}
ALLOWED["editor"] = {"core", "DataManager", "GameState", "EventBus", "world", "editor_io"}
ALLOWED["tests"] = set(ALLOWED)

ROOTS = {
    "scripts/battle/logic/": "combat", "scripts/battle/": "battle", "scenes/battle/": "battle",
    "scripts/core/": "core", "scripts/systems/": "systems", "scripts/ui/": "ui", "scenes/ui/": "ui",
    "scripts/world/": "world", "scenes/world/": "world", "scenes/entities/": "world",
    "tests/unit/": "tests", "tests/integration/": "tests",
}
ENTRY_POINTS = {path: name for name, path in AUTOLOADS.items()}
ENTRY_POINTS.update({"map_editor/editor_io.gd": "editor_io",
                     "scripts/main.gd": "main", "scenes/main.tscn": "main",
                     "tests/test_runner.gd": "tests", "tests/test_runner.tscn": "tests"})

STRING = re.compile(r"""(?s)"{3}.*?"{3}|'''.*?'''|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'""")
WRITE_SUFFIX = (
    r"(?:\s*(?:\.\s*\w+|\[(?:[^\[\]\n]|\[[^\]\n]*\])*\]))*\s*"
    r"(?:(?:[+*/%&|^\-]|<<|>>|\*\*)?=(?!=)|\.\s*(?:append|append_array|assign|clear|erase|fill|"
    r"insert|merge|pop_at|pop_back|pop_front|push_back|push_front|remove_at|resize|reverse|set|"
    r"set_indexed|set_deferred|get_or_add|shuffle|sort|sort_custom)\s*\()"
)
MUTATION = re.compile(r"\b(GameState|DataManager)" + WRITE_SUFFIX)
ALIAS_MUTATION = re.compile(r"(?=\s*[.\[])" + WRITE_SUFFIX)
PURE_FORBIDDEN = re.compile(
    r"\b(?:Node|Node2D|Control|SceneTree|Input|Time|OS|Engine|ResourceLoader|PackedScene|"
    r"get_tree|get_node|get_node_or_null|load|randomize|shuffle|pick_random|(?<!\.)(?:randfn|randf|randf_range|randi|randi_range))\b"
)
INPUT_HANDLER = re.compile(r"\bfunc\s+_(?:input|unhandled_input|unhandled_key_input|shortcut_input)\s*\(")


AUTOLOAD_PATHS = {"/root/" + name for name in AUTOLOADS}
PUBLIC_OWNERS = {**AUTOLOADS, "GameConstants": "scripts/core/constants.gd"}
MEMBER = re.compile(r"\b(" + "|".join(PUBLIC_OWNERS) + r")\s*\.\s*(\w+)")
DECLARATION = re.compile(r"^(?:static\s+)?(func|signal|var|const|enum)\s+(\w+)", re.MULTILINE)
ALIAS = re.compile(
    r"^\s*var\s+(\w+)\s*:[^=]*=\s*((?:GameState|DataManager)"
    r"(?:\s*(?:\.\s*\w+|\[[^\]\n]+\]))*(?:\.get\([^()]*\))?)\s*$"
)


def check_members(clean: dict[str, str]) -> list[str]:
    errors = []
    interfaces = {name: {key: kind for kind, key in DECLARATION.findall(clean[path])}
                  for name, path in PUBLIC_OWNERS.items() if path in clean}
    for path, code in clean.items():
        for match in MEMBER.finditer(code):
            owner, key = match.groups()
            if owner not in interfaces or (layer(path) == "tests" and owner == "DataManager" and key == "get"):
                continue
            kind = interfaces[owner].get(key)
            if not kind or (kind != "func" and code[match.end():].lstrip(" \t").startswith("(")):
                number = code.count("\n", 0, match.start()) + 1
                errors.append(f"[API] {path}:{number}: unknown or non-callable {owner}.{key}, use the declared API")
    return errors


def check_alias_writes(path: str, code: str) -> list[str]:
    errors = []
    aliases = {}
    for number, line in enumerate(code.splitlines(), 1):
        if line and not line[0].isspace():
            aliases.clear()
        declaration = ALIAS.fullmatch(line)
        if declaration:
            name, target = declaration.groups()
            aliases[name] = target
            continue
        for name, target in list(aliases.items()):
            if re.match(rf"\s*(?:var\s+)?{name}\s*(?::[^=]*)?=(?!=)", line):
                del aliases[name]
                continue
            for use in re.finditer(rf"(?<![.\w]){name}\b", line):
                tail = line[use.end():]
                if ALIAS_MUTATION.match(tail):
                    errors.append(f"[State] {path}:{number}: write via {name}, an alias of {target}")
                    break
    return errors


def layer(path: str) -> str | None:
    if path in ENTRY_POINTS:
        return ENTRY_POINTS[path]
    if path.startswith("map_editor/") and path.endswith((".gd", ".tscn")):
        return "editor"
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

    errors.extend(check_members(clean))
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
            if source == "ui" and ref in {"party_exp", "played_seconds", "party_ids"}:
                before = raw[:match.start()].rstrip()
                if re.search(r"(?:[\w)\]]\[|\.get\s*\()$", before):
                    number = raw.count("\n", 0, match.start()) + 1
                    errors.append(f"[Save] {path}:{number}: use SaveRecord for versioned {ref} previews")
            if source in {"ui", "battle"} and re.match(r"(?:↑\s*↓|←\s*→|方向键)\s*(?:[或/]\s*滚轮\s*)?(?:选择|选取|翻页|筛选)", ref):
                number = raw.count("\n", 0, match.start()) + 1
                errors.append(f"[Layout] {path}:{number}: place menu commands on their controls instead of repeating navigation keys")
            if ref in AUTOLOAD_PATHS:
                errors.append(f"[API] {path}: reference the autoload directly instead of {ref}")
            if ref.endswith((".gd", ".tscn")) and ref.startswith(("res://", "./", "../")):
                target = ref[6:] if ref.startswith("res://") else posixpath.join(posixpath.dirname(path), ref)
                dependency(posixpath.normpath(target), raw.count("\n", 0, match.start()) + 1)
        if path not in clean:
            continue
        code = clean[path]
        errors.extend(check_alias_writes(path, code))
        confirms = set()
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
            if source in {"ui", "battle"} and line.strip():
                branch = line.lstrip()
                depth = len(line) - len(branch)
                confirms = {i for i in confirms if i <= depth}
                if not branch.startswith("elif "):
                    confirms.discard(depth)
                if depth in confirms and "GameConstants.ACTION_BOOST_INC" in branch:
                    errors.append(f"[Input] {path}:{number}: handle contextual E before ACTION_INTERACT")
                if branch.startswith(("if ", "elif ")) and "GameConstants.ACTION_INTERACT" in branch:
                    confirms.add(depth)
            if source == "battle" and re.search(r"\.\s*heal_boost\s*\[", line):
                errors.append(f"[Layer] {path}:{number}: preview healing through BattleEngine.recovery_preview")
            if path == "scripts/battle/battle_ui.gd" and re.search(
                    r"\bpressed\s*\.\s*connect\(\s*_(?:click|confirm|cancel|change_boost|page)\b", line):
                errors.append(f"[Input] {path}:{number}: bind recycled battle controls through _bind_command to verify the original press")
            if source in {"ui", "battle"} and re.search(r"\bmouse_entered\s*\.\s*connect\(\s*(?:func\b|_?(?:select|focus|hover|pick|choose)(?:_\w+)?\b)", line):
                errors.append(f"[Input] {path}:{number}: use gui_input with nonzero mouse motion for selection")
            if source in {"main", "ui", "world", "battle"} and re.search(
                    r'(?<![.\w])(?:ResourceLoader\.)?load\(\s*(?!""\s*[,)]|\s)|\bResourceLoader\.load_threaded_request\(', line):
                errors.append(f"[IO] {path}:{number}: use DataManager for dynamic visual resources to join pending loads")
            if source != "main" and INPUT_HANDLER.search(line):
                errors.append(f"[Input] {path}:{number}: route global input through scripts/main.gd")
            if source not in {"DataManager", "systems", "editor_io"} and re.search(r"\b(FileAccess|DirAccess|ConfigFile)\b", line):
                errors.append(f"[IO] {path}:{number}: file access belongs in DataManager, systems or editor_io")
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
