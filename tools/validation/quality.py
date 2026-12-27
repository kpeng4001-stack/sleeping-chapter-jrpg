"""Small, source-located checks supplementing Godot's parser and type checker."""
import ast
from collections import Counter
from dataclasses import dataclass, field
from pathlib import Path
import re

from .architecture import STRING

SECRET = re.compile(r"(?:^|_)(?:password|passwd|api_?key|access_?token|private_?key|client_?secret|secret_?key|secret|auth_?token)$", re.I)
DYNAMIC = re.compile(r"\b(?:eval|exec|str_to_var_with_objects|bytes_to_var_with_objects)\s*\(")
# Only flag simple unbounded repetition inside another unbounded repetition.
NESTED_REPEAT = re.compile(r"\((?:\?:)?(?:\.\*|\.\+|\w+[+*]|\[[^\]]+\][+*]|\\[wds][+*])\)[+*]")
LEGACY = re.compile(r"\b(?:KinematicBody[23]D|Spatial|Pool\w+Array|PackedScene\.instance)\b|"
                    r"\b(?:yield|instance|setget|move_and_slide_with_snap)\s*\(|\b(?:File|Directory)\.new\(")
EXPENSIVE = re.compile(r"\b(?:load|FileAccess\.open|RegEx\.new|get_nodes_in_group|find_child|JSON\.parse_string)\(")
LOOKUP = re.compile(r'(?:[\w$]+\.)?get_node\([^()]*\)')
COMPARE = re.compile(r"(?:==|!=)\s*-?\d+\.\d+\b|\b\d+\.\d+\s*(?:==|!=)")
ASSIGN = re.compile(r"^(?:const |var )?(\w+)\s*(?::\s*(\w*)\s*)?=\s*(.+)$")
STYLE = re.compile(r"[,](?=[^\s\]\)}])|:(?=[^\s=])|(?<![\s=<>!:*+^/&|%-])=(?!=)|=(?![=\s]|$)")
OPERATOR = re.compile(r"(?<!\s)(?:==|!=|\+=|-=|:=|<=|>=|->)|(?:==|!=|\+=|-=|:=|<=|>=|->)(?!\s)|"
                      r"(?<=[\w\]\)])(?:\+|-|\*|/)(?=[\w\(])")
UNSAFE_CHAIN = re.compile(r"\b(?:get_node_or_null|get_first_node_in_group|weakref\([^)]*\)\.get_ref)\([^()]*\)\s*\.")
MENU_ACTIONS = {
    "scripts/ui/save_menu.gd": {"_activate", "_accept", "_select", "_switch", "_cancel", "_new_prompt", "_title_prompt"},
    "scripts/ui/title_screen.gd": {"_activate", "_ask_quit"},
    "scripts/ui/shop_menu.gd": {"_activate", "_row_pressed", "_change_target"},
    "scripts/ui/book_reader_ui.gd": {"_on_detail_action", "_change_diner"},
    "scripts/ui/party_panel.gd": {"_act", "_refund"},
}
SHORT_PRESS = re.compile(
    r"^\t*Input\.action_press\([^\n]+\)\s*\n\t*await (?:get_tree\(\)|\w+)\.physics_frame\s*\n"
    r"\t*(?:Input\.action_release|release)\(", re.M)


@dataclass
class Block:
    depth: int
    line: int
    loop: bool
    needs_exit: bool
    lookups: set[str] = field(default_factory=set)


def bad_literal(kind: str, value: str) -> bool:
    if not kind or kind == "Variant":
        return False
    if value == "null":
        return kind in {"bool", "int", "float", "String", "StringName", "Array", "Dictionary", "Vector2", "Vector2i", "Vector3", "Color"}
    if value in {"true", "false"}:
        return kind in {"int", "float", "String"}
    if value == '""':
        return kind in {"int", "float", "bool"}
    if re.fullmatch(r"-?\d+(?:\.\d+)?", value):
        return kind in {"bool", "String"} or (kind == "int" and "." in value)
    return False


