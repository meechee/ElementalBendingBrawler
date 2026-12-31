#!/usr/bin/env bash
# Runs every automated check and refuses to report success unless it is real.
# Godot can exit 0 with a script that did not compile or tests that never
# ran, so this: imports first, loads every script, runs the tests, requires
# the number of tests run to equal the number that exist, and scans the logs
# for engine errors. Every Godot run has a time limit, so a hung engine
# fails the run instead of blocking it.
#
#   tools/run_tests.sh              everything
#   tools/run_tests.sh fighter      only tests whose name contains "fighter"
#
# Time limits in seconds can be changed with IMPORT_TIMEOUT, CHECK_TIMEOUT
# and TEST_TIMEOUT.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LOG_DIR="${LOG_DIR:-build/test-logs}"
FILTER="${1:-}"
IMPORT_TIMEOUT="${IMPORT_TIMEOUT:-600}"
CHECK_TIMEOUT="${CHECK_TIMEOUT:-180}"
TEST_TIMEOUT="${TEST_TIMEOUT:-900}"
mkdir -p "$LOG_DIR"
fail=0

# limited <seconds> <log> <command...>: run with a time limit, 124 on timeout.
# Plain bash so it also works on macOS, which has no `timeout`.
limited() {
  local limit="$1" log="$2"; shift 2
  "$@" > "$log" 2>&1 &
  local pid=$! fifths=0
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$fifths" -ge $((limit * 5)) ]; then
      kill -9 "$pid" 2>/dev/null
      wait "$pid" 2>/dev/null
      echo "TIMEOUT after ${limit}s: $*" >> "$log"
      return 124
    fi
    sleep 0.2
    fifths=$((fifths + 1))
  done
  wait "$pid"
}

echo "== Godot: $("$GODOT" --version)"
want="$(tr -d '[:space:]' < .godot-version)"
case "$("$GODOT" --version)" in
  "$want"*) ;;
  *) echo "!! Expected Godot $want (see .godot-version)"; fail=1 ;;
esac

echo "== Import"
limited "$IMPORT_TIMEOUT" "$LOG_DIR/import.log" "$GODOT" --headless --path . --import
[ $? -ne 124 ] || { echo "!! Import timed out after ${IMPORT_TIMEOUT}s"; fail=1; }

echo "== Load every script, shader, scene and resource"
limited "$CHECK_TIMEOUT" "$LOG_DIR/check.log" "$GODOT" --headless --path . -s tools/check_scripts.gd
[ $? -ne 124 ] || { echo "!! Script check timed out after ${CHECK_TIMEOUT}s"; fail=1; }
grep -E "CHECK" "$LOG_DIR/check.log" || true
grep -qE "^CHECK_RESULT files=[1-9][0-9]* failed=0$" "$LOG_DIR/check.log" || { echo "!! Script check failed"; fail=1; }

echo "== Tests"
expected="$(grep -rhE '^func test_' tests --include='test_*.gd' | wc -l | tr -d ' ')"
if [ -n "$FILTER" ]; then
  limited "$TEST_TIMEOUT" "$LOG_DIR/tests.log" "$GODOT" --headless --path . --fixed-fps 60 -s tests/run_tests.gd -- "$FILTER"
else
  limited "$TEST_TIMEOUT" "$LOG_DIR/tests.log" "$GODOT" --headless --path . --fixed-fps 60 -s tests/run_tests.gd
fi
code=$?
[ "$code" -ne 124 ] || echo "!! Tests timed out after ${TEST_TIMEOUT}s"
grep -E "^(FAIL|        )" "$LOG_DIR/tests.log" || true
result="$(grep -E '^TEST_RESULT' "$LOG_DIR/tests.log" || true)"
echo "${result:-!! No TEST_RESULT line: the runner did not finish}"
[ "$code" -eq 0 ] || { echo "!! Test run exited with $code"; fail=1; }
if [ -z "$FILTER" ]; then
  echo "$result" | grep -qE "^TEST_RESULT run=${expected} passed=${expected} failed=0 " \
    || { echo "!! Expected exactly ${expected} tests to run and pass"; fail=1; }
else
  echo "$result" | grep -qE " failed=0 " || fail=1
fi

echo "== Engine errors in logs"
if grep -nE "SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR:|Failed to load|Cannot open file|^TIMEOUT" \
    "$LOG_DIR/check.log" "$LOG_DIR/tests.log"; then
  echo "!! Engine reported errors"; fail=1
else
  echo "none"
fi

if [ "$fail" -eq 0 ]; then echo "ALL CHECKS PASSED"; else echo "CHECKS FAILED"; fi
exit "$fail"
