#!/bin/bash
# Builds the release packages on macOS:
#   dist/Infinity World.dmg            the Mac app (Apple Silicon), with its DM server inside
#   dist/InfinityWorld-Setup.exe       Windows x64 installer (needs makensis: brew install makensis)
#   dist/macOS, dist/Windows           the unpacked builds
# Signing: set IW_SIGN_IDENTITY to a "Developer ID Application: ..." identity to sign with it, and
# IW_NOTARY_PROFILE to a notarytool keychain profile to notarize too. Without them the app is
# ad-hoc signed, which runs on Apple Silicon but asks for "Open Anyway" on first launch.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(node -p "require('./package.json').version")
for out in dist/macOS dist/Windows; do
  if [ -d "$out" ] && find "$out" -type f \( -name '.env*' -o -name '*.env' -o -name 'iw_settings.cfg*' -o -name 'slot_*.json' -o -name 'hero_vault.json' \) -print -quit | grep -q .; then
    echo "Private data found in $out. Move it outside dist before building." >&2
    exit 1
  fi
done
# Finder rewrites .DS_Store while the folder is open, which can make one rm pass fail.
for _ in 1 2 3 4 5; do rm -rf dist/macOS dist/Windows 2>/dev/null && break; sleep 0.5; done
mkdir -p dist/{macOS,Windows,cache} godot_project/export
node_version=v24.11.1
base=https://nodejs.org/dist/$node_version
fetch() {
  if [ ! -f "dist/cache/$1" ]; then
    curl -fsSL "$base/$1" -o "dist/cache/$1.tmp"
    mv "dist/cache/$1.tmp" "dist/cache/$1"
  fi
}
fetch SHASUMS256.txt
for file in node-$node_version-darwin-arm64.tar.gz node-$node_version-win-x64.zip; do
  fetch "$file"
  (cd dist/cache && grep -F "  $file" SHASUMS256.txt | shasum -a 256 -c -)
done

# The DM server and its runtime: Node, the bundled server, production dependencies.
stage_runtime() { # <dir> <os> <cpu>
  local dir=$1
  mkdir -p "$dir/server"
  cp package*.json "$dir/"
  cp server/ttsWorker.mjs "$dir/server/"
  node_modules/.bin/esbuild server/index.ts --bundle --platform=node --packages=external --format=esm --log-level=warning --outfile="$dir/server/index.mjs"
  npm ci --prefix "$dir" --omit=dev --ignore-scripts --os="$2" --cpu="$3" --no-audit --no-fund --prefer-offline --loglevel=error
  # Drop what the server never loads: other platforms' ONNX binaries, the browser ONNX build, three.js.
  local ort="$dir/node_modules/onnxruntime-node/bin/napi-v3"
  if [ -d "$ort/$2/$3" ]; then find "$ort" -mindepth 2 -maxdepth 2 -type d ! -path "$ort/$2/$3" -exec rm -rf {} +; fi
  rm -rf "$dir/node_modules/onnxruntime-web/dist" "$dir/node_modules/three"
}

# ---- macOS ----
godot --headless --path godot_project --export-release macOS export/InfinityWorld.zip
ditto -x -k godot_project/export/InfinityWorld.zip dist/macOS/
app="dist/macOS/Infinity World.app"
runtime="$app/Contents/Resources/runtime"
stage_runtime "$runtime" darwin arm64
tar -xOf dist/cache/node-$node_version-darwin-arm64.tar.gz node-$node_version-darwin-arm64/bin/node >"$runtime/node"
tar -xOf dist/cache/node-$node_version-darwin-arm64.tar.gz node-$node_version-darwin-arm64/LICENSE >"$runtime/NODE-LICENSE"
chmod +x "$runtime/node"
cp README.md dist/macOS/

entitlements=dist/cache/entitlements.plist
cat >"$entitlements" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>com.apple.security.cs.allow-jit</key><true/>
  <key>com.apple.security.cs.allow-unsigned-executable-memory</key><true/>
  <key>com.apple.security.cs.disable-library-validation</key><true/>
  <key>com.apple.security.network.client</key><true/>
  <key>com.apple.security.network.server</key><true/>
</dict></plist>
PLIST
identity=${IW_SIGN_IDENTITY:--}
sign_flags=(--force --timestamp=none --sign "$identity")
if [ "$identity" != "-" ]; then sign_flags=(--force --timestamp --options runtime --entitlements "$entitlements" --sign "$identity"); fi
# Every Mach-O inside (node, native addons, dylibs) is signed first, then the app around them.
find "$runtime" -type f \( -perm -u+x -o -name '*.node' -o -name '*.dylib' \) -print0 |
  while IFS= read -r -d '' f; do
    if file -b "$f" | grep -q 'Mach-O'; then codesign "${sign_flags[@]}" "$f"; fi
  done
codesign "${sign_flags[@]}" "$app"
codesign --verify --deep --strict "$app"
echo "Signed the Mac app with: $( [ "$identity" = - ] && echo 'ad-hoc signature' || echo "$identity")"

dmg="dist/Infinity World.dmg"
rm -f "$dmg"
staging=dist/cache/dmg
rm -rf "$staging" && mkdir -p "$staging"
ditto "$app" "$staging/Infinity World.app"
ln -s /Applications "$staging/Applications"
hdiutil create -quiet -volname "Infinity World" -srcfolder "$staging" -ov -format UDZO "$dmg"
rm -rf "$staging"
if [ "$identity" != "-" ]; then
  codesign --force --sign "$identity" "$dmg"
  if [ -n "${IW_NOTARY_PROFILE:-}" ]; then
    xcrun notarytool submit "$dmg" --keychain-profile "$IW_NOTARY_PROFILE" --wait
    xcrun stapler staple "$dmg"
  fi
fi

# ---- Windows ----
stage_runtime dist/Windows win32 x64
unzip -p dist/cache/node-$node_version-win-x64.zip node-$node_version-win-x64/node.exe >dist/Windows/node.exe
unzip -p dist/cache/node-$node_version-win-x64.zip node-$node_version-win-x64/LICENSE >dist/Windows/NODE-LICENSE
cp README.md dist/Windows/
godot --headless --path godot_project --export-release 'Windows Desktop' ../dist/Windows/InfinityWorld.exe

# Installer icon: a PNG-in-ICO made from the crest.
sips -z 256 256 godot_project/assets/ui/infinity_world_crest.png --out dist/cache/icon256.png >/dev/null
python3 - <<'PY'
import struct
png = open('dist/cache/icon256.png', 'rb').read()
open('dist/cache/InfinityWorld.ico', 'wb').write(struct.pack('<HHH', 0, 1, 1) + struct.pack('<BBBBHHII', 0, 0, 0, 0, 1, 32, len(png), 22) + png)
PY
if command -v makensis >/dev/null; then
  LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 makensis -V2 -DVERSION="$version" -DSRC="$(pwd)/dist/Windows" -DICON="$(pwd)/dist/cache/InfinityWorld.ico" -DOUT="$(pwd)/dist/InfinityWorld-Setup.exe" tools/installer.nsi
else
  echo "makensis not found: skipped the Windows installer (brew install makensis)." >&2
fi
echo "Built:"; ls -lh dist/*.dmg dist/*.exe 2>/dev/null
