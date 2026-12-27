#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
started=$SECONDS
stage="Environment"
limit=${CHECK_TIMEOUT_SECONDS:-180}
echo "=== [1/6] $stage ==="
for tool in python3 git godot timeout tee grep mktemp rm rmdir; do
  command -v "$tool" >/dev/null || { echo "Missing dependency: $tool" >&2; exit 1; }
done
[[ $limit =~ ^[1-9][0-9]*$ ]] || { echo "CHECK_TIMEOUT_SECONDS must be a positive integer" >&2; exit 1; }
logs=$(mktemp -d "${TMPDIR:-/tmp}/game1-check.XXXXXXXX")

finish_check() {
  local status=$?
  if (( status != 0 )); then
    echo "FAILED: $stage (exit $status, total $((SECONDS - started))s). Logs: $logs" >&2
  else
    rm -- "$logs"/*.log
    if [[ -d $logs/user ]]; then rm -r -- "$logs/user"; fi
    rmdir -- "$logs"
  fi
}
trap finish_check EXIT

start_stage() {
  stage="$1"
  stage_start=$SECONDS
  echo "=== $stage ==="
}

end_stage() {
  echo "PASS: $stage ($((SECONDS - stage_start))s)"
}

run_logged() {
  local log=$1
  shift
  timeout -k 5s "${limit}s" "$@" 2>&1 | tee "$log" || {
    local status=$?
    if (( status == 124 || status == 137 )); then
      echo "Timeout or forced termination (limit ${limit}s): $*" >&2
    fi
    return "$status"
  }
}

run_godot() {
  local log=$1
  shift
  run_logged "$log" godot --headless --path "$ROOT_DIR" "$@"
  if grep -aiE 'SCRIPT ERROR|Parse Error|Unicode parsing error|TEST FAIL|ERROR:|WARNING:' "$log" >/dev/null; then
    echo "Godot reported errors or warnings" >&2
    return 1
  elif (( $? != 1 )); then
    echo "Cannot scan $log" >&2
    return 1
  fi
}

stage_start=$started
run_logged "$logs/python.log" python3 -B -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else "Expected Python 3.10+")'
run_logged "$logs/version.log" godot --version
grep -aEq '^4\.8([.-]|$)' "$logs/version.log" || { echo "Expected Godot 4.8.x" >&2; exit 1; }
end_stage

start_stage "[2/6] Static validation"
run_logged "$logs/static.log" python3 -B tools/validate_project.py
end_stage

start_stage "[3/6] Resources, Git, test registration and gate regressions"
run_logged "$logs/integrity.log" python3 -B tools/check_integrity.py
run_logged "$logs/regression.log" python3 -B tools/run_tests.py
end_stage

start_stage "[4/6] Godot import and compile"
run_godot "$logs/import.log" --import --quit
shopt -s globstar nullglob
for script in tools/art/**/*.gd; do
  echo "Checking $script"
  run_godot "$logs/${script//\//_}.log" --check-only --script "$script"
done
shopt -u globstar nullglob
end_stage

start_stage "[5/6] Godot runtime tests"
export XDG_DATA_HOME="$logs/user"
run_godot "$logs/runtime.log" res://tests/test_runner.tscn
[[ $(grep -aFxc 'ALL RUNTIME TESTS PASSED!' "$logs/runtime.log") == 1 ]] || {
  echo "Runtime test runner did not report success exactly once!" >&2
  exit 1
}
end_stage

start_stage "[6/6] Verify executed suites"
run_logged "$logs/suites.log" python3 -B tools/check_integrity.py "$logs/runtime.log"
end_stage
echo "Total time: $((SECONDS - started))s"
echo "=== ALL QUALITY GATES PASSED! ==="
