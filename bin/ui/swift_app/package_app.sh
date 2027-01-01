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

# 優先用 Apple Development 憑證簽：Spotlight／捷徑執行 App Intent（查經文）時，linkd 會拒絕沒有 Team ID 的 App
#（log：「Unable to get teamId ... Rejecting invalid client due to requiresValidatedBundle」，畫面上是
# LinkDaemon.ProcessRegistry.Errors error 0），ad-hoc 簽章沒有 Team ID。可用 SIGN_IDENTITY 環境變數指定別的憑證
IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Apple Development:[^"]*\)".*/\1/p' | head -1)}"

# Spotlight「查經文」的 App Intents metadata 只在「有憑證、也有 Xcode」時才產生：
# - 沒憑證只能 ad-hoc 簽，Spotlight 看得到「查經文」但一執行就失敗（見上面），不如不要出現
# - 同工用 install.command／start.command 在自己電腦編譯時通常只有 Command Line Tools，
#   沒有 appintentsmetadataprocessor、xcodebuild；不能因為這個讓整個 App 編譯失敗
APPINTENTS_SWIFT_FLAGS=()
WITH_APP_INTENTS=false
if [ -n "$IDENTITY" ] && xcrun --find appintentsmetadataprocessor >/dev/null 2>&1; then
  WITH_APP_INTENTS=true
  # APPINTENTS_SWIFT_FLAGS：讓編譯器多輸出 App Intents metadata 要用的檔案（說明見 gen_appintents_metadata.sh）
  source ./gen_appintents_metadata.sh
fi

echo "==> swift build -c $BUILD_CONFIG"
swift build -c "$BUILD_CONFIG" ${APPINTENTS_SWIFT_FLAGS[@]+"${APPINTENTS_SWIFT_FLAGS[@]}"}

BIN_PATH=".build/$BUILD_CONFIG/$APP_NAME"

echo "==> 重建 $APP_BUNDLE"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp Info.plist "$APP_BUNDLE/Contents/Info.plist"

# 把執行檔裡記錯的 SDK 版本改回實際版本，不然 App 會被當成舊 App、沒有新的玻璃質感（說明見 fix_sdk_version.sh）
./fix_sdk_version.sh "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Spotlight（⌘Space）查經文的捷徑要靠這份 metadata 才看得到（SwiftPM 不會自動產生）
if [ "$WITH_APP_INTENTS" = true ]; then
  echo "==> App Intents metadata"
  ./gen_appintents_metadata.sh "$BUILD_CONFIG" "$APP_BUNDLE" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
else
  echo "==> 略過 App Intents metadata（需要 Apple Development 憑證和 Xcode）：Spotlight 不會出現「查經文」，其他功能照常"
fi

if [ -n "$IDENTITY" ]; then
  echo "==> 簽章：$IDENTITY"
  codesign --force --deep --sign "$IDENTITY" "$APP_BUNDLE"
else
  echo "==> ad-hoc 簽章（找不到 Apple Development 憑證）"
  codesign --force --deep --sign - "$APP_BUNDLE"
fi

# Debug 版跟 Release 版是同一個 bundle identifier，只註冊 Release 版，免得「打開方式」選到 Debug 版
if [ "$BUILD_CONFIG" = release ]; then
  echo "==> 向 Launch Services 註冊"
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$PWD/$APP_BUNDLE"
fi

echo "==> 完成: $APP_BUNDLE"
echo "    以後開這個 App 請直接開 $APP_BUNDLE (例如 open $APP_BUNDLE), 不要再用 swift run。"
