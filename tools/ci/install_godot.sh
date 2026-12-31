#!/usr/bin/env bash
# Installs the exact Godot build named in .godot-version, from the official
# GitHub release, and checks it against the release's SHA-512 list.
#
#   tools/ci/install_godot.sh              editor only (enough for tests)
#   tools/ci/install_godot.sh --templates  also the export templates
#
# Installs under $GODOT_HOME (default ~/.local/godot) and links `godot` into
# ~/.local/bin. On GitHub Actions it also adds that folder to PATH.
set -euo pipefail
cd "$(dirname "$0")/../.."
VERSION="$(tr -d '[:space:]' < .godot-version)"        # e.g. 4.8.stable
TAG="${VERSION%.*}-${VERSION##*.}"                     # e.g. 4.8-stable
BASE="https://github.com/godotengine/godot/releases/download/${TAG}"
GODOT_HOME="${GODOT_HOME:-$HOME/.local/godot}"
BIN_DIR="$HOME/.local/bin"
mkdir -p "$GODOT_HOME" "$BIN_DIR"
cd "$GODOT_HOME"

fetch() { # file
  if [ ! -f "$1" ]; then
    curl -sSfL --retry 4 --retry-delay 2 -o "$1" "${BASE}/$1"
  fi
  grep " $1\$" SHA512-SUMS.txt | sha512sum -c - > /dev/null \
    || { echo "Checksum mismatch for $1" >&2; rm -f "$1"; exit 1; }
}

curl -sSfL --retry 4 --retry-delay 2 -o SHA512-SUMS.txt "${BASE}/SHA512-SUMS.txt"
EDITOR_ZIP="Godot_v${TAG}_linux.x86_64.zip"
EDITOR_BIN="Godot_v${TAG}_linux.x86_64"
if [ ! -x "$EDITOR_BIN" ]; then
  fetch "$EDITOR_ZIP"
  unzip -qo "$EDITOR_ZIP"
  rm -f "$EDITOR_ZIP"
fi
ln -sf "$GODOT_HOME/$EDITOR_BIN" "$BIN_DIR/godot"

if [ "${1:-}" = "--templates" ]; then
  TEMPLATE_DIR="$HOME/.local/share/godot/export_templates/${VERSION}"
  if [ ! -f "$TEMPLATE_DIR/version.txt" ]; then
    TPZ="Godot_v${TAG}_export_templates.tpz"
    fetch "$TPZ"
    mkdir -p "$TEMPLATE_DIR"
    unzip -qoj "$TPZ" -d "$TEMPLATE_DIR"
    rm -f "$TPZ"
  fi
fi

[ -n "${GITHUB_PATH:-}" ] && echo "$BIN_DIR" >> "$GITHUB_PATH"
"$BIN_DIR/godot" --version
