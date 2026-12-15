#!/bin/bash
# 修正 SwiftPM 產出的執行檔裡記錯的 SDK 版本（package_app.sh、release_app.sh 在簽章前呼叫）。
#
# SwiftPM 連結時把 LC_BUILD_VERSION 的 sdk 記成跟最低版本一樣（13.0），
# 但實際是用 Xcode 目前的 SDK（例如 27.2）編的。AppKit 看這個欄位決定外觀：
# 記成 13.0 就會以為是舊 App、為了相容關掉新的玻璃質感，所以 Xcode Preview 有質感、打包出來的 App 沒有。
# 這裡把 sdk 改回實際版本；最低支援版本（minos）照 Info.plist 的 LSMinimumSystemVersion 不變。
# 會讓原本的簽章失效，所以一定要在 codesign 之前跑。
#
# 用法：./fix_sdk_version.sh <執行檔路徑>（universal binary 也可以）
# 檢查：vtool -show-build <執行檔路徑>
set -euo pipefail
cd "$(dirname "$0")"

BIN="${1:?用法: ./fix_sdk_version.sh <執行檔路徑>}"
SDK_VERSION="$(xcrun --sdk macosx --show-sdk-version)"
MIN_VERSION="$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" Info.plist)"

# vtool 會提醒簽章失效，接下來本來就會重新簽，把那行警告濾掉
vtool -set-build-version macos "$MIN_VERSION" "$SDK_VERSION" -replace -output "$BIN" "$BIN" 2>&1 \
  | grep -v "code signature will be invalid" || true
# 上面的 || true 會連 vtool 本身失敗也吞掉，所以改完再確認一次（universal binary 每個架構都要對）
ACTUAL="$(vtool -show-build "$BIN" | awk '/sdk/ {print $2}' | sort -u)"
if [ "$ACTUAL" != "$SDK_VERSION" ]; then
  echo "SDK 版本沒改成功：執行檔裡是「${ACTUAL}」，應該是「${SDK_VERSION}」" >&2
  exit 1
fi
echo "    SDK 版本：$(vtool -show-build "$BIN" | awk '/sdk/ {print $2}' | sort -u | tr '\n' ' ')（最低 macOS ${MIN_VERSION}）"
