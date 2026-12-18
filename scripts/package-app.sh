#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/outputs"
STAGE_DIR="$(mktemp -d /tmp/reaperprep-package.XXXXXX)"
APP="$STAGE_DIR/Mixx Tools for Reaper.app"
ZIP="$OUT/Mixx-Tools-for-Reaper-macOS.zip"
trap 'rm -rf "$STAGE_DIR"' EXIT

mkdir -p "$OUT"
swift build --package-path "$ROOT" -c release
BIN="$ROOT/.build/release/ReaperPrep"
if [ ! -x "$BIN" ]; then
  BIN="$(swift build --package-path "$ROOT" -c release --show-bin-path)/ReaperPrep"
fi
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ReaperPrep"
cp "$ROOT/Sources/ReaperPrepApp/Resources/reaper_bridge.lua" "$APP/Contents/Resources/reaper_bridge.lua"
cp "$ROOT/Sources/ReaperPrepApp/Resources/AppIcon.png" "$APP/Contents/Resources/AppIcon.png"
cp "$ROOT/Sources/ReaperPrepApp/Resources/ThirdPartyNotices.txt" "$APP/Contents/Resources/ThirdPartyNotices.txt"
ICONSET="$STAGE_DIR/AppIcon.iconset"
mkdir -p "$ICONSET"
ICON_PNG="$ROOT/Sources/ReaperPrepApp/Resources/AppIcon.png"
sips -z 16 16 "$ICON_PNG" --out "$ICONSET/icon_16x16.png" >/dev/null
sips -z 32 32 "$ICON_PNG" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "$ICON_PNG" --out "$ICONSET/icon_32x32.png" >/dev/null
sips -z 64 64 "$ICON_PNG" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "$ICON_PNG" --out "$ICONSET/icon_128x128.png" >/dev/null
sips -z 256 256 "$ICON_PNG" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "$ICON_PNG" --out "$ICONSET/icon_256x256.png" >/dev/null
sips -z 512 512 "$ICON_PNG" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "$ICON_PNG" --out "$ICONSET/icon_512x512.png" >/dev/null
sips -z 1024 1024 "$ICON_PNG" --out "$ICONSET/icon_512x512@2x.png" >/dev/null
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>ReaperPrep</string>
  <key>CFBundleIdentifier</key><string>studio.reaperprep.app</string>
  <key>CFBundleName</key><string>Mixx Tools for Reaper</string>
  <key>CFBundleDisplayName</key><string>Mixx Tools for Reaper</string>
  <key>CFBundleIconFile</key><string>AppIcon.icns</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.44.0</string>
  <key>CFBundleVersion</key><string>0.44.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleDocumentTypes</key>
  <array>
    <dict>
      <key>CFBundleTypeName</key><string>Mixx Project</string>
      <key>CFBundleTypeRole</key><string>Editor</string>
      <key>LSHandlerRank</key><string>Owner</string>
      <key>LSItemContentTypes</key><array><string>com.mixxtools.reaper.project</string></array>
      <key>CFBundleTypeExtensions</key><array><string>mixxproj</string></array>
    </dict>
    <dict>
      <key>CFBundleTypeName</key><string>Mixx Project Template</string>
      <key>CFBundleTypeRole</key><string>Editor</string>
      <key>LSHandlerRank</key><string>Owner</string>
      <key>LSItemContentTypes</key><array><string>com.mixxtools.reaper.template</string></array>
      <key>CFBundleTypeExtensions</key><array><string>mixxtemplate</string></array>
    </dict>
  </array>
  <key>UTExportedTypeDeclarations</key>
  <array>
    <dict>
      <key>UTTypeIdentifier</key><string>com.mixxtools.reaper.project</string>
      <key>UTTypeDescription</key><string>Mixx Project</string>
      <key>UTTypeConformsTo</key><array><string>public.json</string></array>
      <key>UTTypeTagSpecification</key>
      <dict>
        <key>public.filename-extension</key><array><string>mixxproj</string></array>
        <key>public.mime-type</key><string>application/vnd.mixxtools.reaper.project+json</string>
      </dict>
    </dict>
    <dict>
      <key>UTTypeIdentifier</key><string>com.mixxtools.reaper.template</string>
      <key>UTTypeDescription</key><string>Mixx Project Template</string>
      <key>UTTypeConformsTo</key><array><string>public.json</string></array>
      <key>UTTypeTagSpecification</key>
      <dict>
        <key>public.filename-extension</key><array><string>mixxtemplate</string></array>
        <key>public.mime-type</key><string>application/vnd.mixxtools.reaper.template+json</string>
      </dict>
    </dict>
  </array>
</dict></plist>
PLIST
dot_clean -m "$APP" 2>/dev/null || true
xattr -cr "$APP"
find "$APP" -type f -exec xattr -c {} + 2>/dev/null || true
xattr -d com.apple.FinderInfo "$APP" 2>/dev/null || true
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

# Build the distributable from the verified staging copy.
rm -f "$ZIP"
ditto -c -k --norsrc --noextattr --noqtn --keepParent "$APP" "$ZIP"

# Also leave a runnable copy in outputs/. Desktop/Documents folders managed by
# iCloud can re-add Finder metadata after the copy, so a strict signature check
# is not meaningful there; the verified zip is the canonical artifact.
rm -rf "$OUT/Mixx Tools for Reaper.app"
ditto --norsrc --noextattr --noqtn "$APP" "$OUT/Mixx Tools for Reaper.app"
xattr -cr "$OUT/Mixx Tools for Reaper.app" 2>/dev/null || true
codesign --verify --deep "$OUT/Mixx Tools for Reaper.app" 2>/dev/null || true
rm -rf "$OUT/ReaperPrep.app"
rm -f "$OUT/ReaperPrep-macOS.zip"
printf 'Created %s\n' "$ZIP"
