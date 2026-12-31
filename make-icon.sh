#!/bin/zsh
# Redraws AppIcon.icns and icon.png from icon.swift.
set -e
cd "${0:A:h}"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cp icon.swift "$T/main.swift"   # swiftc only allows top-level code in main.swift
swiftc Glyph.swift "$T/main.swift" -o "$T/icon"
"$T/icon" "$T/AppIcon.iconset"
iconutil -c icns "$T/AppIcon.iconset" -o AppIcon.icns
cp "$T/AppIcon.iconset/icon_256x256.png" icon.png
