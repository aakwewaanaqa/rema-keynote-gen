# 🐱 Rema Keynote 產生器

嗨，辛苦了！服事已經很忙，還要學新軟體，一定不輕鬆。
我是陪你的小貓 🐾 這個小工具就是想幫你省點力氣——不用擔心，照著點就好。

## 🌷 它可以幫你做什麼

- 📖 **查經文**：輸入經文（例如「約3:16」），就能把好幾個譯本一起查出來，再一鍵做成 Keynote 投影片
- 🎵 **歌詞整理**：把中、英、韓混在一起的歌詞，整理成一頁一頁對齊的歌詞檔
- 🖼️ **歌詞產生 Keynote**：選好範本和歌詞資料夾，整批歌詞自動做成投影片圖片
- 🔍 **從 Spotlight 查經文**：不用先打開 App，按 ⌘ + 空白鍵、打「查經文」，再輸入經文（例如「詩23」），查詢結果視窗就會跳出來，也會存進查詢記錄

> 🔍 Spotlight 找不到「查經文」的話，先把 App 打開一次再關掉，等一下下就會出現了。

不會用也沒關係，第一次打開「查經文」時，畫面上會有小小的提示卡片 💡 告訴你每一步要按哪裡。看懂了按 × 收起來就好。

## 🏠 怎麼拿到 App

兩種方式，挑一種就好，不用擔心選錯——兩種都是同一個 App。

**方法一：用同工給你的 `install.command`（會自己更新，最省心）**

1. 雙擊 `install.command`
   （如果跳出「無法打開」，不用緊張：按右鍵 → 打開；或到「系統設定 → 隱私權與安全性」按「強制打開」）
2. 第一次會跳出要安裝「Command Line Tools」的視窗，按「安裝」，等它裝完後，**再雙擊一次** `install.command`
3. 裝好後 App 會自己打開 🎉
4. 之後每次要用，就雙擊資料夾裡的 `start.command`，它會自動更新到最新版再打開

**方法二：直接下載（最簡單）**

