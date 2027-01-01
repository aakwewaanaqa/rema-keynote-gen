import AppIntents
import RemaUI

// 讓 Spotlight（⌘Space）、捷徑 App、Siri 可以直接查經文，不用先打開 App。
//
// 放在執行檔 target 而不是 RemaUI：App Intents 的 metadata（Contents/Resources/Metadata.appintents）
// 是從「App 主模組」抽出來的，放這裡 gen_appintents_metadata.sh 只要處理這一個模組就好（說明見該腳本）。
// SwiftPM 本身不會產生這份 metadata，沒有它 Spotlight 看不到下面的 AppShortcutsProvider。
struct LookupVerseIntent: AppIntent {
    static let title: LocalizedStringResource = "查經文"
    static let description = IntentDescription("輸入經節（例如「詩91」「約3:16」），在 App 的查詢結果視窗顯示經文，並存進查詢紀錄。")
    // 查完要打開 App 的「查詢結果」視窗（對話框關掉就沒了，使用者要能回頭看、複製、產生 Keynote）
    static let openAppWhenRun = true

    @Parameter(title: "經節", requestValueDialog: "要查哪段經文？（例如：詩91）")
    var query: String

    static var parameterSummary: some ParameterSummary {
        Summary("查 \(\.$query)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let text = Self.normalize(query)
        let outcome = try await BibleVerseQuery.run(text, sources: SpotlightLookupHandoff.sources)

        // 排版跟 App 的「複製／分享」一樣（BibleSearchResult.shareText）：書卷 章:節 · 譯本 + 內容
        let body = outcome.verses.map { group in
            group.translations.map { t in
                "\(t.book) \(group.chapter):\(group.verse) · \(t.translation)\n\(t.content)"
            }.joined(separator: "\n\n")
        }.joined(separator: "\n\n")

        guard !body.isEmpty else {
            let detail = outcome.sourceErrors.isEmpty ? "" : "\n" + outcome.sourceErrors.joined(separator: "\n")
            throw RemaError("查不到「\(text)」的經文\(detail)")
        }
        // 存進查詢紀錄、打開結果視窗；經文文字也當回傳值，給「捷徑」App 串接下一個動作用
        SpotlightLookupHandoff.present(query: text, verses: outcome.verses)
        return .result(value: body)
    }

    // Spotlight 傳進來的參數實測會夾換行（打「詩13」收到「詩⏎13」），全形數字（「詩１３」）也一樣，
    // SearchDsl 都不認得、會安靜地查到 0 節。全形英數符號轉半形，連續空白／換行併成一個空格
    static func normalize(_ raw: String) -> String {
        let halfwidth = raw.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? raw
        return halfwidth
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

struct RemaAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        // 片語裡一定要有 \(.applicationName)（中文顯示名稱「經文查詢」，見 Info.plist 的 CFBundleDisplayName）。
        // String 參數不能放進片語，經節會在執行時再問（requestValueDialog）
        AppShortcut(
            intent: LookupVerseIntent(),
            phrases: [
                "用\(.applicationName)查經文",
                "\(.applicationName)查經文",
                "Look up a verse in \(.applicationName)",
            ],
            shortTitle: "查經文",
            systemImageName: "book"
        )
    }
}
