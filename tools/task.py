"""Local AI tasks: isolated worktrees, checked commits and serialized integration."""
import argparse
import fcntl
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path.cwd()
SLUG = r"[a-z0-9]+(?:-[a-z0-9]+)*"


def git(root, *args):
    return subprocess.check_output(["git", *args], cwd=root, text=True).rstrip("\n")


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def primary(main):
    require(ROOT == main and git(main, "branch", "--show-current") == "main",
            "Run start/finish from the main checkout on main.")
    for marker in ("MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD", "rebase-merge", "rebase-apply", "sequencer"):
        require(not (main / ".git" / marker).exists(), f"main has an operation in progress: {marker}")


def location(main, name):
    require(re.fullmatch(SLUG, name), "Use a unique lower-case task name, e.g. town-shop.")
    return main.with_name(f"{main.name}-ai-{name}")


def verify_task(main, path, branch):
    require((path / ".git").is_file() and not path.is_symlink()
            and Path(git(path, "rev-parse", "--path-format=absolute", "--git-common-dir")) == main / ".git"
            and git(path, "branch", "--show-current") == branch, f"Expected {branch} at {path}")


def check_main_changes(main, candidate):
    changes = set(git(candidate, "diff", "--cached", "--no-renames", "--name-only", "-z").split("\0"))
    local = set()
    for args in (("diff", "HEAD"), ("diff", "--cached")):
        local.update(git(main, *args, "--no-renames", "--name-only", "-z").split("\0"))
    local.update(git(main, "ls-files", "--others", "--exclude-standard", "-z").split("\0"))
    overlap = sorted((changes & local) - {""})
    require(not overlap, f"Uncommitted main changes overlap this task: {overlap}")


def checked_tree(path):
    tree = git(path, "write-tree")
    require(tree != git(path, "rev-parse", "HEAD^{tree}"), "No staged changes to validate.")
    print(git(path, "diff", "--cached", "--name-status"), flush=True)
    git(path, "diff", "--cached", "--check")

    def require_staged_only():
        require(not git(path, "diff", "--name-only") and not git(path, "ls-files", "--others", "--exclude-standard"),
                f"Unstaged or untracked files. Review git status in {path}.")

    require_staged_only()
    subprocess.run(["./tools/check.sh"], cwd=path, check=True)
    require_staged_only()
    require(tree == git(path, "write-tree"), "Index changed during checks. Review and retry.")
    return tree


def commit(main, message):
    branch = git(ROOT, "branch", "--show-current")
    require(branch.startswith("ai/") and ROOT == location(main, branch[3:]), "Commit in the task worktree.")
    verify_task(main, ROOT, branch)
    checked_tree(ROOT)
    print(git(ROOT, "commit", "-m", message))


def clean_task(main, path, branch, tip):
    verify_task(main, path, branch)
    require(git(path, "rev-parse", "HEAD") == tip, "Task advanced. Retry finish.")
    require(not git(path, "status", "--porcelain"), f"Uncommitted task files in {path}.")
    ignored = git(path, "ls-files", "--others", "--ignored", "--exclude-standard", "-z")
    for name in filter(None, ignored.split("\0")):
        require(name.startswith(".godot/") or "__pycache__" in Path(name).parts and name.endswith(".pyc"),
                f"Review ignored file before removing task: {name}")


def integrate(main, path, branch, tip):
    base = git(main, "rev-parse", "HEAD")
    if git(main, "merge-base", base, tip) == tip:
        return
    # Only the disposable checkout receives a merge in progress, including conflict markers.
    with tempfile.TemporaryDirectory(prefix="game1-merge-") as temp:
        candidate = Path(temp) / "game"
        git(main, "worktree", "add", "--detach", str(candidate), base)
        try:
            subprocess.run(["git", "merge", "--no-ff", "--no-commit", tip], cwd=candidate, check=True)
            check_main_changes(main, candidate)
            tree = checked_tree(candidate)
            print(git(candidate, "commit", "-m", f"Merge {branch} into main"))
            result = git(candidate, "rev-parse", "HEAD")
            require(git(candidate, "rev-parse", "HEAD^{tree}") == tree, "Checked tree changed.")
            clean_task(main, path, branch, tip)
            primary(main)
            require(git(main, "rev-parse", "HEAD") == base, "main advanced. Retry finish.")
            print(git(main, "merge", "--ff-only", "--no-overwrite-ignore", result))
        finally:
            git(main, "worktree", "remove", "--force", str(candidate))


def workflow(action, value):
    common = Path(git(ROOT, "rev-parse", "--path-format=absolute", "--git-common-dir"))
    main = common.parent
    if action == "commit":
        return commit(main, value)
    primary(main)
    path = location(main, value)
    branch = f"ai/{value}"
    if action == "start":
        require(not path.exists(), f"Task directory already exists: {path}")
        local = git(main, "status", "--short")
        if local:
            print(f"Local changes excluded from this task:\n{local}", file=sys.stderr)
        git(main, "worktree", "add", "-b", branch, str(path), "refs/heads/main")
        print(path)
        return
    with (common / "ai-finish.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        primary(main)
        tip = git(main, "rev-parse", "--verify", f"refs/heads/{branch}")
        clean_task(main, path, branch, tip)
        integrate(main, path, branch, tip)
        clean_task(main, path, branch, tip)
        require(git(main, "merge-base", "main", tip) == tip, "Task was not merged.")
        git(main, "worktree", "remove", str(path))
        print(git(main, "branch", "-d", branch))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("start", "commit", "finish"))
    parser.add_argument("value", help="task slug for start/finish, or commit message for commit")
    args = parser.parse_args()
    try:
        workflow(args.action, args.value)
    except (OSError, subprocess.CalledProcessError) as error:
        if isinstance(error, subprocess.CalledProcessError) and error.stdout:
            print(error.stdout, file=sys.stderr)
        sys.exit(str(error))
