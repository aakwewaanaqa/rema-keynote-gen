import Foundation

extension BibleSearchResult {
    // 分享／複製整段查詢結果用的純文字，排版跟畫面上一節一節疊著看到的一樣
    // （書卷 章:節 · 譯本 + 內容），不是丟一包 JSON 給別人看。
    // 結果視窗（BibleSearchResultView）跟進階查詢結果頁的「複製」共用
    var shareText: String {
        verses.map { verseGroup in
            verseGroup.translations.map { translation in
                "\(translation.book) \(verseGroup.chapter):\(verseGroup.verse) · \(translation.translation)\n\(translation.content)"
            }.joined(separator: "\n\n")
        }.joined(separator: "\n\n")
    }
}
