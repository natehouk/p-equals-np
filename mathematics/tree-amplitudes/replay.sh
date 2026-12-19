#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python3 verify.py
lean --version
python3 replay_lean.py
(
  cd order-ten
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  cp check.py tests.py corners.py "$work/"
  (cd "$work" && python3 -I -B check.py > results.txt &&
    python3 -B tests.py > tests.txt && python3 -I -B corners.py > corners.txt)
  diff -u -I '^elapsed seconds ' results.txt "$work/results.txt"
  diff -u tests.txt "$work/tests.txt"
  diff -u corners.txt "$work/corners.txt"
  tail -1 "$work/results.txt"
)
