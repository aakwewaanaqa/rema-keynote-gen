import Foundation

// 同一節經文、單一譯本的內容。service 是來源 token（fhl/niv/nkjv/gae/local），
// translation 是給人看的來源名稱（信望愛 CUV/NIV/...）。book 會跟著這個譯本的語言變
// （中文譯本顯示中文書名、NIV/NKJV 顯示英文書名、개역개정 顯示韓文書名），所以放在這裡而不是外層。
public struct VerseTranslation: Codable, Hashable, Sendable {
    public var service: String
    public var translation: String
    public var book: String
    public var content: String

    public init(service: String, translation: String, book: String, content: String) {
        self.service = service
        self.translation = translation
        self.book = book
        self.content = content
    }
}

// 同一節經文，底下疊多個譯本——一節一個 item，不是一節×一譯本一個 item
public struct QueriedVerseGroup: Codable, Hashable, Sendable {
    public var chapter: Int
    public var verse: Int
    public var translations: [VerseTranslation]

    public init(chapter: Int, verse: Int, translations: [VerseTranslation]) {
        self.chapter = chapter
        self.verse = verse
        self.translations = translations
    }
}
