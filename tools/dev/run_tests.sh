#!/bin/bash
# Runs the test files in parallel (one Godot per file, JOBS at a time, default 3) and sums up.
# Usage: tools/dev/run_tests.sh [name filter]
cd "$(dirname "$0")/../.." || exit 1
out=$(mktemp -d)
ls tests/unit/test_*.gd tests/integration/test_*.gd | grep -- "${1:-}" | xargs -P "${JOBS:-3}" -I{} bash -c '
	n=$(basename {} .gd); godot --headless --path . --script res://tests/runner.gd -- "$n.gd" > "$0/$n.log" 2>&1 || echo "$n" >> "$0/failed"' "$out"
grep -hE "^FAIL|^ERROR: FAIL|SCRIPT ERROR" "$out"/*.log
grep -h "^Results" "$out"/*.log | awk '{p+=$2; f+=$4} END {print "Results: " p " passed, " f " failed"}'
if [ -e "$out/failed" ]; then echo "failed files: $(tr '\n' ' ' < "$out/failed") (logs in $out)"; exit 1; fi
