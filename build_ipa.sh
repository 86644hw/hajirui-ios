#!/usr/bin/env bash
# 一键产出未签名 IPA（Payload/哈基瑞.app → 哈基瑞_1.0.8_unsigned.ipa）
# 需要 macOS + Xcode Command Line Tools。Windows/Linux 请用 .github/workflows/build-ipa.yml。
set -euo pipefail
cd "$(dirname "$0")"

APP_DISPLAY="${APP_DISPLAY:-哈基瑞}"
EXEC_NAME="Hajirui"
BUNDLE_ID="${BUNDLE_ID:-me.dalao.hajirui}"
VERSION="${VERSION:-1.0.8}"
BUILD_VERSION="${BUILD_VERSION:-1}"
MIN_IOS="${MIN_IOS:-15.0}"
SIGN_ID="${SIGN_ID:-}"   # 留空=不签名，交给 Sideloadly / Esign / AltStore 自签

if ! command -v xcrun >/dev/null 2>&1; then
  echo "❌ 本脚本需要 macOS + Xcode；没有 Mac 就用 GitHub Actions（.github/workflows/build-ipa.yml）出包" >&2
  exit 1
fi

OUT="build"
APP="$OUT/Payload/$APP_DISPLAY.app"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"

rm -rf "$OUT"
mkdir -p "$APP"

echo "[1/5] 生成 AppIcon（1024 单尺寸）"
mkdir -p "$OUT/Assets.xcassets/AppIcon.appiconset"
sips -z 1024 1024 "Resources/AppIcon.png" --out "$OUT/Assets.xcassets/AppIcon.appiconset/icon-1024.png" >/dev/null
cat > "$OUT/Assets.xcassets/Contents.json" <<'JSON'
{"info":{"author":"xcode","version":1}}
JSON
cat > "$OUT/Assets.xcassets/AppIcon.appiconset/Contents.json" <<'JSON'
{"images":[{"filename":"icon-1024.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}
JSON

echo "[2/5] 编译 arm64 可执行文件"
xcrun -sdk iphoneos swiftc \
  -target "arm64-apple-ios${MIN_IOS}" \
  -sdk "$SDK" \
  -swift-version 5 \
  -O -parse-as-library \
  Sources/*.swift \
  -o "$APP/$EXEC_NAME"

echo "[3/5] 拷贝资源 + 编译 Assets.car"
cp Resources/control_catalog.json "$APP/"
xcrun actool "$OUT/Assets.xcassets" --compile "$APP" \
  --platform iphoneos \
  --minimum-deployment-target "$MIN_IOS" \
  --target-device iphone \
  --app-icon AppIcon \
  --output-partial-info-plist "$OUT/icon-info.plist" >/dev/null

echo "[4/5] 写 Info.plist"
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
  <key>LSRequiresIPhoneOS</key><true/>
  <key>MinimumOSVersion</key><string>${MIN_IOS}</string>
  <key>UIFileSharingEnabled</key><true/>
  <key>UILaunchScreen</key><dict/>
  <key>UISupportedInterfaceOrientations</key>
  <array><string>UIInterfaceOrientationPortrait</string></array>
  <key>NSAppTransportSecurity</key>
  <dict>
    <key>NSAllowsArbitraryLoads</key><true/>
  </dict>
</dict>
</plist>
PLIST

echo "[5/5] 打包 IPA"
SUFFIX="unsigned"
if [ -n "$SIGN_ID" ]; then
  /usr/bin/codesign --force --timestamp=none --sign "$SIGN_ID" "$APP"
  SUFFIX="signed"
fi
IPA="${APP_DISPLAY}_${VERSION}_${SUFFIX}.ipa"
( cd "$OUT" && rm -f ./*.ipa && /usr/bin/zip -qry "$IPA" Payload )

echo "✅ 完成：$PWD/$OUT/$IPA"
/usr/bin/du -h "$OUT/$IPA"