1. 打開 [下載頁面](https://github.com/aakwewaanaqa/rema-keynote-gen/releases/latest)，下載 `AdvancedBibleQueryApp-x.y.z.zip`
2. 雙擊解壓縮，把 `AdvancedBibleQueryApp.app` 拖進「應用程式」資料夾
3. 雙擊打開就能用（已經通過 Apple 的安全檢查，不會跳警告）

下載的版本不會自己更新，有新版本時回到下載頁面再下載一次就好。

> 如果方法一裝不起來，或是電腦比較舊，用方法二就可以了，功能完全一樣 😊
> 想知道自己的電腦適合哪一種，可以看最後面「給幫忙安裝、維護的同工」。

## 🔔 第一次產生 Keynote 時

Mac 會跳出視窗問「是否允許控制 Keynote」，請按「**好**」。
這是讓小工具幫你把內容放進投影片，只會問這一次，不用擔心。

## 📝 歌詞檔怎麼寫（用「歌詞產生 Keynote」時才需要）

如果你是用「歌詞整理」做出歌詞檔，它已經幫你寫好了，可以跳過這段 🐾
想自己寫的話，照著下面的範例改就好：

- 檔案是 `.txt`，**檔名就是歌名**（做出來的資料夾會用這個名字）
- 最前面兩行是設定：`line` 是每張投影片放幾行，`placeholders` 是範本裡對應每一行的名字
- 每一段用 `# 段落名稱` 開始、`# end 段落名稱` 結束，每段會放進自己的資料夾
- 段落裡的空行，代表「換下一張投影片」（空行本身不會出現在投影片上）

完整範例：

```
#! line=3
#! placeholders=kr,cn,en

# Chorus

영광의 주님
榮光的 主神
You are Glorious

예수 영광의 주님
耶穌 榮光的 主神
Jesus You are glorious

# end Chorus

# Verse

주와 같은 분은 없네
世上無人 與你同等
There's no one can stand against.

# end Verse
```

某一行想要大一點、小一點或換字體？在那一行**最後面**加上 `# size=` 或 `font=` 就好，只會改那一行，其他行照範本不變：

```
日與夜 禱告的聲永不停歇 # size=80
Day and night, night and day let incense arise # size=45 font=HelveticaNeue-Bold
```

- `size` 是字的大小，`font` 是字體的英文名稱（例如 `STSongti-SC-Regular`、`HelveticaNeue-Bold`）
- 沒寫的就沿用範本原本的樣子；歌詞裡本來就有 `#`（例如「We're #1」）也不用擔心，不會被當成設定

做好之後會長這樣：

```
歌曲名稱/
  歌曲名稱.key      ← 整首歌的簡報，之後要改字可以直接打開來改（重新產生時舊檔會移到垃圾桶，不會不見）
  Chorus/
    Chorus.001.png
    Chorus.002.png
  Verse/
    Verse.001.png
```

服事辛苦了，願你做投影片的時間輕鬆一點 🐱💕

---

## 🧰 給幫忙安裝、維護的同工

以下是技術細節，一般使用不需要看。

### 電腦需求與安裝方式

- macOS 13 Ventura 以上（Apple Silicon 與 Intel Mac 都可以）、Keynote（App Store）、網路連線（查詢經文用）
- 使用提示卡片要 macOS 14 以上才會出現；macOS 13 一樣能正常使用，只是沒有提示

| macOS 版本 | 安裝方式 | 更新方式 |
| --- | --- | --- |
| 13.5 以上（Ventura 13.5、Sonoma、Sequoia、Tahoe…） | `install.command`（建議） | 雙擊 `start.command` 自動更新 |
| 13.0 ～ 13.4，或裝不了開發工具的電腦 | 下載 [Release](https://github.com/aakwewaanaqa/rema-keynote-gen/releases/latest) | 回 Release 頁面重新下載 |
| 12 Monterey 以下 | 不支援，請先升級 macOS | — |

`install.command` 會在本機編譯 App，需要 Swift 5.9 以上的 Command Line Tools，只能裝在 macOS 13.5 以上。
程式會下載到 `~/Documents/rema-keynote-gen`（在 Finder 按 `Cmd + Shift + O` 可以快速開啟文件夾）。

### 開發

整個專案都是 Swift（SwiftPM 套件在 `bin/ui/swift_app`），不需要 Ruby。

```
make run.ui            # 編譯、打包並開啟 App
make do.test.all       # 跑單元測試
make do.test.network   # 連同會打外部聖經網站的測試一起跑
make do.test.ui        # UI smoke test：真的跑 App，確認每個舊頁面都沒壞
make run.ui.debug      # 打包並開啟 Debug 版（錄教學影片用，有「提示（錄影）」選單）
```

本機聖經來源（麥可陳 cuv2）讀的是專案根目錄下的 `bible_src`，需要另外 `git clone https://github.com/michaelchanwahyan/bible_src.git`。

### 錄教學影片：顯示全部使用提示

使用提示用 Apple 的 TipKit 做在進階查詢的三個分頁，定義在 `Sources/RemaUI/Tips/RemaTips.swift`。
提示看過、關掉就不會再出現，錄影時用 Debug 版的開關讓它們每次都出現：

1. `make run.ui.debug`（= `bin/ui/swift_app/package_app.sh debug`，產出 `AdvancedBibleQueryApp-Debug.app` 並開啟）
2. 選單列「提示（錄影）」→ 勾「錄影模式：每次都顯示全部提示」→ 按「立即重新開啟」
3. 想讓提示回到第一次使用的狀態：「提示（錄影）」→「重置提示記錄並重新開啟」

也可以直接加啟動參數（只影響那一次）：
`AdvancedBibleQueryApp-Debug.app/Contents/MacOS/AdvancedBibleQueryApp -RemaDebugShowAllTips YES`
（重置用 `-RemaDebugResetTips YES`）。Release 版（`package_app.sh`、`release_app.sh`）沒有這個選單。

### 程式碼放在哪

程式碼依「角色」分資料夾（都在 `bin/ui/swift_app/Sources/` 底下）：

```
AdvancedBibleQueryApp/            執行檔：只有 main.swift，呼叫 RemaUI 的 RemaAppLauncher.run()

RemaUI/                           SwiftUI 介面（library；Xcode 看 #Preview 時 scheme 選 RemaUI）
├── App/          App（各視窗的 WindowGroup）、RemaAppLauncher（啟動流程）
├── Views/        畫面
│   ├── Home/         首頁
│   ├── BibleQuery/   查經文：BibleQueryView（查詢／記錄／經文查詢結果三分頁）、結果獨立視窗
│   ├── Lyrics/       歌詞整理、歌詞產生 Keynote
│   └── Components/   共用元件（FlowLayout、錯誤詳情、查詢中彈窗、空狀態提示）
├── Models/       資料型別（Codable struct／enum，只有資料）
├── Stores/       ObservableObject：畫面狀態、存檔（UserDefaults）
├── Services/     呼叫 RemaCore 做有副作用的事（查詢、產生 Keynote）
├── Pure/         純函式（不碰檔案、網路、UI）
├── Tips/         使用提示（TipKit，macOS 14 以上才顯示）、Debug 版的錄影開關
├── Previews/     #Preview 和假資料（PreviewSamples）
└── Testing/      UI smoke test

RemaCore/                         核心邏輯（不依賴 UI，單元測試都測這裡）
├── Models/       資料型別（書卷表、經文、查詢結果、RemaError）
├── Pure/         純函式：查詢語法（SearchDsl）、範本代換（BibleTemplate）、歌詞解析（LyricsParser）
├── Query/        查經文的流程（同時查多個來源、合併結果）
├── Services/     各聖經來源（網路／本機 bible_src）、HTTP、HTML 解析
├── Keynote/      操作 Keynote（osascript）、經文／歌詞批次產生投影片
└── Support/      RemaPaths（專案根目錄、bible_src 位置）
```

新功能照這個分：資料型別放 `Models/`、可以單獨測試的計算放 `Pure/`、畫面放 `Views/`、要看版面的 Preview 放 `Previews/`。

### UI smoke test（給 AI agent real run 用）

加了新功能之後，跑 `make do.test.ui`（= `bin/ui/swift_app/ui_smoke.sh`）確認舊頁面沒壞：

1. 打包出真的 `.app`，以 smoke 模式啟動（UserDefaults 改用獨立的 suite，不會動到平常的資料）
2. 先塞入舊版存檔 `Tests/UISmoke/fixtures/legacy_state.json`，驗證升級後舊資料還讀得出來
3. 依序打開首頁、進階查詢（查詢／記錄／經文查詢結果三個分頁）、查詢結果視窗、歌詞整理、歌詞產生 Keynote，每頁截圖，
   用 accessibility＋Vision OCR 抓畫面上的文字，比對 `Tests/UISmoke/expectations.json`
4. 輸出到 `bin/ui/swift_app/.build/ui-smoke/`：`report.json` 和各頁 PNG

結束代碼 0 = 全部通過、1 = 有頁面不通過（原因寫在 report.json 的 `problems`）、2 = 逾時、其他 = 閃退。
agent 跑完除了看結束代碼，也要打開每張 PNG 確認版面沒跑掉。
新增頁面時：在 `Sources/RemaUI/Testing/UISmoke.swift` 的流程加一步，並在 `expectations.json` 加對應的 key。
存檔格式改了的話不要改 `legacy_state.json`，它代表升級前使用者電腦上的資料。
