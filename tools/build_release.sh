#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for out in dist/macOS dist/Windows; do
  if [ -d "$out" ] && find "$out" -type f \( -name '.env*' -o -name '*.env' -o -name 'iw_settings.cfg*' -o -name 'slot_*.json' -o -name 'hero_vault.json' \) -print -quit | grep -q .; then
    echo "Private data found in $out. Move it outside dist before building." >&2
    exit 1
  fi
done
mkdir -p dist/{macOS,Windows,cache} godot_project/export
version=v24.11.1
base=https://nodejs.org/dist/$version
fetch() {
  if [ ! -f "dist/cache/$1" ]; then
    curl -fsSL "$base/$1" -o "dist/cache/$1.tmp"
    mv "dist/cache/$1.tmp" "dist/cache/$1"
  fi
}
fetch SHASUMS256.txt
for file in node-$version-darwin-arm64.tar.gz node-$version-win-x64.zip; do
  fetch "$file"
  (cd dist/cache && grep -F "  $file" SHASUMS256.txt | shasum -a 256 -c -)
done
tar -xOf dist/cache/node-$version-darwin-arm64.tar.gz node-$version-darwin-arm64/bin/node >dist/macOS/node
tar -xOf dist/cache/node-$version-darwin-arm64.tar.gz node-$version-darwin-arm64/LICENSE >dist/macOS/NODE-LICENSE
chmod +x dist/macOS/node
unzip -p dist/cache/node-$version-win-x64.zip node-$version-win-x64/node.exe >dist/Windows/node.exe
cp dist/macOS/NODE-LICENSE dist/Windows/
for platform in macOS Windows; do
  out=dist/$platform
  mkdir -p "$out/server"
  cp launch.mjs package*.json README.md "$out/"
  cp server/ttsWorker.mjs "$out/server/"
  node_modules/.bin/esbuild server/index.ts --bundle --platform=node --packages=external --format=esm --outfile="$out/server/index.mjs"
  if [ "$platform" = macOS ]; then os=darwin; cpu=arm64; else os=win32; cpu=x64; fi
  npm ci --prefix "$out" --omit=dev --ignore-scripts --os="$os" --cpu="$cpu" --no-audit --no-fund --prefer-offline
done
cp Launch_Infinity_World.command dist/macOS/
cp Launch_Infinity_World.bat dist/Windows/
godot --headless --path godot_project --export-release macOS export/InfinityWorld.zip
ditto -x -k godot_project/export/InfinityWorld.zip dist/macOS/
godot --headless --path godot_project --export-release 'Windows Desktop' ../dist/Windows/InfinityWorld.exe
