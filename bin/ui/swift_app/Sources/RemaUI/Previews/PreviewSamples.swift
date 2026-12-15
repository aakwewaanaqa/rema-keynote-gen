import Foundation

// #Preview 用的假資料，只給 Previews/ 裡的檔案用
enum PreviewSamples {
    static let john316 = BibleSearchResult(
        searchDsl: "約3:16",
        config: .appDefault,
        verses: [
            QueriedVerseGroup(chapter: 3, verse: 16, translations: [
                VerseTranslation(service: "fhl", translation: "和合本", book: "約翰福音",
                                 content: "神愛世人，甚至將他的獨生子賜給他們，叫一切信他的，不至滅亡，反得永生。"),
                VerseTranslation(service: "niv", translation: "NIV", book: "John",
                                 content: "For God so loved the world that he gave his one and only Son, that whoever believes in him shall not perish but have eternal life."),
            ]),
        ]
    )

    static let psalm23 = BibleSearchResult(
        searchDsl: "詩23:1-3",
        config: .appDefault,
        verses: [
            ("耶和華是我的牧者，我必不至缺乏。", "The LORD is my shepherd, I lack nothing."),
            ("他使我躺臥在青草地上，領我在可安歇的水邊。", "He makes me lie down in green pastures, he leads me beside quiet waters,"),
            ("他使我的靈魂甦醒，為自己的名引導我走義路。", "he refreshes my soul. He guides me along the right paths for his name's sake."),
        ].enumerated().map { i, pair in
            QueriedVerseGroup(chapter: 23, verse: i + 1, translations: [
                VerseTranslation(service: "fhl", translation: "和合本", book: "詩篇", content: pair.0),
                VerseTranslation(service: "niv", translation: "NIV", book: "Psalm", content: pair.1),
            ])
        }
    )

    static let placeholders = [
        KeynotePlaceholder(placeholder: "中", format: "{中}"),
        KeynotePlaceholder(placeholder: "英", format: "{英}"),
    ]
}
