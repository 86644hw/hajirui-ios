#!/usr/bin/env bash
# Linux 上交叉编译 iOS arm64 并打包未签名 IPA。
# 依赖：clang(18+)、lld(ld64.lld)、iPhoneOS SDK、可选 imagemagick(生成图标)
set -euo pipefail
cd "$(dirname "$0")"

APP_DISPLAY="${APP_DISPLAY:-哈基瑞}"
EXEC_NAME="Hajirui"
BUNDLE_ID="${BUNDLE_ID:-me.dalao.hajirui}"
VERSION="${VERSION:-1.0.8}"
BUILD_VERSION="${BUILD_VERSION:-1}"
MIN_IOS="${MIN_IOS:-15.0}"
SDK_DIR="${SDK_DIR:-$PWD/sdks/iPhoneOS16.5.sdk}"
OUT="build"
APP="$OUT/Payload/$APP_DISPLAY.app"
CC="${CC:-clang}"

[ -d "$SDK_DIR" ] || { echo "缺少 iOS SDK：$SDK_DIR" >&2; exit 1; }
[ -f "Resources/control_catalog.json" ] || { echo "缺少 control_catalog.json" >&2; exit 1; }

rm -rf "$OUT"
mkdir -p "$APP"

echo "[1/4] 编译 arm64"
"$CC" -target "arm64-apple-ios${MIN_IOS}" -isysroot "$SDK_DIR" \
      -fobjc-arc -O2 -Wno-unused-parameter -I ObjC \
      ObjC/*.m \
      -fuse-ld=lld -Wl,-platform_version -Wl,ios -Wl,"${MIN_IOS}" -Wl,"${MIN_IOS}" \
      -framework Foundation -framework UIKit \
      -o "$APP/$EXEC_NAME"

echo "[2/4] 资源"
cp Resources/control_catalog.json "$APP/"
if command -v convert >/dev/null 2>&1; then
  for pair in "Icon-60@2x:120" "Icon-60@3x:180" "Icon-76@1x:76" "Icon-76@2x:152" "Icon-83.5@2x:167"; do
    name="${pair%%:*}"
    px="${pair##*:}"
    convert "Resources/AppIcon.png" -resize "${px}x${px}" "$APP/${name}.png"
  done
else
  echo "    未安装 imagemagick，跳过图标"
fi

echo "[3/4] Info.plist"
cat > "$APP/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>zh_CN</string>
  <key>CFBundleDisplayName</key><string>${APP_DISPLAY}</string>
  <key>CFBundleExecutable</key><string>${EXEC_NAME}</string>
  <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>${APP_DISPLAY}</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD_VERSION}</string>
  <key>CFBundleIcons</key>
  <dict>
    <key>CFBundlePrimaryIcon</key>
    <dict>
      <key>CFBundleIconFiles</key>
      <array>
        <string>Icon-60</string>
        <string>Icon-60@2x</string>
        <string>Icon-60@3x</string>
      </array>
    </dict>
  </dict>
  <key>LSRequiresIPhoneOS</key><true/>
  <key>MinimumOSVersion</key><string>${MIN_IOS}</string>
  <key>UIUserInterfaceStyle</key><string>Dark</string>
  <key>UIStatusBarStyle</key><string>UIStatusBarStyleLightContent</string>
  <key>UIViewControllerBasedStatusBarAppearance</key><false/>
  <key>UILaunchScreen</key><dict/>
  <key>UISupportedInterfaceOrientations</key>
  <array><string>UIInterfaceOrientationPortrait</string></array>
  <key>NSAppTransportSecurity</key>
  <dict><key>NSAllowsArbitraryLoads</key><true/></dict>
  <key>UIFileSharingEnabled</key><true/>
</dict>
</plist>
PLIST

echo "[4/4] 打包"
IPA="${APP_DISPLAY}_${VERSION}_unsigned.ipa"
( cd "$OUT" && rm -f ./*.ipa && zip -qry "$IPA" Payload )
echo "✅ $PWD/$OUT/$IPA"
du -h "$OUT/$IPA"
file "$APP/$EXEC_NAME"