import Foundation

// 各來源查到的一節經文，對照原本的 src/service/bible_query_verse.rb
public struct BibleVerse: Equatable, Sendable {
    public let book: String  // Bible.books 的 code
    public let chapter: Int
    public let verse: Int
    public let text: String

    public init(book: String, chapter: Int, verse: Int, text: String) {
        self.book = book
        self.chapter = chapter
        self.verse = verse
        self.text = text
    }
}

public protocol BibleService: Sendable {
    // 錯誤訊息前綴用，例如「SpringBibleService: ...」
    var name: String { get }
    func query(_ query: SearchDsl.Query) async throws -> [BibleVerse]
}

extension BibleService {
    // 抓整章、再依 ref.verses 篩節——網路來源都是一次抓一整章
    func filter(_ verses: [BibleVerse], by ref: SearchDsl.BibleRef) -> [BibleVerse] {
        guard let list = ref.verses else { return verses }
        return verses.filter { SearchDsl.verse($0.verse, isIn: list) }
    }
}

public struct RemaError: Error, LocalizedError, Sendable {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

// 同一節經文、各來源的內容；texts 的順序跟傳入 BibleQuery.run 的 sources 一致，沒查到的是空字串
public struct BibleQueryEntry: Equatable, Sendable {
    public let book: String
    public let chapter: Int
    public let verse: Int
    public let texts: [String]

    public init(book: String, chapter: Int, verse: Int, texts: [String]) {
        self.book = book
        self.chapter = chapter
        self.verse = verse
        self.texts = texts
    }

    // 錯誤訊息裡標示是哪一節用，例如「使徒行傳6:1」
    public var location: String {
        "\(Bible.book(code: book)?.chinese ?? book)\(chapter):\(verse)"
    }
}

public struct BibleQueryOutcome: Sendable {
    public let entries: [BibleQueryEntry]
    // 個別來源掛掉（例如外部網站故障）的錯誤，不影響其他來源的結果
    public let sourceErrors: [String]
}
