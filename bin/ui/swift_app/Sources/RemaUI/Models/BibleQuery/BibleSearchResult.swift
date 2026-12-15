import Foundation

// 一筆查詢記錄：查詢字串、當時勾的譯本、查到的經文
struct BibleSearchResult: Identifiable, Codable {
    var id = UUID()
    var searchDsl: String
    var config: BibleServiceConfig
    var verses: [QueriedVerseGroup]
}
