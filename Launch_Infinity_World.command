#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

if [ ! -d "node_modules" ]; then
  npm install
fi

SERVER_PID=""
cleanup() {
  if [ -n "$SERVER_PID" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
    kill "$SERVER_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if ! curl -sf http://localhost:8787/api/health >/dev/null 2>&1; then
  npm run dev:server >/tmp/iw_go_server.log 2>&1 &
  SERVER_PID=$!
  for _ in $(seq 1 30); do
    if curl -sf http://localhost:8787/api/health >/dev/null 2>&1; then
      break
    fi
    sleep 0.5
  done
fi

if [ -x "/Applications/Godot.app/Contents/MacOS/Godot" ]; then
  "/Applications/Godot.app/Contents/MacOS/Godot" --path "$ROOT_DIR/godot_project"
elif command -v godot >/dev/null 2>&1; then
  godot --path "$ROOT_DIR/godot_project"
else
  echo "Godot 4 not found. Install via: brew install --cask godot"
  exit 1
fi
