#!/bin/zsh
# Tests, then builds "Quick Write Hands-Free.app" next to this script, for this Mac's processor.
# release.sh sets OUT, ARCHS and SIGN_FLAGS to build one for everyone.
set -e
cd "${0:A:h}"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
A="${OUT:-$PWD}/Quick Write Hands-Free.app"
VERSION=$(<VERSION)
MIN=14.0   # oldest macOS it runs on
swiftc core/*.swift test/main.swift -o "$T/test" & t=$!
builds=()
for a in ${=ARCHS:-$(uname -m)}; do
  swiftc -O -target $a-apple-macos$MIN core/*.swift mac/*.swift -o "$T/app-$a" & builds+=($!)
done
wait $t; for b in $builds; do wait $b; done
lipo -create "$T"/app-* -output "$T/app"
[[ -n "$SKIP_TESTS" ]] || "$T/test"   # GitHub always runs them
mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
cp icon/AppIcon.icns "$A/Contents/Resources/"   # made by icon/make.sh
cp "$T/app" "$A/Contents/MacOS/QuickWriteHandsFree"
cat > "$A/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.quick-write-handsfree</string>
<key>CFBundleName</key><string>Quick Write Hands-Free</string>
<key>CFBundleExecutable</key><string>QuickWriteHandsFree</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>$MIN</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
# Set SIGN_ID to a code signing identity to keep the Accessibility permission across rebuilds.
codesign --force ${=SIGN_FLAGS:-} --sign "${SIGN_ID:--}" "$A"
echo "built $A"
