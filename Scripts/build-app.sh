#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
bin="$(swift build -c release --show-bin-path)"
app="$PWD/dist/WeTypeGloss.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/WeTypeGloss" "$app/Contents/MacOS/"
cp Sources/WeTypeGloss/Resources/* "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
<key>CFBundleIdentifier</key><string>local.liumingliang.WeTypeGloss</string>
<key>CFBundleName</key><string>WeTypeGloss</string>
<key>CFBundleExecutable</key><string>WeTypeGloss</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSUIElement</key><true/>
<key>NSHumanReadableCopyright</key><string>Dictionary derived from CC-CEDICT (CC BY-SA 4.0). See Resources/NOTICE.txt.</string>
</dict>
</plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign "${SIGN_IDENTITY:--}" --timestamp=none "$app"
codesign --verify --strict --verbose "$app"
echo "$app"
