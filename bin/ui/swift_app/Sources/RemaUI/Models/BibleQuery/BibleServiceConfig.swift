import Foundation

// 要查哪些譯本（每個 Toggle 一個欄位），會跟著查詢結果一起存檔
struct BibleServiceConfig: Identifiable, Hashable, Codable {
    var id = UUID()
    var fhl: Bool
    var biblegatewayNiv: Bool
    var biblegatewayNkjv: Bool
    var biblegatewayKjv: Bool
    var holynetGaeYeogGaeJeong: Bool

    public static var appDefault: BibleServiceConfig {
        BibleServiceConfig(
            fhl: true,
            biblegatewayNiv: true,
            biblegatewayNkjv: false,
            biblegatewayKjv: false,
            holynetGaeYeogGaeJeong: false
        )
    }

    // hare 選單要塞哪些語言的 token，直接對照目前勾選的來源，每個語言互不影響。
    var selectedLanguages: [TranslationLanguage] {
        var languages: [TranslationLanguage] = []
        if fhl { languages.append(.cuv) }
        if biblegatewayNiv { languages.append(.niv) }
        if biblegatewayNkjv { languages.append(.nkjv) }
        if biblegatewayKjv { languages.append(.kjv) }
        if holynetGaeYeogGaeJeong { languages.append(.gae) }
        return languages
    }

    // 查詢紀錄列表要顯示這筆查了哪些譯本，文字對照上面 Toggle 的 label
    var displayNames: [String] {
        var names: [String] = []
        if fhl { names.append("信望愛 CUV") }
        if biblegatewayNiv { names.append("NIV") }
        if biblegatewayNkjv { names.append("NKJV") }
        if biblegatewayKjv { names.append("KJV") }
        if holynetGaeYeogGaeJeong { names.append("개역개겅") }
        return names
    }

    // 啟用的來源 token（逗號分隔），對照 RemaCore 的 BibleSource
    var enabledTokens: String {
        var tokens: [String] = []
        if fhl { tokens.append("fhl") }
        if biblegatewayNiv { tokens.append("niv") }
        if biblegatewayNkjv { tokens.append("nkjv") }
        if biblegatewayKjv { tokens.append("kjv") }
        if holynetGaeYeogGaeJeong { tokens.append("gae") }
        return tokens.joined(separator: ",")
    }
}
