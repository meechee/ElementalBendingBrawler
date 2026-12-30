#!/usr/bin/env bash
# Builds the Windows and macOS games (and a Linux one used only to smoke-test
# the packed build), then runs the packed Linux build's self-check.
# Needs the export templates: tools/ci/install_godot.sh --templates
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mkdir -p build/windows build/macos build/linux build/test-logs
fail=0
"$GODOT" --headless --path . --import > /dev/null 2>&1 || true
for preset in Windows macOS Linux; do
  echo "== Export $preset"
  "$GODOT" --headless --path . --export-release "$preset" > "build/test-logs/export-$preset.log" 2>&1 \
    || { echo "!! Export of $preset exited with an error"; fail=1; }
  if grep -nE "^ERROR:|SCRIPT ERROR|Parse Error" "build/test-logs/export-$preset.log"; then fail=1; fi
done
for f in build/windows/ElementalCombat.exe build/macos/ElementalCombat.zip build/linux/ElementalCombat.x86_64; do
  if [ -s "$f" ]; then echo "built $f ($(du -h "$f" | cut -f1))"; else echo "!! Missing $f"; fail=1; fi
done
echo "== Self-check of the packed Linux build"
chmod +x build/linux/ElementalCombat.x86_64 2>/dev/null || true
build/linux/ElementalCombat.x86_64 --headless --fixed-fps 60 -- --selfcheck > build/test-logs/selfcheck.log 2>&1
grep -E "^SELFCHECK" build/test-logs/selfcheck.log || echo "!! No SELFCHECK line"
grep -qE "^SELFCHECK PASSED" build/test-logs/selfcheck.log || fail=1
[ "$fail" -eq 0 ] && echo "EXPORT OK" || echo "EXPORT FAILED"
exit "$fail"
