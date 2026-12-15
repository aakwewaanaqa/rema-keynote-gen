import SwiftUI

// 進階查詢新排版（Views/BibleQuery/Prototype/QueryPageLayout.swift）的 Preview
#Preview("視窗：1. 查詢頁") {
    QueryPageLayout(tab: .query, history: [PreviewSamples.john316], placeholders: PreviewSamples.placeholders)
        .frame(width: 1000, height: 680)
}

#Preview("視窗：2. 記錄頁") {
    QueryPageLayout(tab: .history, history: [PreviewSamples.john316, PreviewSamples.psalm23],
                    placeholders: PreviewSamples.placeholders)
        .frame(width: 1000, height: 680)
}

#Preview("視窗：3. 結果 ＆ placeholders 頁") {
    QueryPageLayout(tab: .result, history: [PreviewSamples.john316, PreviewSamples.psalm23],
                    placeholders: PreviewSamples.placeholders)
        .frame(width: 1000, height: 680)
}

#Preview("第一次使用：記錄頁（空）") {
    QueryPageLayout(tab: .history)
        .frame(width: 1000, height: 680)
}

#Preview("第一次使用：結果頁（空）") {
    QueryPageLayout(tab: .result)
        .frame(width: 1000, height: 680)
}