def line_checks(path: str, number: int, raw: str, line: str, indent: str) -> list[str]:
    errors = []

    def fail(message: str) -> None:
        errors.append(f"{path}:{number}: {message}")

    operators = re.sub(r"\$[\w/]+", "", line)
    if " " in indent or ";" in line or STYLE.search(line) or OPERATOR.search(operators):
        fail("use tab indentation, spaces after separators and around assignment, no semicolons")
    for what, name in re.findall(r"\b(class_name|func|var|signal|enum|const)\s+(\w+)", line):
        style = r"_?[a-z][a-z0-9_]*"
        if what in {"class_name", "enum"} or (what == "const" and re.search(r"= (?:preload\(|GameConstants\.[A-Z][a-z])", line)):
            style = r"[A-Z][a-zA-Z0-9]*"
            if what == "const" and name.isupper():
                continue
        elif what == "const":
            style = r"_?[A-Z][A-Z0-9_]*"
        if not re.fullmatch(style, name):
            fail(f"inconsistent {what} naming: {name}")
    if match := ASSIGN.fullmatch(line):
        name, kind, value = match.groups()
        if SECRET.search(name) and value == '""' and any(len(m[0]) > 2 for m in STRING.finditer(raw)):
            fail("[Security] embedded credential, use external configuration")
        if bad_literal(kind, value):
            fail(f"[Type] incompatible literal for {kind} {name}")
    if DYNAMIC.search(line) or "Expression.new(" in line:
        fail("[Security] dynamic code execution or object deserialization")
    if ".compile(" in line and any(NESTED_REPEAT.search(m[0]) for m in STRING.finditer(raw)):
        fail("[Security] nested unbounded regex repetition")
    if LEGACY.search(line):
        fail("legacy Godot API, use the Godot 4 equivalent")
    if UNSAFE_CHAIN.search(line):
        fail("[Type] check nullable lookup before accessing a member")
    if path in MENU_ACTIONS:
        callback = re.search(r"\.pressed\.connect\(\s*(?:self\.)?(\w+)", line)
        if callback and callback[1] in MENU_ACTIONS[path]:
            fail("route reused action buttons through MenuCommands to reject stale releases")
    return errors


def detached_children(path: str, code: str) -> list[str]:
    errors = []
    fields = {}
    constructor = False
    for line, text in enumerate(code.splitlines(), 1):
        if text and not text[0].isspace():
            constructor = text.startswith("func _init(")
            if field := re.fullmatch(r"var (\w+)\s*(?::\s*\w*\s*)?=\s*\w+\.new\(\)", text):
                fields[field[1]] = line
        elif match := re.search(r"\badd_child\(\s*(\w+)\s*[,)]", text):
            declaration = fields.pop(match[1], None)
            if declaration and not constructor:
                errors.append(f"{path}:{declaration}: orphan when freed before ready, use @onready or attach {match[1]} in _init")
    return errors


def gd(path: str, text: str) -> list[str]:
    errors = []
    stack: list[Block] = []
    runtime = not path.startswith(("tests/", "tools/art/"))
    floats: dict[str, int] = {}
    detached: dict[str, int] = {}
    drained = False
    clean = STRING.sub(lambda m: '""' + '\n' * m[0].count('\n'), text)
    if runtime:
        errors.extend(detached_children(path, clean))
    if path.startswith("tests/"):
        for match in SHORT_PRESS.finditer(clean):
            number = clean.count("\n", 0, match.start()) + 1
            errors.append(f"{path}:{number}: release simulated movement after a full physics step")
    for number, (raw, masked) in enumerate(zip(text.splitlines(), clean.splitlines()), 1):
        line = masked.strip()
        if not line:
            continue
        depth = len(masked) - len(masked.lstrip())

        def fail(message: str) -> None:
            errors.append(f"{path}:{number}: {message}")

        while stack and stack[-1].depth >= depth:
            block = stack.pop()
            if block.needs_exit:
                errors.append(f"{path}:{block.line}: unconditional loop has no exit or suspension")
        errors.extend(line_checks(path, number, raw, line, masked[:depth]))
        if runtime and re.match(r"(?:\w+\.)*(?:store_string|store_buffer|store_line|reload_all)\(", line):
            fail("check the write or reload result before continuing")
        if path.startswith("scripts/"):
            if not depth:
                drained = False
            if depth == 1 and re.fullmatch(r"await \w+\.drain\(\)", line):
                drained = True
            if re.search(r"\bget_tree\(\)\.quit\(", line) and (path != "scripts/main.gd" or not drained):
                fail("request shutdown through Main and await audio release before quitting")
        if runtime:
            detached = {key: level for key, level in detached.items() if level <= depth}
            if depth and (button := re.match(r"var (\w+)(?:\s*:\s*Button\s*=|\s*:=)\s*Button\.new\(\)", line)):
                detached[button[1]] = depth
            if mounted := re.search(r"\badd_child\(\s*(\w+)\s*[,)]", line):
                detached.pop(mounted[1], None)
            caption = re.match(r"(\w+)\.(?:text\s*=(?!=)|set_text\()", line)
            if caption and caption[1] in detached:
                fail("add the button to its parent to inherit the theme before assigning text")
        floats = {key: level for key, level in floats.items() if level <= depth}
        if line.startswith(("func ", "static func ")):
            for param in re.findall(r"[(,]\s*(\w+)\s*:\s*float\b", line):
                floats[param] = depth + 1
        if declaration := re.match(r"(?:var|for) (\w+):\s*float\b", line):
            floats[declaration[1]] = depth + int(line.startswith("for "))
        compared = re.findall(r"(?<![.\w])(\w+)\s*(?:==|!=)|(?:==|!=)\s*(\w+)\b(?![.(])", line)
        if runtime and (COMPARE.search(line) or any((a or b) in floats for a, b in compared)):
            fail("float equality, use is_equal_approx or is_zero_approx")
        loops = [block for block in stack if block.loop]
        if loops:
            if line == "break":
                loops[-1].needs_exit = False
            if re.match(r"(?:return|await)\b", line):
                for loop in loops:
                    loop.needs_exit = False
            if runtime and EXPENSIVE.search(line):
                fail("expensive operation in loop, move it out or use a cache")
            for lookup in LOOKUP.findall(raw) if runtime and "get_node(" in line else ():
                if lookup in loops[-1].lookups:
                    fail("repeated node lookup in loop, cache the reference")
                loops[-1].lookups.add(lookup)
        if re.match(r"(?:if|elif|match|for|while)\b", line) and line.endswith(":"):
            stack.append(Block(depth, number, line.startswith(("for ", "while ")),
                               bool(re.fullmatch(r"while\s+\(?(?:true|1)\)?:", line))))
            if runtime and len(stack) == 5:
                fail("control flow nesting exceeds four levels, extract a helper or use an early return")
    errors.extend(f"{path}:{b.line}: unconditional loop has no exit or suspension" for b in stack if b.needs_exit)
    return errors


