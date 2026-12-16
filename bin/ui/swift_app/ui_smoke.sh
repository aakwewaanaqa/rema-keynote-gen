#!/bin/bash
# UI smoke test（real run）：加新功能之後，用真的 App 把每個舊頁面都打開，確認沒壞掉。
# 給 AI agent 跟人都能跑；不會碰到平常使用的資料（smoke 模式用獨立的 UserDefaults suite）。
#
# 做的事：
#   1. 用 package_app.sh 打包出真的 .app（加 --no-build 可略過，直接用現有的 .app）
#   2. 以 smoke 模式啟動：先塞入舊版存檔（Tests/UISmoke/fixtures/legacy_state.json），
#      再依序打開首頁、進階查詢、查詢結果、歌詞整理、歌詞產生 Keynote
#   3. 每頁截圖、抓畫面文字，比對 Tests/UISmoke/expectations.json
#   4. 輸出 report.json 跟各頁 PNG，印出摘要
#
# 用法：./ui_smoke.sh [--no-build] [輸出資料夾]
# 結束代碼：0 全部通過、1 有頁面不通過、2 逾時、其他 = App 閃退／被系統砍掉
#
# agent 請注意：通過不代表畫面正確，請再用圖片檢視工具看一下輸出資料夾裡的每張 PNG，
# 確認版面沒有跑掉、沒有不該出現的錯誤訊息。
set -uo pipefail
cd "$(dirname "$0")"

BUILD=1
if [ "${1:-}" = "--no-build" ]; then BUILD=0; shift; fi
OUT="${1:-$PWD/.build/ui-smoke}"
APP_BIN="$PWD/AdvancedBibleQueryApp.app/Contents/MacOS/AdvancedBibleQueryApp"

if [ "$BUILD" = 1 ]; then
  ./package_app.sh >/dev/null || { echo "打包失敗（跑 ./package_app.sh 看詳細錯誤）"; exit 3; }
fi
[ -x "$APP_BIN" ] || { echo "找不到 $APP_BIN，請先跑 ./package_app.sh"; exit 3; }

rm -rf "$OUT" && mkdir -p "$OUT"
mkdir -p /tmp/rema-ui-smoke/歌詞   # fixture 裡記住的歌詞資料夾，讓頁面能正常算出 .txt 數量

echo "==> real run：$APP_BIN"
# -ApplePersistenceIgnoreState：不要還原上次關掉時開著的視窗，不然畫面上會多出舊視窗干擾檢查
REMA_UI_SMOKE_OUT="$OUT" \
REMA_UI_SMOKE_FIXTURE="$PWD/Tests/UISmoke/fixtures/legacy_state.json" \
REMA_UI_SMOKE_EXPECT="$PWD/Tests/UISmoke/expectations.json" \
  "$APP_BIN" -ApplePersistenceIgnoreState YES >"$OUT/app.log" 2>&1
STATUS=$?

if [ ! -f "$OUT/report.json" ]; then
  echo "App 沒有產出 report.json（結束代碼 ${STATUS}，可能閃退），log：$OUT/app.log"
  tail -30 "$OUT/app.log"
  exit "$([ "${STATUS}" = 0 ] && echo 4 || echo "${STATUS}")"
fi

# 摘要：每頁一行，不通過的列出原因
/usr/bin/osascript -l JavaScript -e '
  function run(argv) {
    const r = JSON.parse($.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null).js);
    const lines = r.pages.map(p => (p.ok ? "  ✅ " : "  ❌ ") + p.name +
      (p.screenshot ? "  → " + argv[1] + "/" + p.screenshot : "") +
      (p.problems.length ? "\n       " + p.problems.join("\n       ") : ""));
    return lines.join("\n") + "\n已存資料筆數：" + r.persistedResultCount;
  }' "$OUT/report.json" "$OUT"

echo "==> report：$OUT/report.json"
if [ "${STATUS}" = 0 ]; then echo "==> 全部通過"; else echo "==> 不通過（結束代碼 ${STATUS}）"; fi
exit "${STATUS}"
