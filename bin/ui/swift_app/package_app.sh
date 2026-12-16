#!/bin/bash
# 把 SwiftPM 產出的裸執行檔包成正式的 .app bundle（含 Info.plist、bundle identifier）
# 並做 ad-hoc 簽章。ShareLink 的 AirDrop、LINE 等第三方分享擴充只認得
# 「有 bundle identifier、經過簽章」的 App，裸執行檔（swift run / .build 底下的 binary）
# 幾乎不會被系統列進分享清單，這支腳本解決的就是這件事。
#
# 用法：./package_app.sh          → Release 版 AdvancedBibleQueryApp.app（平常用、smoke test 用）
#       ./package_app.sh debug    → Debug 版 AdvancedBibleQueryApp-Debug.app（錄教學影片用：
#                                   多一個「提示（錄影）」選單，見 Sources/RemaUI/Tips/DebugTipsCommands.swift）
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="AdvancedBibleQueryApp"
BUILD_CONFIG="${1:-release}"
case "$BUILD_CONFIG" in
  release) APP_BUNDLE="$APP_NAME.app" ;;
  debug)   APP_BUNDLE="$APP_NAME-Debug.app" ;;
  *) echo "用法: ./package_app.sh [release|debug]"; exit 1 ;;
esac

echo "==> swift build -c $BUILD_CONFIG"
swift build -c "$BUILD_CONFIG"

BIN_PATH=".build/$BUILD_CONFIG/$APP_NAME"

echo "==> 重建 $APP_BUNDLE"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp Info.plist "$APP_BUNDLE/Contents/Info.plist"

# 把執行檔裡記錯的 SDK 版本改回實際版本，不然 App 會被當成舊 App、沒有新的玻璃質感（說明見 fix_sdk_version.sh）
./fix_sdk_version.sh "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

echo "==> ad-hoc 簽章"
codesign --force --deep --sign - "$APP_BUNDLE"

# Debug 版跟 Release 版是同一個 bundle identifier，只註冊 Release 版，免得「打開方式」選到 Debug 版
if [ "$BUILD_CONFIG" = release ]; then
  echo "==> 向 Launch Services 註冊"
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$PWD/$APP_BUNDLE"
fi

echo "==> 完成: $APP_BUNDLE"
echo "    以後開這個 App 請直接開 $APP_BUNDLE (例如 open $APP_BUNDLE), 不要再用 swift run。"
