"""Exercise the parallel task workflow in disposable real Git repositories."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


class TaskWorkflow(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.main = Path(folder.name) / "game"
        self.main.mkdir()
        self.task = self.main.parent / "game-ai-one"
        self.git(self.main, "init", "-b", "main")
        self.git(self.main, "config", "user.name", "Test")
        self.git(self.main, "config", "user.email", "test@example.org")
        self.git(self.main, "config", "commit.gpgsign", "false")
        tools = self.main / "tools"
        tools.mkdir()
        shutil.copy(Path(__file__).resolve().parents[1] / "task.py", tools)
        gate = tools / "check.sh"
        gate.write_text("#!/bin/sh\n[ ! -f reject ]\n")
        gate.chmod(0o755)
        (self.main / ".gitignore").write_text("ignored/\n")
        self.commit(self.main, "base", "base")

    def git(self, root, *args):
        return subprocess.check_output(["git", *args], cwd=root, text=True, stderr=subprocess.STDOUT).strip()

    def commit(self, root, name, value):
        (root / name).write_text(value)
        self.git(root, "add", ".")
        self.git(root, "commit", "-m", value)

    def run_task(self, *args, success=True, cwd=None):
        result = subprocess.run([sys.executable, "-B", "tools/task.py", *args], cwd=cwd or self.main,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        self.assertEqual(result.returncode == 0, success, result.stdout)
        return result.stdout

    def test_start_shows_local_changes_and_commit_lists_staged_files_before_gate(self):
        (self.main / "local.txt").touch()
        self.assertIn("local.txt", self.run_task("start", "one"))
        self.assertFalse((self.task / "local.txt").exists())
        (self.task / "reject").touch()
        self.git(self.task, "add", "reject")
        output = self.run_task("commit", "blocked", cwd=self.task, success=False)
        self.assertIn("A\treject", output)
        self.assertNotIn("local.txt", output)

    def test_parallel_tasks_merge_latest_main_preserving_local_work(self):
        (self.main / "base").write_text("in progress")
        (self.main / "staged").write_text("local")
        self.git(self.main, "add", "staged")
        self.run_task("start", "one")
        self.run_task("start", "two")
        self.assertEqual((self.task / "base").read_text(), "base")
        (self.task / "first").write_text("one")
        self.git(self.task, "add", "first")
        self.run_task("commit", "first task", cwd=self.task)
        self.commit(self.main.parent / "game-ai-two", "second", "two")
        jobs = [subprocess.Popen([sys.executable, "-B", "tools/task.py", "finish", name], cwd=self.main,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
                for name in ("two", "one")]
        results = [(job.communicate(timeout=30)[0], job.returncode) for job in jobs]
        for output, code in results:
            self.assertEqual(code, 0, output)
        self.assertEqual(self.git(self.main, "diff", "--cached", "--name-only"), "staged")
        self.assertFalse(self.task.exists())
        self.assertFalse((self.main.parent / "game-ai-two").exists())
        self.assertEqual((self.main / "base").read_text(), "in progress")
        self.assertEqual((self.main / "first").read_text(), "one")
        self.assertEqual((self.main / "second").read_text(), "two")
        self.assertEqual(self.git(self.main, "branch", "--list"), "* main")
        self.assertEqual(self.git(self.main, "worktree", "list").count("[main]"), 1)

    def test_reject_dirty_task_and_overlapping_main_change(self):
        self.run_task("start", "one")
        self.commit(self.task, "base", "new")
        (self.task / "scratch").write_text("keep")
        self.run_task("finish", "one", success=False)
        (self.task / "scratch").unlink()
        (self.main / "base").write_text("keep")
        self.run_task("finish", "one", success=False)
        self.assertEqual((self.main / "base").read_text(), "keep")
        self.assertEqual((self.task / "base").read_text(), "new")

    def test_gate_fails_before_commit_and_on_combined_state(self):
        self.run_task("start", "one")
        (self.task / "reject").touch()
        self.git(self.task, "add", "reject")
        self.run_task("commit", "bad", cwd=self.task, success=False)
        self.assertEqual(self.git(self.task, "rev-parse", "HEAD"), self.git(self.main, "rev-parse", "HEAD"))
        self.commit(self.task, "reject", "bad")
        self.run_task("finish", "one", success=False)
        self.assertFalse((self.main / "reject").exists())
        self.assertTrue((self.task / "reject").exists())
        self.assertEqual(self.git(self.main, "worktree", "list").count("\n"), 1)

    def test_conflict_retains_both_branches(self):
        self.run_task("start", "one")
        self.commit(self.task, "base", "new")
        self.commit(self.main, "base", "other")
        self.run_task("finish", "one", success=False)
        self.assertEqual((self.main / "base").read_text(), "other")
        self.assertEqual((self.task / "base").read_text(), "new")
        self.assertFalse(self.git(self.task, "status", "--porcelain"))

    def test_reject_wrong_workspace_and_duplicate_task(self):
        self.run_task("start", "../bad", success=False)
        self.run_task("commit", "main", success=False)
        self.run_task("start", "one")
        self.run_task("start", "one", success=False)
        self.commit(self.task, "work", "new")
        (self.task / "ignored").mkdir()
        (self.task / "ignored/private").touch()
        self.run_task("finish", "one", success=False)
        self.assertTrue((self.task / "ignored/private").exists())
