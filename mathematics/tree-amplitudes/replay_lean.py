"""Rebuild the proof modules in an empty directory and compare printed dependencies."""
from difflib import unified_diff
from os import environ
from pathlib import Path
from subprocess import run, PIPE, STDOUT
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent


def replay():
    with TemporaryDirectory(dir=ROOT) as folder:
        env = dict(environ, LEAN_PATH=folder)
        for log, modules in [
            ("axioms.txt", ["Verify"]),
            ("general-axioms.txt", ["Global", "Path", "Sharp", "Colors"]),
        ]:
            observed = ""
            for name in modules:
                print("Checking", name, flush=True)
                result = run(["lean", "-j1", "-o", str(Path(folder)/(name+".olean")),
                              name+".lean"], cwd=ROOT, env=env, text=True,
                             stdout=PIPE, stderr=STDOUT)
                print(result.stdout, end="", flush=True)
                result.check_returncode()
                observed += result.stdout
            expected = (ROOT/log).read_text()
            if observed != expected:
                raise SystemExit("".join(unified_diff(expected.splitlines(True),
                                                       observed.splitlines(True),
                                                       log, "replay")))


if __name__ == "__main__":
    replay()