def python(path: str, text: str) -> list[str]:
    errors = []
    try:
        tree = ast.parse(text, filename=path)
    except SyntaxError as exc:
        return [f"{path}:{exc.lineno}: {exc.msg}"]
    for node in ast.walk(tree):
        message = ""
        if isinstance(node, (ast.Assign, ast.AnnAssign)) and isinstance(node.value, ast.Constant):
            targets = node.targets if isinstance(node, ast.Assign) else [node.target]
            if isinstance(node.value.value, (bytes, str)) and node.value.value and any(
                    SECRET.search(ast.unparse(t)) for t in targets):
                message = "embedded credential"
        elif isinstance(node, ast.Call):
            name = ast.unparse(node.func)
            if name in {"eval", "exec", "builtins.eval", "builtins.exec"}:
                message = "dynamic code execution"
            if name.startswith("re.") and node.args and isinstance(node.args[0], ast.Constant):
                if NESTED_REPEAT.search(str(node.args[0].value)):
                    message = "nested unbounded regex repetition"
        if message:
            errors.append(f"{path}:{node.lineno}: [Security] {message}")
    return errors


def check_project(root: Path, files: set[str]) -> list[str]:
    errors = []
    uses = Counter()
    constants = {}
    routes = Counter()
    owners = Counter()
    names = {p for p in files if p.endswith(".gd")}
    names.update(p.relative_to(root).as_posix() for p in (root / "tools/art").rglob("*.gd"))
    for path in sorted(names):
        text = (root / path).read_text(encoding="utf8")
        errors.extend(gd(path, text))
        clean = STRING.sub('""', text)
        if path == "scripts/core/constants.gd":
            constants = {m[1]: clean.count("\n", 0, m.start()) + 1 for m in re.finditer(r"^const (\w+)", clean, re.M)}
            uses.update(re.findall(r"\b\w+\b", clean))
        elif not path.startswith(("tests/", "tools/")):
            uses.update(re.findall(r"\bGameConstants\s*\.\s*(\w+)", clean))
            events = re.findall(r"\bEventBus\.(\w+)\.(emit|connect)\(", clean)
            routes.update(events)
            if not path.startswith("map_editor/"):
                owners.update(name for name, action in events if action == "connect")
    if "autoload/event_bus.gd" in names:
        bus = (root / "autoload/event_bus.gd").read_text(encoding="utf8")
        for signal in re.findall(r"^signal (\w+)", bus, re.M):
            if not routes[signal, "emit"] or not routes[signal, "connect"]:
                errors.append(f"autoload/event_bus.gd: {signal} needs a sender and listener")
            if signal.endswith("_requested") and signal != "toast_requested" and owners[signal] != 1:
                errors.append(f"autoload/event_bus.gd: {signal} needs one game listener, observed {owners[signal]}")
    for key, line in constants.items():
        # The action list is consumed by the schema parity test.
        if uses[key] == 1 and key != "VALID_EFFECT_TYPES":
            errors.append(f"scripts/core/constants.gd:{line}: unused GameConstants.{key}")
    for file in sorted((root / "tools").rglob("*.py")):
        errors.extend(python(file.relative_to(root).as_posix(), file.read_text(encoding="utf8")))
    return errors
