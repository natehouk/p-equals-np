#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-run}" in
  run|--dry-run|discover) ;;
  *) exit 2 ;;
esac
exec 9<.
flock -n 9
export CARGO_TARGET_DIR="$PWD/target"
mkdir -p target/tmp
export TMPDIR="$PWD/target/tmp"
cargo build --locked --release
ulimit -v 524288
ulimit -t 120
exec timeout --kill-after=5s 240s target/release/engine "${1:-run}"
