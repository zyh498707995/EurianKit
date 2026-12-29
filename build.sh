#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
ARCH="${1:-$(uname -m)}"
case "$ARCH" in x86_64|arm64|universal) ;; *) echo 'Usage: build.sh [x86_64|arm64|universal]' >&2; exit 2 ;; esac
APP="dist/EurianKit.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" .build/module-cache
build_arch() {
  xcrun swiftc -O -module-cache-path .build/module-cache -target "$1-apple-macosx13.0" *.swift -o ".build/EurianKit-$1" -framework AppKit -framework QuartzCore
}
if [ "$ARCH" = universal ]; then
  build_arch x86_64
  build_arch arm64
  xcrun lipo -create .build/EurianKit-x86_64 .build/EurianKit-arm64 -output "$APP/Contents/MacOS/EurianKit"
else
  build_arch "$ARCH"
  cp ".build/EurianKit-$ARCH" "$APP/Contents/MacOS/EurianKit"
fi
cp Info.plist "$APP/Contents/Info.plist"
if [ -f AppIcon.icns ]; then
  cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
elif [ -f AppIcon.png ]; then
  ICONSET=".build/AppIcon.iconset"
  rm -rf "$ICONSET"
  mkdir -p "$ICONSET"
  for size in 16 32 128 256 512; do
    sips -z "$size" "$size" AppIcon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    twice=$((size * 2))
    sips -z "$twice" "$twice" AppIcon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o .build/AppIcon.icns
  cp .build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
"$APP/Contents/MacOS/EurianKit" --self-test
printf 'Built %s (%s)\n' "$APP" "$ARCH"
