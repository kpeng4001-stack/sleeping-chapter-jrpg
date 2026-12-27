"""Regression tests for the shell gate using isolated executables and fixtures."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
import check_integrity as integrity


class GateTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = root = Path(tmp.name)
        (root / "tools/tests").mkdir(parents=True)
        (root / "tests").mkdir()
        for name in ("check.sh", "check_integrity.py", "run_tests.py"):
            shutil.copy2(TOOLS / name, root / "tools" / name)
        (root / "tools/validate_project.py").write_text('print("Static fixture")\n')
        (root / "tools/tests/test_fixture.py").write_text(
            "import unittest\nclass Fixture(unittest.TestCase):\n    def test_ok(self): self.assertEqual(1 + 1, 2)\n")
        (root / "tests/test_runner.gd").write_text('await _run_suite(preload("res://tests/test_sample.gd"), [_assert_true])\n')
        (root / "tests/test_runner.gd.uid").write_text("uid://runner\n")
        (root / "tests/test_sample.gd").touch()
        (root / "tests/test_sample.gd.uid").write_text("uid://sample\n")
        (root / "git").write_text("#!/bin/sh\nprintf '%s\\0' tests/*.gd tests/*.gd.uid\n")
        (root / "godot").write_text("""#!/bin/bash
if [[ $1 == --version ]]; then
  echo "${VERSION_FIXTURE:-4.8.stable.official}"
elif [[ $* == *--check-only* ]]; then
  echo "Checking $*"
  if [[ $CASE == art_error ]]; then
    echo 'SCRIPT ERROR: art tool' >&2
  fi
elif [[ $* == *--import* ]]; then
  echo 'Import fixture'
  if [[ $CASE == warning ]]; then
    echo 'WARNING: near start' >&2
    printf '%300000s\\n' x
  fi
else
  echo 'runtime fixture' >&2
  case $CASE in
    crash) exit 23 ;;
    timeout) sleep 20 ;;
    script) echo 'SCRIPT ERROR: sample' >&2 ;;
    empty) ASSERTIONS=0 ;;
    no_marker) exit 0 ;;
    skip) echo 'ALL RUNTIME TESTS PASSED!'; exit 0 ;;
  esac
  echo "SUITE ASSERTIONS: res://tests/test_sample.gd ${ASSERTIONS:-1}"
  echo 'SUITE FINISHED: res://tests/test_sample.gd'
  echo 'ALL RUNTIME TESTS PASSED!'
fi
""")
        for name in ("git", "godot"):
            (root / name).chmod(0o700)

    def run_gate(self, case, code, version="4.8.stable.official"):
        env = dict(os.environ, TMPDIR=str(self.root), PATH=f"{self.root}:{os.environ['PATH']}",
                   CASE=case, VERSION_FIXTURE=version, CHECK_TIMEOUT_SECONDS="1" if case == "timeout" else "10")
        result = subprocess.run(["bash", "tools/check.sh"], cwd=self.root, env=env,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=12)
        self.assertEqual(result.returncode, code, result.stdout[-1500:])
        self.assertEqual("ALL QUALITY GATES PASSED!" in result.stdout, code == 0)
        logs = list(self.root.glob("game1-check.*"))
        self.assertEqual(len(logs), int(code != 0))
        if code:
            self.assertIn(str(logs[0]), result.stdout)
        return result.stdout

    def test_success(self):
        self.run_gate("ok", 0, "4.8.1.stable.official")

    def test_static_lint_failure_stops_before_import(self):
        (self.root / "tools/validate_project.py").write_text('raise SystemExit("Lint fixture failed")\n')
        report = self.run_gate("ok", 1)
        self.assertIn("Lint fixture failed", report)
        self.assertNotIn("Import fixture", report)

    def test_offline_art_scripts_compile_without_running(self):
        path = self.root / "tools/art/sample/preview.gd"
        path.parent.mkdir(parents=True)
        (self.root / "tools/.gdignore").touch()
        path.touch()
        self.assertIn("--check-only --script tools/art/sample/preview.gd", self.run_gate("ok", 0))
        self.assertIn("SCRIPT ERROR: art tool", self.run_gate("art_error", 1))

    def test_python_discovery_empty(self):
        (self.root / "tools/tests/test_fixture.py").unlink()
        self.assertIn("No Python tests", self.run_gate("ok", 1))

    def test_python_method_overwritten(self):
        with (self.root / "tools/tests/test_fixture.py").open("a") as fixture:
            fixture.write("    def test_ok(self): self.assertEqual(1 + 1, 2)\n")
        self.assertIn("declared 2, executed 1", self.run_gate("ok", 1))

    def test_python_placeholder(self):
        with (self.root / "tools/tests/test_fixture.py").open("a") as fixture:
            fixture.write("    def test_todo(self): pass\n")
        self.assertIn("empty test method", self.run_gate("ok", 1))

    def test_expected_failure(self):
        with (self.root / "tools/tests/test_fixture.py").open("a") as fixture:
            fixture.write("    @unittest.expectedFailure\n    def test_future(self): self.fail('later')\n")
        self.assertIn("expected failures are forbidden", self.run_gate("ok", 1))

    def test_python_skip(self):
        with (self.root / "tools/tests/test_fixture.py").open("a") as fixture:
            fixture.write("    def test_skip(self): self.skipTest('later')\n")
        self.assertIn("Skipped tests", self.run_gate("ok", 1))

    def test_no_assertions(self):
        self.assertIn("positive assertion count", self.run_gate("empty", 1))

    def test_preload_is_not_registration(self):
        (self.root / "tests/test_runner.gd").write_text('const Demo = preload("res://tests/test_sample.gd")')
        self.assertIn("registered 0 times", self.run_gate("ok", 1))

    def test_wrong_engine(self):
        self.assertIn("Expected Godot", self.run_gate("ok", 1, "4.80.stable"))

    def test_long_log_early_warning(self):
        self.assertIn("WARNING: near start", self.run_gate("warning", 1))

    def test_error_despite_success_marker(self):
        self.assertIn("SCRIPT ERROR", self.run_gate("script", 1))

    def test_exit_status_and_stderr_preserved(self):
        self.assertIn("runtime fixture", self.run_gate("crash", 23))
        log = next(self.root.glob("game1-check.*/runtime.log"))
        self.assertIn("runtime fixture", log.read_text())

    def test_runtime_timeout(self):
        self.assertIn("Timeout", self.run_gate("timeout", 124))

    def test_missing_success_marker(self):
        self.assertIn("did not report success", self.run_gate("no_marker", 1))

    def test_registered_but_skipped(self):
        self.assertIn("finished 0 times", self.run_gate("skip", 1))

    def test_unregistered_suite(self):
        (self.root / "tests/test_runner.gd").write_text("")
        self.assertIn("registered 0 times", self.run_gate("ok", 1))

    def test_metadata(self):
        source = "tests/test_sample.gd"
        sidecar = source + ".uid"
        check = integrity.check_metadata
        self.assertFalse(check(self.root, {source, sidecar}, {source, sidecar}))
        self.assertTrue(check(self.root, {source}, set()))
        self.assertTrue(check(self.root, {sidecar}, set()))
        self.assertTrue(check(self.root, {source, sidecar}, {source}))
        self.assertTrue(check(self.root, {source, sidecar}, set()))
        (self.root / "tests/test_runner.gd.uid").write_text("uid://sample")
        files = integrity.project_files(self.root)
        self.assertTrue(any("Duplicate" in e for e in check(self.root, files, files)))
