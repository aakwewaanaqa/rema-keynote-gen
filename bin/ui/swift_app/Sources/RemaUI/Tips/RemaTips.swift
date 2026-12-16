import SwiftUI
import TipKit

// 使用提示（Apple TipKit）。TipKit 要 macOS 14 以上，但 App 支援到 macOS 13（Package.swift、Info.plist），
// 所以提示 struct 都標 @available(macOS 14, *)，畫面上一律透過 RemaInlineTip(...) 掛，
// 它在 macOS 13 什麼都不做：舊系統照常運作，只是沒有提示。
//
// 提示一覽（加新提示：在 RemaTip 加一個 case、寫一個 Tip struct、在 RemaInlineTip 的 switch 補上）：
//   query            查詢分頁輸入框下面、譯本那排上面（卡片 TipView）
//   history          記錄分頁表格上方（卡片 TipView）
//   requery          結果分頁經文下方、譯本開關＋重新查詢那排的上面（卡片 TipView）
//   generateKeynote  結果分頁 placeholders 下方、「產生 Keynote」那排的上面（卡片 TipView）
//
// 為什麼全部用卡片、不用 popoverTip（實測）：
// - macOS 上 popoverTip 的 arrowEdge 改了位置也不變，系統自己決定提示往哪邊長，會伸出視窗邊緣
// - 查詢按鈕的 popover 實際在螢幕上被撐成一大片模糊面板、跑到視窗右邊外面，沒有貼在按鈕上
// 卡片放在對應的輸入框／按鈕那排旁邊，位置固定在視窗裡，錄影也比較乾淨。
// 卡片的文字要用位置描述（「上面的輸入框」「下面那排」），不要寫「按這裡」，免得讓人以為指著某個按鈕
//
// 錄影用的「每次都顯示全部提示」只有 Debug 版有，見 DebugTipsCommands.swift

enum RemaTip {
    case query, history, requery, generateKeynote
}

@available(macOS 14, *)
struct QueryTip: Tip {
    var title: Text { Text("查經文") }
    var message: Text? { Text("在上面的輸入框打經文（例如「約3:16」「詩23」），或從下面的書卷選章帶入，再按 Enter 或「查詢」就好。查到後會自動跳到結果。") }
    var image: Image? { Image(systemName: "magnifyingglass") }
}

@available(macOS 14, *)
struct HistoryTip: Tip {
    var title: Text { Text("查詢記錄") }
    var message: Text? { Text("查過的經文都會留在這裡，最新的在最上面。點一下那一列就能再打開；不需要的，按垃圾桶或右鍵就能刪掉。") }
    var image: Image? { Image(systemName: "clock") }
}

@available(macOS 14, *)
struct RequeryTip: Tip {
    var title: Text { Text("換譯本重查") }
    var message: Text? { Text("想多看或少看一個譯本嗎？在下面這排勾一勾，旁邊的按鈕會變成「用新譯本查詢」，按下去就會用同一段經文重新查一次。原本那筆記錄也會好好留著，不用擔心。") }
    var image: Image? { Image(systemName: "arrow.clockwise") }
}

@available(macOS 14, *)
struct GenerateKeynoteTip: Tip {
    var title: Text { Text("產生 Keynote") }
    var message: Text? { Text("按下面的「產生 Keynote」，就會照上面 Placeholders 的設定，把這段經文放進 Keynote 範本。接著照著跳出來的視窗，選範本、母片（投影片的版面）和存放的位置就好。") }
    var image: Image? { Image(systemName: "play.rectangle") }
}

/// 直接放在版面裡的提示卡片（TipView），關掉後就不佔位置；macOS 13 不顯示
struct RemaInlineTip: View {
    let tip: RemaTip

    init(_ tip: RemaTip) { self.tip = tip }

    var body: some View {
        if #available(macOS 14, *) {
            switch tip {
            case .query: TipView(QueryTip())
            case .history: TipView(HistoryTip())
            case .requery: TipView(RequeryTip())
            case .generateKeynote: TipView(GenerateKeynoteTip())
            }
        }
    }
}

enum RemaTips {
    /// App 啟動時呼叫一次（RemaAppLauncher），要在任何畫面出現之前
    @MainActor
    static func configure() {
        guard #available(macOS 14, *) else { return }

        #if DEBUG
        // 錄影用：重置提示記錄（必須在 Tips.configure 之前）、每次都顯示全部提示
        DebugTips.applyBeforeConfigure()
        #endif

        var options: [Tips.ConfigurationOption] = [
            // 使用者走到哪個畫面就顯示那裡的提示，不用等（預設也是 immediate，這裡寫明）
            .displayFrequency(.immediate),
        ]
        if let location = datastoreLocation {
            options.append(.datastoreLocation(.url(location)))
        }
        do {
            try Tips.configure(options)
        } catch {
            // 提示是輔助功能，設定失敗不影響 App 本身
            print("TipKit 設定失敗：\(error)")
        }
    }

    // 提示看過、關掉的記錄存在哪裡：
    // - UI smoke test：每次用暫存資料夾，不碰平常的記錄
    // - 沒有 bundle identifier 的裸執行檔（swift run、Xcode 直接執行）：TipKit 預設位置用不了，放 Application Support
    // - 其他（打包好的 .app）：nil = TipKit 預設位置
    @MainActor
    private static var datastoreLocation: URL? {
        if UISmoke.isActive {
            let dir = FileManager.default.temporaryDirectory
                .appendingPathComponent("rema-ui-smoke-tips-\(ProcessInfo.processInfo.processIdentifier)")
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        }
        guard Bundle.main.bundleIdentifier == nil else { return nil }
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AdvancedBibleQueryApp-debug/Tips", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
