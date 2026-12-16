import SwiftUI
import TipKit

// 使用提示（Apple TipKit）。TipKit 要 macOS 14 以上，但 App 支援到 macOS 13（Package.swift、Info.plist），
// 所以提示 struct 都標 @available(macOS 14, *)，畫面上一律透過 .remaPopoverTip(...) / RemaInlineTip(...) 掛，
// 這兩個在 macOS 13 什麼都不做：舊系統照常運作，只是沒有提示。
//
// 提示一覽（加新提示：在 RemaTip 加一個 case、寫一個 Tip struct、在下面兩個 switch 補上）：
//   query            查詢分頁的「查詢」按鈕（popover，往下長）
//   history          記錄分頁表格上方（卡片 TipView）
//   requery          結果分頁經文下方、譯本開關＋重新查詢那排的上面（卡片 TipView）
//   generateKeynote  結果分頁 placeholders 下方、「產生 Keynote」那排的上面（卡片 TipView）
//
// 為什麼結果頁用卡片、查詢頁用 popover（實測）：
// - macOS 上 popoverTip 的 arrowEdge 改了位置也不變，系統都把提示放在按鈕上方，會伸出視窗邊緣。
//   查詢按鈕只有一個、伸出一點還好；結果頁的按鈕都擠在視窗右下角，popover 會伸出視窗或蓋住 placeholders 表格，
//   卡片放在對應那排上方比較清楚，錄影也比較乾淨
//
// 錄影用的「每次都顯示全部提示」只有 Debug 版有，見 DebugTipsCommands.swift

enum RemaTip {
    case query, history, requery, generateKeynote
}

@available(macOS 14, *)
struct QueryTip: Tip {
    var title: Text { Text("查經文") }
    var message: Text? { Text("輸入經文（例如「約3:16」「詩23」），或點下面的書卷選章，再按「查詢」。查到後會自動跳到結果。") }
    var image: Image? { Image(systemName: "magnifyingglass") }
}

@available(macOS 14, *)
struct HistoryTip: Tip {
    var title: Text { Text("查詢記錄") }
    var message: Text? { Text("查過的經文都在這裡，最新的在最上面。點一列就能打開那筆結果；按垃圾桶或右鍵可以刪除。") }
    var image: Image? { Image(systemName: "clock") }
}

@available(macOS 14, *)
struct RequeryTip: Tip {
    var title: Text { Text("換譯本重查") }
    var message: Text? { Text("在下面這排多勾或取消譯本，再按「重新查詢」，就會用同一段經文重新查一次。原本那筆記錄會留著。") }
    var image: Image? { Image(systemName: "arrow.clockwise") }
}

@available(macOS 14, *)
struct GenerateKeynoteTip: Tip {
    var title: Text { Text("產生 Keynote") }
    var message: Text? { Text("按下面的「產生 Keynote」，會把這段經文依上面的 placeholder 套進 Keynote 範本，接著請你選範本、母片和輸出資料夾。") }
    var image: Image? { Image(systemName: "play.rectangle") }
}

extension View {
    /// 在這個元件旁邊用 popover 顯示提示；macOS 13 原樣不動
    @ViewBuilder
    func remaPopoverTip(_ tip: RemaTip, arrowEdge: Edge = .top) -> some View {
        if #available(macOS 14, *) {
            switch tip {
            case .query: popoverTip(QueryTip(), arrowEdge: arrowEdge)
            case .history: popoverTip(HistoryTip(), arrowEdge: arrowEdge)
            case .requery: popoverTip(RequeryTip(), arrowEdge: arrowEdge)
            case .generateKeynote: popoverTip(GenerateKeynoteTip(), arrowEdge: arrowEdge)
            }
        } else {
            self
        }
    }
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
