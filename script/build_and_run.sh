#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="CopyNote"
BUNDLE_ID="com.vividz.CopyNote"
MIN_SYSTEM_VERSION="14.0"
APP_VERSION="2.0.0"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_ZIP="$DIST_DIR/$APP_NAME.zip"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"
ICON_FILE="AppIcon.icns"
SOURCE_RESOURCES="$ROOT_DIR/Resources"

BUILD_CONFIG="debug"
IS_UNIVERSAL="false"
case "$MODE" in
  release|--release|release-run|--release-run)
    BUILD_CONFIG="release"
    ;;
  universal|--universal)
    BUILD_CONFIG="release"
    IS_UNIVERSAL="true"
    ;;
  run|--debug|debug|--logs|logs|--telemetry|telemetry|--verify|verify)
    BUILD_CONFIG="debug"
    ;;
  *)
    echo "usage: $0 [run|release|release-run|universal|--debug|--logs|--telemetry|--verify]" >&2
    exit 2
    ;;
esac

pkill -x "$APP_NAME" >/dev/null 2>&1 || true

if [ "$IS_UNIVERSAL" = "true" ]; then
  swift build -c release --triple arm64-apple-macosx14.0 --disable-sandbox
  swift build -c release --triple x86_64-apple-macosx14.0 --disable-sandbox
  ARM64_BIN="$(swift build -c release --triple arm64-apple-macosx14.0 --disable-sandbox --show-bin-path)/$APP_NAME"
  X86_64_BIN="$(swift build -c release --triple x86_64-apple-macosx14.0 --disable-sandbox --show-bin-path)/$APP_NAME"
  BUILD_BINARY="$DIST_DIR/$APP_NAME-universal"
  mkdir -p "$DIST_DIR"
  lipo -create "$ARM64_BIN" "$X86_64_BIN" -output "$BUILD_BINARY"
else
  swift build -c "$BUILD_CONFIG" --disable-sandbox
  BUILD_BINARY="$(swift build -c "$BUILD_CONFIG" --disable-sandbox --show-bin-path)/$APP_NAME"
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_MACOS"
mkdir -p "$APP_RESOURCES"
cp "$BUILD_BINARY" "$APP_BINARY"
if [ "$IS_UNIVERSAL" = "true" ]; then
  rm -f "$BUILD_BINARY"
fi
chmod +x "$APP_BINARY"

if [ "$BUILD_CONFIG" = "release" ]; then
  strip -x "$APP_BINARY"
fi

if [ -d "$SOURCE_RESOURCES" ]; then
  cp -R "$SOURCE_RESOURCES"/. "$APP_RESOURCES"/
fi

cat >"$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleIconFile</key>
  <string>$ICON_FILE</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>$APP_VERSION</string>
  <key>CFBundleVersion</key>
  <string>$APP_VERSION</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST

open_app() {
  /usr/bin/open -n "$APP_BUNDLE"
}

package_zip() {
  rm -f "$APP_ZIP"
  /usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$APP_ZIP"
  echo "Release bundle ready:"
  du -sh "$APP_BUNDLE" "$APP_ZIP"
  ls -lh "$APP_BINARY"
  file "$APP_BINARY"
}

case "$MODE" in
  run)
    open_app
    ;;
  release|--release|universal|--universal)
    package_zip
    ;;
  release-run|--release-run)
    package_zip
    open_app
    ;;
  --debug|debug)
    lldb -- "$APP_BINARY"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    open_app
    sleep 1
    pgrep -x "$APP_NAME" >/dev/null
    ;;
esac
