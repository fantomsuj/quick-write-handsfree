#!/bin/zsh
# Makes a .dmg other people can open: Apple silicon and Intel, signed with Developer ID, notarized by Apple.
# NOTARY_PROFILE is a profile saved with: xcrun notarytool store-credentials
# Without it, you get a signed but unnotarized .dmg for checking.
set -e
cd "${0:A:h}"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
ID="${SIGN_ID:-Developer ID Application}"
NAME="Quick-Write-Hands-Free-$(<VERSION)"
mkdir "$W/dmg"
OUT="$W/dmg" ARCHS="arm64 x86_64" SIGN_ID="$ID" SIGN_FLAGS="--options runtime --timestamp" ./build.sh
codesign --verify --strict "$W/dmg/Quick Write Hands-Free.app"
ln -s /Applications "$W/dmg/Applications"
hdiutil create -quiet -volname "Quick Write Hands-Free" -srcfolder "$W/dmg" -format UDZO "$W/$NAME.dmg"
codesign --timestamp --sign "$ID" "$W/$NAME.dmg"
if [[ -z "$NOTARY_PROFILE" ]]; then
  mv "$W/$NAME.dmg" "$NAME-unnotarized.dmg"
  echo "NOT notarized: $PWD/$NAME-unnotarized.dmg. Set NOTARY_PROFILE to make one to share."
  exit
fi
xcrun notarytool submit "$W/$NAME.dmg" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$W/$NAME.dmg"   # fails if Apple didn't accept it
spctl --assess --type open --context context:primary-signature --verbose=2 "$W/$NAME.dmg"
mv "$W/$NAME.dmg" "$NAME.dmg"
echo "ready to share: $PWD/$NAME.dmg"
