#!/usr/bin/env bash
# Renders screenshots of a six-bot brawl in both screen shapes (16:9 and
# 21:9) and from both cameras, then the marks a fight leaves on the floor,
# and fails on any shader or script error.
# This is the only automated check that the shaders compile: headless mode
# uses a dummy renderer and never touches them.
#
# Needs a display and a Vulkan driver. On a machine with neither:
#   sudo apt-get install -y xvfb mesa-vulkan-drivers
#   xvfb-run -a -s "-screen 0 2560x1080x24" tools/capture.sh
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
OUT="${1:-tests/visual/out}"
mkdir -p "$OUT" build/test-logs
LOG=build/test-logs/capture.log
: > "$LOG"
fail=0
run() { # width height [follow]
  "$GODOT" --path . --fixed-fps 60 -s tools/capture.gd -- "$OUT" ${3:-} tier=medium "--window=$1x$2" >> "$LOG" 2>&1
  [ $? -eq 0 ] || fail=1
}
"$GODOT" --headless --path . --import > /dev/null 2>&1 || true
run 1920 1080
run 1920 1080 follow
run 2560 1080
run 2560 1080 follow
"$GODOT" --path . --fixed-fps 60 -s tools/ground_shots.gd -- "$OUT" tier=medium --window=1280x720 >> "$LOG" 2>&1 || fail=1
grep -E "^saved|CAPTURE_RESULT" "$LOG" || true
[ "$(grep -c '^CAPTURE_RESULT saved=4 expected=4' "$LOG")" -eq 4 ] || { echo "!! Not every capture finished"; fail=1; }
grep -qE "^GROUND_SHOTS_RESULT saved=5 expected=5" "$LOG" || { echo "!! Not every floor picture was saved"; fail=1; }
if grep -nE "SHADER ERROR|SCRIPT ERROR|Parse Error|Shader compilation failed" "$LOG"; then
  echo "!! Errors while rendering"; fail=1
fi
[ "$fail" -eq 0 ] && echo "CAPTURE OK: $(ls "$OUT"/*.png | wc -l) screenshots in $OUT" || echo "CAPTURE FAILED (see $LOG)"
exit "$fail"
