#!/bin/zsh
# PopSelection 1.3 · Codex · build.sh output-directory
set -eu
cd "${0:A:h:h}"
app="$1/PopSelection.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>PopSelection</string>
<key>CFBundleIdentifier</key><string>io.github.goqivj.PopSelection</string>
<key>CFBundleExecutable</key><string>PopSelection</string>
<key>CFBundleIconFile</key><string>PopSelection.icns</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>4</string>
<key>CFBundleShortVersionString</key><string>1.3</string>
<key>LSMinimumSystemVersion</key><string>27.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
swiftc -target arm64-apple-macos27.0 -O main.swift Actions.swift -o "$app/Contents/MacOS/PopSelection"
"$app/Contents/MacOS/PopSelection" --icon "$1/PopSelection.iconset"
iconutil -c icns "$1/PopSelection.iconset" -o "$app/Contents/Resources/PopSelection.icns"
codesign -fs - "$app"
codesign --verify --deep --strict "$app"
