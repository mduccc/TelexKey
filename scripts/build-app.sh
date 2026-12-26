#!/bin/bash
# Builds build/TelexKey.app for Apple silicon and Intel.
# SIGN_IDENTITY: name or hash of a code-signing identity. Default: Developer ID Application if you
# have one, then Apple Development, then an ad-hoc signature (macOS then asks for the permission
# again after every rebuild).
# RELEASE=1: marks a release build, which turns on Open at Login the first time it runs.
set -euo pipefail
cd "$(dirname "$0")/.."

find_identity() { security find-identity -v -p codesigning | awk -v kind="$1" 'index($0, kind) { print $2; exit }'; }
IDENTITY="${SIGN_IDENTITY:-$(find_identity 'Developer ID Application')}"
IDENTITY="${IDENTITY:-$(find_identity 'Apple Development')}"
IDENTITY="${IDENTITY:--}"

BUILD=(swift build -c release --product TelexKey --arch arm64 --arch x86_64)
"${BUILD[@]}"
APP=build/TelexKey.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$("${BUILD[@]}" --show-bin-path)/TelexKey" "$APP/Contents/MacOS/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cp Vendor/TelexCore/LICENSE "$APP/Contents/Resources/TelexCore-LICENSE.txt"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.latenightcoders.TelexKey</string>
  <key>CFBundleName</key><string>TelexKey</string>
  <key>CFBundleExecutable</key><string>TelexKey</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.2</string>
  <key>CFBundleVersion</key><string>3</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST

if [ "${RELEASE:-0}" = 1 ]; then
  /usr/libexec/PlistBuddy -c 'Add :TelexKeyRelease bool true' "$APP/Contents/Info.plist"
fi

# Notarization needs a secure timestamp; an ad-hoc signature cannot have one.
TIMESTAMP=--timestamp
[ "$IDENTITY" = "-" ] && TIMESTAMP=--timestamp=none
codesign --force --options runtime "$TIMESTAMP" --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "Built $APP"
