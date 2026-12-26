#!/usr/bin/env python3
"""Check Godot metadata and compare test discovery with registration and execution."""

from collections import Counter
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
METADATA = {
    ".gd": ".uid", ".gdshader": ".uid", ".gdshaderinc": ".uid",
    ".png": ".import", ".svg": ".import", ".wav": ".import", ".ogg": ".import",
    ".ttf": ".import", ".otf": ".import",
}


def project_files(root: Path) -> set[str]:
    files = set()
    for base, dirs, names in os.walk(root):
        dirs[:] = [d for d in dirs if not d.startswith(".") and not (Path(base) / d / ".gdignore").exists()]
        files.update((Path(base) / name).relative_to(root).as_posix() for name in names)
    return files


def check_metadata(root: Path, files: set[str], tracked: set[str]) -> list[str]:
    errors = []
    uids = {}
    for name in sorted(files):
        ext = Path(name).suffix.lower()
        if ext in METADATA:
            expected = name + METADATA[ext]
            if expected not in files:
                errors.append(f"Missing {expected} (import the project in Godot first)")
            continue
        if ext not in (".uid", ".import"):
            continue
        source = name[:-len(ext)]
        if source not in files:
            errors.append(f"Orphan metadata: {name}")
            continue
        if (name in tracked) != (source in tracked):
            errors.append(f"Git tracks only one of {source} and {name}")
        elif name not in tracked:
            errors.append(f"Git must track both {source} and {name}")
        text = (root / name).read_text(encoding="utf-8")
        if ext == ".import":
            if f'source_file="res://{source}"' not in text.splitlines():
                errors.append(f"Incorrect source_file in {name}")
            match = re.search(r'^uid="(uid://[a-z0-9]+)"$', text, re.MULTILINE)
        else:
            match = re.fullmatch(r"(uid://[a-z0-9]+)", text.strip())
        if not match:
            errors.append(f"Missing or invalid UID in {name}")
        elif match[1] in uids:
            errors.append(f"Duplicate {match[1]} in {name} and {uids[match[1]]}")
        else:
            uids[match[1]] = name
    return errors


def check_suites(root: Path, files: set[str], log: Path | None = None) -> list[str]:
    runner = "tests/test_runner.gd"
    expected = {f"res://{p}" for p in files if p.startswith("tests/")
                and Path(p).match("test_*.gd") and p != runner}
    if not expected:
        return ["No test suites found"]
    errors = []
    if log is None:
        text = (root / runner).read_text(encoding="utf-8")
        preloads = re.findall(r"""(?m)^[ \t]*await\s+_run_suite\(\s*preload\(\s*["'](res://tests/[^"']+\.gd)["']\s*\)""", text)
        actual = Counter(path for path in preloads if Path(path).match("test_*.gd"))
        phase = "registered"
    else:
        text = log.read_text(encoding="utf-8", errors="replace")
        actual = Counter(re.findall(r"^SUITE FINISHED: (res://tests/.+\.gd)$", text, re.MULTILINE))
        counts = Counter(re.findall(r"^SUITE ASSERTIONS: (res://tests/.+\.gd) [1-9]\d*$", text, re.MULTILINE))
        for name in sorted(expected | counts.keys()):
            if counts[name] != int(name in expected):
                errors.append(f"{name}: expected one positive assertion count, got {counts[name]}")
        phase = "finished"
    errors += [f"{name}: {phase} {actual[name]} times, expected {int(name in expected)}"
              for name in sorted(expected | actual.keys()) if actual[name] != int(name in expected)]
    if not errors:
        print(f"Test suites {phase}: {len(expected)}")
    return errors


def main() -> int:
    files = project_files(ROOT)
    log = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    errors = check_suites(ROOT, files, log)
    if log is None:
        index = subprocess.check_output(["git", "--no-optional-locks", "ls-files", "--cached", "-z"], cwd=ROOT)
        errors += check_metadata(ROOT, files, set(os.fsdecode(index).split("\0")))
    for error in errors:
        print(f"[Integrity] {error}", file=sys.stderr)
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(main())
