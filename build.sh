#!/bin/bash
# build.sh — 编译并打包「进程守护.app」
set -e
cd "$(dirname "$0")"

APP="进程守护.app"
BIN="$APP/Contents/MacOS/ProcessGuard"

echo "==> 编译 Swift 源码"
swiftc -O -parse-as-library -target arm64-apple-macosx14.0 \
  -framework SwiftUI -framework AppKit \
  -o ProcessGuard MacGuardApp.swift Metrics.swift Monitor.swift ContentView.swift

echo "==> 组装 .app 结构"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ProcessGuard "$BIN"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>进程守护</string>
  <key>CFBundleDisplayName</key><string>进程守护</string>
  <key>CFBundleIdentifier</key><string>local.jinxiao.processguard</string>
  <key>CFBundleExecutable</key><string>ProcessGuard</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>2</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
</dict>
</plist>
PLIST

if [ -f AppIcon.icns ]; then cp AppIcon.icns "$APP/Contents/Resources/"; fi
if [ -f menubar-icon.svg ]; then cp menubar-icon.svg "$APP/Contents/Resources/"; fi

echo "==> 临时签名"
codesign --force --deep --sign - "$APP"

echo "==> 完成: $(pwd)/$APP"
