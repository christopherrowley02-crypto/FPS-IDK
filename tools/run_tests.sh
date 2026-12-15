#!/usr/bin/env bash
# Run the headless test suite. Extra args go to the runner, e.g.:
#   tools/run_tests.sh --filter=frame_stats
#   tools/run_tests.sh --dir=res://tests/unit
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
# Make sure imports and global class names are up to date (needed on a fresh clone).
if [ ! -f .godot/global_script_class_cache.cfg ] || [ -n "$(find src tests data -newer .godot/global_script_class_cache.cfg \( -name '*.gd' -o -name '*.tres' -o -name '*.tscn' \) -print -quit 2>/dev/null)" ]; then
  if ! import_log="$("$GODOT" --headless --path . --import 2>&1)"; then
    echo "$import_log" >&2
    echo "run_tests.sh: asset import failed" >&2
    exit 1
  fi
fi
args=()
for a in "$@"; do args+=("$a"); done
"$GODOT" --headless --path . res://tests/runner/test_runner.tscn -- "${args[@]+"${args[@]}"}"
