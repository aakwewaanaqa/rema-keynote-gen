import SwiftUI

// 進階查詢（Views/BibleQuery/BibleQueryView.swift 跟三個分頁）的 Preview。
// 整個視窗用不碰 UserDefaults 的 BibleSearchResultStore(previewResults:)，不會讀到或蓋掉真的存檔；
// 「查詢」「重新查詢」在 Preview 裡會真的連網查。
// 單獨的分頁 Preview 不傳 actions，所以重新查詢、另開視窗、產生 Keynote 按鈕不會出現。
// Xcode 看 Preview 時，上方 scheme 要選 RemaUI（選執行檔的 scheme 會出現 ENABLE_DEBUG_DYLIB 錯誤）

@MainActor
private func previewStore(_ results: [BibleSearchResult] = [PreviewSamples.john316, PreviewSamples.psalm23]) -> BibleSearchResultStore {
    BibleSearchResultStore(previewResults: results, placeholders: PreviewSamples.placeholders, searchDsl: "約3:16")
}

#Preview("視窗：1. 查詢頁") {
    BibleQueryView(initialTab: .query)
        .environmentObject(previewStore())
        .frame(width: 1000, height: 680)
}

#Preview("視窗：2. 記錄頁") {
    BibleQueryView(initialTab: .history)
        .environmentObject(previewStore())
        .frame(width: 1000, height: 680)
}

#Preview("視窗：3. 結果 ＆ placeholders 頁") {
    BibleQueryView(initialTab: .result)
        .environmentObject(previewStore())
        .frame(width: 1000, height: 680)
}

#Preview("第一次使用：記錄頁（空）") {
    BibleQueryView(initialTab: .history)
        .environmentObject(previewStore([]))
        .frame(width: 1000, height: 680)
}

#Preview("第一次使用：結果頁（空）") {
    BibleQueryView(initialTab: .result)
        .environmentObject(previewStore([]))
        .frame(width: 1000, height: 680)
}

#Preview("分頁：結果（不連動作）") {
    ResultPage(result: PreviewSamples.psalm23, placeholders: .constant(PreviewSamples.placeholders))
        .frame(width: 1000, height: 600)
}
