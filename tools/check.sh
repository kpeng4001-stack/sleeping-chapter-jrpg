#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "=== [1/3] Static Validation (docs/standards.md) ==="
python3 tools/validate_project.py

echo "=== [2/3] Godot 4.8 Import & Compile Check ==="
IMPORT_LOG="$(godot --headless --path "$ROOT_DIR" --import --quit 2>&1)"
echo "$IMPORT_LOG"
if echo "$IMPORT_LOG" | grep -qiE "SCRIPT ERROR|Parse Error|ERROR:|WARNING:"; then
  echo "Godot import/compile reported errors or warnings!"
  exit 1
fi

echo "=== [3/3] Godot 4.8 Automated Runtime Test Suite ==="
TEST_LOG="$(godot --headless --path "$ROOT_DIR" res://tests/test_runner.tscn 2>&1)"
echo "$TEST_LOG"
if echo "$TEST_LOG" | grep -qiE "SCRIPT ERROR|TEST FAIL|ERROR:|WARNING:"; then
  echo "Godot runtime tests reported errors or warnings!"
  exit 1
fi
if ! echo "$TEST_LOG" | grep -q "ALL RUNTIME TESTS PASSED!"; then
  echo "Runtime test runner did not report success!"
  exit 1
fi

echo "=== ALL QUALITY GATES PASSED! ==="
