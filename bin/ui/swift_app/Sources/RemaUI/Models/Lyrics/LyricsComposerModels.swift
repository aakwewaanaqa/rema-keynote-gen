import Foundation

// SwiftUI 版的歌詞整理工具，對照 web/lyric-composer.html：把混合語言 TXT（例如中英交錯）
// 解析成逐頁對齊的資料、可以手動逐頁修正，最後輸出 ProPresenter TXT 或「歌詞產生 Keynote」讀的
// 「Rema 用 TXT」（.r.txt，#! line=/#! placeholders= 包 "# all" ... "# end all"，見
// RemaCore 的 LyricsParser）。以前這步是開 lyric-composer.html 手動整理完再存檔餵給 bin/main.rb，
// 這裡先把「整理」這段搬進 app，輸出格式跟工作檔 JSON 都刻意跟 html 版對齊，
// 舊的 lyrics-project.json 也能直接在這裡開。

enum LyricLanguage: String, CaseIterable, Codable, Identifiable {
    case cn, en, kr

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cn: return "中文 CN"
        case .en: return "英文 EN"
        case .kr: return "韓文 KR"
        }
    }
}

struct LyricRow: Identifiable, Equatable {
    var id = UUID()
    var cn: String = ""
    var en: String = ""
    var kr: String = ""

    subscript(lang: LyricLanguage) -> String {
        get {
            switch lang {
            case .cn: return cn
            case .en: return en
            case .kr: return kr
            }
        }
        set {
            switch lang {
            case .cn: cn = newValue
            case .en: en = newValue
            case .kr: kr = newValue
            }
        }
    }
}

// 混合來源檔的語言順序（每頁固定幾行）。custom 讓使用者自己指定三個下拉選單。
enum MixedFormatPreset: String, CaseIterable, Identifiable {
    case ce, ck, ec, kc, cek, cke, custom

    var id: String { rawValue }

    var order: [LyricLanguage?] {
        switch self {
        case .ce: return [.cn, .en, nil]
        case .ck: return [.cn, .kr, nil]
        case .ec: return [.en, .cn, nil]
        case .kc: return [.kr, .cn, nil]
        case .cek: return [.cn, .en, .kr]
        case .cke: return [.cn, .kr, .en]
        case .custom: return []
        }
    }

    var label: String {
        switch self {
        case .ce: return "CE：中文／英文"
        case .ck: return "CK：中文／韓文"
        case .ec: return "EC：英文／中文"
        case .kc: return "KC：韓文／中文"
        case .cek: return "CEK：中文／英文／韓文"
        case .cke: return "CKE：中文／韓文／英文"
        case .custom: return "自訂順序"
        }
    }
}

// 輸出區用的快速預設（跟 section 1 的混合來源格式是分開的兩組概念）。
enum OutputPreset: String, CaseIterable, Identifiable {
    case c, ce, ck, cek

    var id: String { rawValue }

    var order: [LyricLanguage?] {
        switch self {
        case .c: return [.cn, nil, nil]
        case .ce: return [.cn, .en, nil]
        case .ck: return [.cn, .kr, nil]
        case .cek: return [.cn, .en, .kr]
        }
    }

    var code: String {
        switch self {
        case .c: return "C"
        case .ce: return "CE"
        case .ck: return "CK"
        case .cek: return "CEK"
        }
    }
}

enum LyricsOutputType: String, CaseIterable, Identifiable {
    case propresenter, wrapped

    var id: String { rawValue }
    var label: String { self == .propresenter ? "ProPresenter TXT" : "Rema 用 TXT" }
}

enum EmptyTranslationMode: String, CaseIterable, Identifiable {
    case skip, keep, mark

    var id: String { rawValue }
    var label: String {
        switch self {
        case .skip: return "略過空白語言行"
        case .keep: return "保留空白行"
        case .mark: return "標示 [缺少翻譯]"
        }
    }
}

enum LyricsLineEnding: String, CaseIterable, Identifiable {
    case lf, crlf

    var id: String { rawValue }
    var label: String { self == .lf ? "LF（Mac／一般）" : "CRLF" }
}

struct LyricsOutput {
    var text: String
    var slideCount: Int
}
