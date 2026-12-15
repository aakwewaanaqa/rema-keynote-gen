import Foundation

// 查經文給 App 預覽用，對照原本的 bin/ui/swift_app/advanced_bible_query_cli.rb。
// 只負責查詢；{token} 範本代換是「產生 Keynote」那一步的事（見 BibleKeynoteGenerator）
public enum BibleVerseQuery {
    public struct Outcome: Sendable {
        public let status: String
        public let verses: [QueriedVerseGroup]
        // 各查詢來源自己掛掉的錯誤（例如某個聖經網站故障），跟 status 分開回傳——
        // 這種診斷內容可能很長，App 要用可捲動/可複製的彈窗顯示
        public let sourceErrors: [String]
    }

    public static func run(_ rawText: String, sources: Set<BibleSource>) async throws -> Outcome {
        guard !rawText.isEmpty else { throw RemaError("缺少查詢字串") }
        guard !sources.isEmpty else {
            let available = BibleSource.allCases.map(\.token).joined(separator: "/")
            return Outcome(status: "請至少勾選一個查詢來源（可用: \(available)）", verses: [], sourceErrors: [])
        }

        let outcome = try await BibleQuery.run(rawText, sources: BibleSource.querySources(enabled: sources))
        return Outcome(
            status: "共 \(outcome.entries.count) 節，已取得經文",
            verses: groups(from: outcome.entries),
            sourceErrors: outcome.sourceErrors
        )
    }

    static func groups(from entries: [BibleQueryEntry]) -> [QueriedVerseGroup] {
        entries.compactMap { entry in
            let book = Bible.book(code: entry.book)
            let translations = zip(BibleSource.allCases, entry.texts).compactMap { source, text -> VerseTranslation? in
                guard !text.isEmpty else { return nil }
                return VerseTranslation(
                    service: source.token,
                    translation: source.translationName,
                    book: book.map(source.bookName) ?? entry.book,
                    content: text
                )
            }
            guard !translations.isEmpty else { return nil }
            return QueriedVerseGroup(chapter: entry.chapter, verse: entry.verse, translations: translations)
        }
    }
}
