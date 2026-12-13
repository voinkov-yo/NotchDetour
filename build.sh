#!/bin/sh
set -eu
cd "$(dirname "$0")"
dir=build/NotchDetour.app/Contents
mkdir -p "$dir/MacOS"
swiftc -module-cache-path "$PWD/build/cache" main.swift -o "$dir/MacOS/NotchDetour"
cat > "$dir/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>NotchDetour</string>
<key>CFBundleIdentifier</key><string>io.github.voinkov-yo.NotchDetour</string>
<key>CFBundleExecutable</key><string>NotchDetour</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundleShortVersionString</key><string>0.1.1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
PLIST
codesign --force --sign - build/NotchDetour.app
"$dir/MacOS/NotchDetour" --test
codesign --verify --strict build/NotchDetour.app
symbols=$(nm -u "$dir/MacOS/NotchDetour")
if echo "$symbols" | grep -E 'CGEventTap|WarpMouse|CGEventPost|CGEventSetLocation|CGAssociateMouse|CGDisplayMoveCursor'; then
    echo "Unexpected cursor control API in safety build" >&2
    exit 1
fi
echo "Pointer API check passed"
