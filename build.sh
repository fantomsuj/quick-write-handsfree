#!/bin/zsh
# Tests, then builds "Quick Write Hands-Free.app" next to this script.
set -e
cd "${0:A:h}"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
A="Quick Write Hands-Free.app"
swiftc Latch.swift Relay.swift Pieces.swift test/main.swift -o "$T/test" & t=$!
swiftc -O Latch.swift Relay.swift Pieces.swift Mic.swift Glyph.swift main.swift -o "$T/app" & b=$!
wait $t; wait $b
"$T/test"
mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
cp AppIcon.icns "$A/Contents/Resources/"   # made by make-icon.sh
cp "$T/app" "$A/Contents/MacOS/QuickWriteHandsFree"
cat > "$A/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.quick-write-handsfree</string>
<key>CFBundleName</key><string>Quick Write Hands-Free</string>
<key>CFBundleExecutable</key><string>QuickWriteHandsFree</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
# Set SIGN_ID to a code signing identity to keep the Accessibility permission across rebuilds.
codesign --force --sign "${SIGN_ID:--}" "$A"
echo "built $PWD/$A"
