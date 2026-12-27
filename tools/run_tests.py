"""Require every declared unittest to execute exactly once and pass normally."""

import ast
from collections import Counter
from pathlib import Path
import sys
import unittest

TESTS = Path(__file__).resolve().parent / "tests"
ASSERTIONS = {method.__code__ for name, method in vars(unittest.TestCase).items()
              if name.startswith("assert") and hasattr(method, "__code__")}


class Result(unittest.TextTestResult):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.executed = Counter()

    def startTest(self, test):
        super().startTest(test)
        self.executed[test.id()] += 1
        self.checked = False
        self.previous_profile = sys.getprofile()
        method = getattr(test, test._testMethodName, None)
        code = getattr(method, "__code__", None)
        active = False

        def record_check(frame, event, arg):
            nonlocal active
            if frame.f_code is code and event in ("call", "return"):
                active = event == "call"
            elif active and event == "call" and frame.f_code in ASSERTIONS and frame.f_locals.get("self") is test:
                self.checked = True
                sys.setprofile(self.previous_profile)

        sys.setprofile(record_check)

    def stopTest(self, test):
        sys.setprofile(self.previous_profile)
        super().stopTest(test)

    def addSuccess(self, test):
        if self.checked:
            super().addSuccess(test)
        else:
            error = AssertionError(f"{test.id()}: no unittest assertion executed")
            self.addFailure(test, (type(error), error, None))


def main() -> int:
    expected = Counter()
    for path in sorted(TESTS.rglob("test*.py")):
        module = ".".join(path.relative_to(TESTS).with_suffix("").parts)
        tree = ast.parse(path.read_text(encoding="utf8"), filename=str(path))
        names = []
        for cls in tree.body:
            if not isinstance(cls, ast.ClassDef):
                continue
            for method in cls.body:
                if not isinstance(method, (ast.FunctionDef, ast.AsyncFunctionDef)) or not method.name.startswith("test"):
                    continue
                name = f"{module}.{cls.name}.{method.name}"
                if all(isinstance(stmt, (ast.Pass, ast.Return)) or
                       (isinstance(stmt, ast.Expr) and isinstance(stmt.value, ast.Constant)) for stmt in method.body):
                    sys.exit(f"{name}: empty test method")
                names.append(name)
        if not names:
            sys.exit(f"{path}: no unittest methods")
        expected.update(names)
    if not expected:
        sys.exit("No Python tests found")
    suite = unittest.defaultTestLoader.discover(str(TESTS))
    result = unittest.TextTestRunner(verbosity=2, resultclass=Result).run(suite)
    failed = not result.wasSuccessful()
    for name in sorted(expected.keys() | result.executed.keys()):
        if expected[name] != 1 or result.executed[name] != 1:
            print(f"{name}: declared {expected[name]}, executed {result.executed[name]}, expected 1 each")
            failed = True
    if result.skipped or result.expectedFailures:
        sys.exit("Skipped tests and expected failures are forbidden")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
