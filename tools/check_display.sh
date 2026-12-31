#!/usr/bin/env bash
# Launches the real game in each display choice and checks how the window
# opened. The engine opens the window before any script runs, and hides its
# own switches from scripts, so only a real launch can check this.
#
# Needs a display. Without one:
#   xvfb-run -a -s "-screen 0 1920x1080x24" tools/check_display.sh
# The game is pointed at a scratch settings folder (XDG_DATA_HOME), so the
# player's own choice is never read or changed. A bare X server has no
# window manager and cannot hold a window fullscreen, so by default this
# checks what the game decided, how the engine opened the window, and the
# size of a window. Set SETTLED=1 on a real desktop to also check the mode
# the system reports once the game is up. On Windows use
# tools/check_display.ps1, which always does.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
SETTLED="${SETTLED:-0}"
mkdir -p build/test-logs
LOG="$PWD/build/test-logs/display.log"
: > "$LOG"
fail=0
"$GODOT" --headless --path . --import > /dev/null 2>&1 || true
SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT
export XDG_DATA_HOME="$SCRATCH"

# game <engine switches> -- <arguments>: one launch, output to the log.
game() {
  local switches=()
  while [ $# -gt 0 ] && [ "$1" != "--" ]; do switches+=("$1"); shift; done
  [ $# -gt 0 ] && shift
  timeout 120 "$GODOT" --path . "${switches[@]}" -s tools/check_display.gd -- "$@" 2>&1 | tee -a "$LOG"
}
forget() { rm -rf "$SCRATCH"/godot/app_userdata/*/settings.cfg "$SCRATCH"/godot/app_userdata/*/window.cfg; }
# check <name> <decision> <opened by the engine as> <ends up as> <size or -> <engine switches> -- <arguments>
check() {
  local name="$1" decision="$2" opened="$3" final="$4" size="$5"; shift 5
  echo "== $name" >> "$LOG"
  local line
  line="$(game "$@" | grep '^DISPLAY_RESULT' | tail -1)"
  local ok=1
  echo "$line" | grep -q " decision=$decision " || ok=0
  echo "$line" | grep -q " opened=$opened " || ok=0
  [ "$SETTLED" != 1 ] || echo "$line" | grep -q " settled=$final " || ok=0
  [ "$size" = "-" ] || echo "$line" | grep -q " size=$size " || ok=0
  # Fullscreen, once it holds, covers the whole screen.
  if [ "$SETTLED" = 1 ] && [ "$final" != windowed ]; then
    [ "$(sed -n 's/.* size=\([0-9x]*\).*/\1/p' <<< "$line")" = "$(sed -n 's/.* screen=\([0-9x]*\).*/\1/p' <<< "$line")" ] || ok=0
  fi
  if [ "$ok" -eq 1 ]; then echo "ok    $name"; else
    echo "FAIL  $name: wanted decision=$decision opened=$opened settled=$final size=$size, got: ${line:-nothing}"; fail=1
  fi
}

#     name                                             decision                opened     ends up    size
forget
check "first launch: the engine opens fullscreen"      saved:fullscreen        fullscreen fullscreen -        --
check "--window gives a window of that size"           argument:window         fullscreen windowed   1280x720 -- --window=1280x720
check "--display=windowed gives a window"              argument:windowed       fullscreen windowed   -        -- --display=windowed
check "--display=exclusive"                            argument:exclusive      fullscreen exclusive  -        -- --display=exclusive
game -- save=windowed > /dev/null
check "a saved window: the engine opens it"            saved:windowed          windowed   windowed   -        --
check "a saved window takes the engine's --resolution" saved:windowed          windowed   windowed   1280x720 --resolution 1280x720 --
check "--fullscreen over a saved window is left alone" command_line            fullscreen fullscreen -        --fullscreen --
check "--display beats the saved choice"               argument:fullscreen     windowed   fullscreen -        -- --display=fullscreen
game -- save=exclusive > /dev/null
check "a saved exclusive fullscreen"                   saved:exclusive         exclusive  exclusive  -        --
check "--window beats the saved choice"                argument:window         exclusive  windowed   960x540  -- --window=960x540
game -- save=fullscreen > /dev/null
check "saved fullscreen again"                         saved:fullscreen        fullscreen fullscreen -        --
forget
game -- legacy=windowed > /dev/null
check "a settings file from the older build"           saved:windowed+repaired fullscreen windowed   -        --
check "and the engine opens it right next time"        saved:windowed          windowed   windowed   -        --
if grep -nE "SCRIPT ERROR|Parse Error" "$LOG"; then echo "!! Script errors"; fail=1; fi
[ "$fail" -eq 0 ] && echo "DISPLAY OK" || echo "DISPLAY FAILED (see $LOG)"
exit "$fail"
