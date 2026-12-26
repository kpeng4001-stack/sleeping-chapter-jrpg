set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "[1/3] Static analysis, lint, type-annotation & zero-comment check..."
python3 tools/validate_project.py

echo "[2/3] Godot 4 headless import & compile warning check..."
IMPORT_LOG="$(mktemp)"
trap 'rm -f "$IMPORT_LOG" "$TEST_LOG"' EXIT
TEST_LOG="$(mktemp)"

godot --headless --path "$ROOT_DIR" --import --quit >"$IMPORT_LOG" 2>&1
if grep -iE '(SCRIPT ERROR|ERROR:|WARNING:|PARSE ERROR)' "$IMPORT_LOG"; then
	echo "Godot import/compile reported errors or warnings!"
	exit 1
fi

echo "[3/3] Godot 4 headless unit, contract & smoke test suite..."
godot --headless --path "$ROOT_DIR" res://tests/test_runner.tscn >"$TEST_LOG" 2>&1
cat "$TEST_LOG"
if grep -iE '(SCRIPT ERROR|ERROR:|WARNING:|PARSE ERROR|TESTS FAILED)' "$TEST_LOG"; then
	echo "Godot headless test suite reported errors or warnings!"
	exit 1
fi

echo "ALL QUALITY GATES PASSED!"
