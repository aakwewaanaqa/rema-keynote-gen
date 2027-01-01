#!/bin/bash
# 產生 App Intents 的 metadata（<App>.app/Contents/Resources/Metadata.appintents），package_app.sh、release_app.sh 在簽章前呼叫。
#
# 為什麼要自己做：Spotlight／捷徑 App／Siri 是讀 bundle 裡的 Metadata.appintents 才知道 App 有哪些
# AppIntent、AppShortcutsProvider（見 Sources/AdvancedBibleQueryApp/LookupVerseIntent.swift），
# 不是執行時才去問 App。Xcode 專案會在建置時自動跑 appintentsmetadataprocessor，SwiftPM 不會，
# 所以這裡照 Xcode 的做法手動跑一次（參數對照 Xcode build log 裡的同一個指令）：
#   1. 編譯時加 APPINTENTS_SWIFT_FLAGS（見下面），讓 swiftc 多輸出 *.swiftconstvalues
#      （記錄哪些型別符合 AppIntent 等協定、title／phrases 這些常數值）
#   2. 用 appintentsmetadataprocessor 把 swiftconstvalues + 原始碼 + 執行檔轉成 Metadata.appintents
#
# 只處理執行檔 target（AdvancedBibleQueryApp）這一個模組，所以 intent 都要寫在那個 target 裡。
#
# 用法（先 source 拿到編譯參數，編完再呼叫）：
#   source ./gen_appintents_metadata.sh
#   swift build -c release "${APPINTENTS_SWIFT_FLAGS[@]}"
#   ./gen_appintents_metadata.sh <release|debug> <App bundle 路徑> <執行檔路徑>
APPINTENTS_SWIFT_FLAGS=(
  -Xswiftc -emit-const-values
  -Xswiftc -const-gather-protocols-list -Xswiftc "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/appintents_protocols.json"
)
# 被 source 時只提供上面的參數
[[ "${BASH_SOURCE[0]}" != "$0" ]] && return 0

set -euo pipefail
cd "$(dirname "$0")"

CONFIG="${1:?用法: ./gen_appintents_metadata.sh <release|debug> <App bundle> <執行檔>}"
APP_BUNDLE="${2:?缺少 App bundle 路徑}"
BIN="${3:?缺少執行檔路徑}"
MODULE="AdvancedBibleQueryApp"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" Info.plist)"
MIN_VERSION="$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" Info.plist)"

WORK=".build/appintents-$CONFIG"
rm -rf "$WORK"
mkdir -p "$WORK"

# swiftconstvalues 在 SwiftPM 的中間產物資料夾裡（位置是 SwiftPM 內部細節，目前是
# .build/out/Intermediates.noindex/.../Release/AdvancedBibleQueryApp-p.build/Objects-normal/<arch>/）。
# .build 底下常有舊的同名檔（Xcode 開 Package 時的 .build/xcode、以前 universal 編譯的 x86_64……），
# 所以取「最新修改」的那份所在的資料夾，也就是剛剛這次 swift build 的產物。
# metadata 跟架構無關，universal 編譯時取其中一個架構的就好
CONFIG_DIR="$(tr '[:lower:]' '[:upper:]' <<< "${CONFIG:0:1}")${CONFIG:1}"   # release → Release
NEWEST="$(find .build -name '*.swiftconstvalues' -path "*/$CONFIG_DIR/$MODULE-*" -print0 2>/dev/null \
  | xargs -0 ls -t 2>/dev/null | head -1)"
if [ -z "$NEWEST" ]; then
  echo "找不到 $MODULE 的 .swiftconstvalues：swift build 有加 APPINTENTS_SWIFT_FLAGS 嗎？" >&2
  exit 1
fi
FIRST_ARCH_DIR="$(cd "$(dirname "$NEWEST")" && pwd)"
find "$FIRST_ARCH_DIR" -maxdepth 1 -name '*.swiftconstvalues' > "$WORK/ConstValuesFileList"
find "$PWD/Sources/$MODULE" -name '*.swift' > "$WORK/SwiftFileList"

DEVELOPER_DIR="$(xcode-select -p)"
ARCH="$(basename "$FIRST_ARCH_DIR")"
xcrun appintentsmetadataprocessor \
  --toolchain-dir "$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain" \
  --module-name "$MODULE" \
  --sdk-root "$(xcrun --sdk macosx --show-sdk-path)" \
  --xcode-version "$(xcodebuild -version | awk '/Build version/ {print $3}')" \
  --platform-family macOS \
  --deployment-target "$MIN_VERSION" \
  --bundle-identifier "$BUNDLE_ID" \
  --output "$APP_BUNDLE/Contents/Resources" \
  --target-triple "$ARCH-apple-macos$MIN_VERSION" \
  --binary-file "$BIN" \
  --source-file-list "$WORK/SwiftFileList" \
  --swift-const-vals-list "$WORK/ConstValuesFileList" \
  --compile-time-extraction \
  --deployment-aware-processing \
  --no-app-shortcuts-localization \
  2>&1 | grep -v -e 'Starting App Intents metadata extraction' -e 'Metadata root:' || true

if [ ! -f "$APP_BUNDLE/Contents/Resources/Metadata.appintents/extract.actionsdata" ]; then
  echo "App Intents metadata 沒產生出來（上面應該有 appintentsmetadataprocessor 的錯誤訊息）" >&2
  exit 1
fi
echo "    App Intents metadata：$APP_BUNDLE/Contents/Resources/Metadata.appintents"
