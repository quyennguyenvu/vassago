#!/bin/bash
# Builds build/Vassago.app and signs it.
#   bundle.sh install   also copies it to /Applications and launches it
#   bundle.sh dmg       also writes build/Vassago-<version>.dmg (needs create-dmg)
# The release workflow sets SWIFT_BUILD_FLAGS for a universal binary.
set -euo pipefail
cd "$(dirname "$0")/.."

APP=build/Vassago.app
ICONSET=build/AppIcon.iconset
# shellcheck disable=SC2206  # SWIFT_BUILD_FLAGS is split into words on purpose
FLAGS=(-c release ${SWIFT_BUILD_FLAGS:-})

swift build "${FLAGS[@]}"

rm -rf "$APP" "$ICONSET"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$ICONSET"
cp "$(swift build "${FLAGS[@]}" --show-bin-path)/Vassago" "$APP/Contents/MacOS/Vassago"
cp Resources/Info.plist "$APP/Contents/Info.plist"

for size in 16 32 128 256 512; do
  rsvg-convert -w "$size" -h "$size" Resources/icon.svg -o "$ICONSET/icon_${size}x${size}.png"
  rsvg-convert -w $((size * 2)) -h $((size * 2)) Resources/icon.svg -o "$ICONSET/icon_${size}x${size}@2x.png"
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

# Always the same certificate: macOS ties the Accessibility permission to the signer.
codesign --force --sign "Agares Dev" --identifier com.quyennguyenvu.vassago "$APP"
codesign --verify --strict --verbose=2 "$APP"

case "${1:-}" in
  install)
    pkill -x Vassago || true
    # LaunchServices keeps listing the old instance for a moment after its process is gone, and
    # "open" fails with error -600 or -609 until it stops. Waiting for the process alone is not enough.
    while [ -n "$(lsappinfo find bundleID=com.quyennguyenvu.vassago)" ]; do sleep 0.1; done
    rm -rf /Applications/Vassago.app
    cp -R "$APP" /Applications/Vassago.app
    open /Applications/Vassago.app
    ;;
  dmg)
    VERSION=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
    STAGE=build/dmg
    DMG="build/Vassago-$VERSION.dmg"
    rm -rf "$STAGE" "$DMG"
    mkdir -p "$STAGE"
    cp -R "$APP" "$STAGE/"
    # One TIFF holding both sizes, so the arrow is sharp on Retina screens too.
    BG=build/dmg-background
    rsvg-convert -w 540 -h 380 Resources/dmg-background.svg -o "$BG.png"
    rsvg-convert -w 1080 -h 760 Resources/dmg-background.svg -o "$BG@2x.png"
    tiffutil -cathidpicheck "$BG.png" "$BG@2x.png" -out "$BG.tiff"
    # Without a saved layout Finder sorts the icons by name, so the app and the Applications
    # shortcut it is dragged onto are placed explicitly.
    create-dmg --volname Vassago --volicon "$APP/Contents/Resources/AppIcon.icns" --background "$BG.tiff" \
      --window-size 540 380 --icon-size 128 \
      --icon Vassago.app 140 190 --app-drop-link 400 190 \
      "$DMG" "$STAGE"
    ;;
esac
