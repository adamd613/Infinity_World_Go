#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
if [ ! -x "$GODOT_BIN" ]; then
  GODOT_BIN="$(command -v godot || true)"
fi
if [ -z "$GODOT_BIN" ]; then
  echo "Godot 4 binary not found. Install via: brew install --cask godot"
  exit 1
fi

VER_DIR="$HOME/Library/Application Support/Godot/export_templates"
if [ ! -d "$VER_DIR" ] || [ -z "$(ls -A "$VER_DIR" 2>/dev/null || true)" ]; then
  echo "Godot export templates are not yet installed in:"
  echo "  $VER_DIR"
  echo "Install once inside Godot Editor -> Editor -> Manage Export Templates -> Download and Install,"
  echo "or fetch matching templates from https://godotengine.org/download/macos/ and re-run this script."
  exit 1
fi

mkdir -p "$ROOT_DIR/godot_project/export" "$ROOT_DIR/dist/macOS" "$ROOT_DIR/dist/Windows"

echo "[1/3] Exporting macOS universal build..."
"$GODOT_BIN" --headless --path "$ROOT_DIR/godot_project" --export-release "macOS" "$ROOT_DIR/godot_project/export/InfinityWorld_macOS.zip"

echo "[2/3] Exporting Windows x86_64 build..."
"$GODOT_BIN" --headless --path "$ROOT_DIR/godot_project" --export-release "Windows Desktop" "$ROOT_DIR/godot_project/export/InfinityWorld_Windows.exe"

echo "[3/3] Bundling backend server & launchers into dist/..."
for target in macOS Windows; do
  OUT="$ROOT_DIR/dist/$target"
  cp -R "$ROOT_DIR/server" "$ROOT_DIR/shared" "$ROOT_DIR/package.json" "$ROOT_DIR/tsconfig.json" "$ROOT_DIR/README.md" "$OUT/"
done
cp "$ROOT_DIR/godot_project/export/InfinityWorld_macOS.zip" "$ROOT_DIR/dist/macOS/"
cp "$ROOT_DIR/Launch_Infinity_World.command" "$ROOT_DIR/dist/macOS/"
cp "$ROOT_DIR/godot_project/export/InfinityWorld_Windows.exe" "$ROOT_DIR/godot_project/export/InfinityWorld_Windows.pck" "$ROOT_DIR/dist/Windows/" 2>/dev/null || cp "$ROOT_DIR/godot_project/export/InfinityWorld_Windows.exe" "$ROOT_DIR/dist/Windows/"
cp "$ROOT_DIR/Launch_Infinity_World.bat" "$ROOT_DIR/dist/Windows/"

echo "Release builds ready in $ROOT_DIR/dist/"
