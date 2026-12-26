#!/bin/bash
# Builds build/TelexKey-<version>.dmg.
# With a "Developer ID Application" certificate the DMG is also notarized, so it opens on any Mac.
# Store the notarization login once (it asks for an app-specific password):
#   xcrun notarytool store-credentials TelexKey --apple-id <Apple ID> --team-id <Team ID>
# NOTARY_PROFILE: another profile name.
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="$(security find-identity -v -p codesigning | awk '/Developer ID Application/ { print $2; exit }')"
if [ -n "$IDENTITY" ]; then
  RELEASE=1 SIGN_IDENTITY="$IDENTITY" ./scripts/build-app.sh
else
  RELEASE=1 ./scripts/build-app.sh
fi

APP=build/TelexKey.app
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")"
DMG="build/TelexKey-$VERSION.dmg"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/TelexKey.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -ov -volname TelexKey -srcfolder "$STAGE" -format UDZO "$DMG"

if [ -z "$IDENTITY" ]; then
  IDENTITY="$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')"
  [ -n "$IDENTITY" ] && codesign --force --sign "$IDENTITY" "$DMG"
  echo "Built $DMG"
  echo "No Developer ID Application certificate: other Macs will block this DMG."
  exit 0
fi

codesign --force --timestamp --sign "$IDENTITY" "$DMG"
xcrun notarytool submit "$DMG" --keychain-profile "${NOTARY_PROFILE:-TelexKey}" --wait
xcrun stapler staple "$DMG"
spctl --assess --type open --context context:primary-signature --verbose "$DMG"
echo "Built and notarized $DMG"
