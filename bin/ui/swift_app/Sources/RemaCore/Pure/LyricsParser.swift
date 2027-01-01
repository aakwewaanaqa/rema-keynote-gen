import Foundation

// 解析 Rema 用歌詞 TXT，對照原本的 src/lyrics_parser.rb。格式見 README：
//   #! line=3
//   #! placeholders=kr,cn,en
//   # Chorus
//   （歌詞，空行分隔投影片）
//   # end Chorus
// 歌詞行尾可以加樣式標註，只套用到那一行對應的文字框（那張投影片），沒寫的屬性沿用範本：
//   日與夜 禱告的聲永不停歇 # size=80
//   Day and night # size=45 font=HelveticaNeue-Bold
// 用「最後一個 #」切開，後面要全是 key=value 才算標註，不然整行都是歌詞（如「We're #1」）
public struct TextStyle: Equatable, Sendable {
    public var size: Double?
    public var font: String?  // PostScript 名稱，例如 STSongti-SC-Regular

    public init(size: Double? = nil, font: String? = nil) {
        self.size = size
        self.font = font
    }
}

public enum LyricsParser {
    public struct Section: Equatable, Sendable {
        public let name: String
        public var slideGroups: [[String]]  // 每張投影片一組，每組裡一行對應一個 placeholder
        public var slideStyles: [[TextStyle]]  // 跟 slideGroups 一一對齊

        public init(name: String, slideGroups: [[String]], slideStyles: [[TextStyle]]? = nil) {
            self.name = name
            self.slideGroups = slideGroups
            self.slideStyles = slideStyles ?? slideGroups.map { $0.map { _ in TextStyle() } }
        }
    }

    public struct Result: Equatable, Sendable {
        public var lineCount = 1
        public var placeholders: [String] = []
        public var sections: [Section] = []  // 依檔案中出現的順序
    }

    public static func parse(contentsOf url: URL) throws -> Result {
        parse(try String(contentsOf: url, encoding: .utf8))
    }

    public static func parse(_ text: String) -> Result {
        var result = Result()
        var currentSection: Int?
        var currentGroup: [String] = []
        var currentStyles: [TextStyle] = []

        func flush() {
            if let currentSection, !currentGroup.isEmpty {
                result.sections[currentSection].slideGroups.append(currentGroup)
                result.sections[currentSection].slideStyles.append(currentStyles)
            }
            currentGroup = []
            currentStyles = []
        }

        for line in text.components(separatedBy: .newlines) {
            if line.hasPrefix("#!") {
                let pair = line.dropFirst(2).trimmingCharacters(in: .whitespaces).split(separator: "=", maxSplits: 1)
                let key = pair.first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
                let value = pair.count > 1 ? String(pair[1]) : ""
                switch key {
                case "line": result.lineCount = Int(value.trimmingCharacters(in: .whitespaces)) ?? 0
                case "placeholders": result.placeholders = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                default: break
                }
            } else if line.hasPrefix("# end "), line.count > "# end ".count {
                flush()
                currentSection = nil
            } else if line.hasPrefix("# "), line.count > 2 {
                let name = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
                // 同名段落再出現一次就重新開始（Ruby 版是 hash 直接覆蓋）
                if let existing = result.sections.firstIndex(where: { $0.name == name }) {
                    result.sections[existing].slideGroups = []
                    result.sections[existing].slideStyles = []
                    currentSection = existing
                } else {
                    result.sections.append(Section(name: name, slideGroups: []))
                    currentSection = result.sections.count - 1
                }
            } else if line.isEmpty {
                flush()
            } else if currentSection != nil {
                let (lyric, style) = splitAnnotation(line)
                currentGroup.append(lyric)
                currentStyles.append(style)
            }
        }
        flush()
        return result
    }

    static func splitAnnotation(_ line: String) -> (String, TextStyle) {
        guard let hash = line.lastIndex(of: "#") else { return (line, TextStyle()) }
        let tokens = line[line.index(after: hash)...].split(whereSeparator: \.isWhitespace)
        guard !tokens.isEmpty else { return (line, TextStyle()) }

        var style = TextStyle()
        for token in tokens {
            let pair = token.split(separator: "=", maxSplits: 1)
            guard pair.count == 2 else { return (line, TextStyle()) }
            switch pair[0] {
            case "size": style.size = Double(pair[1])
            case "font": style.font = String(pair[1])
            default: break  // 不認得的 key 先略過，之後要加屬性比較好擴充
            }
        }
        let lyric = line[..<hash].replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression)
        return (lyric, style)
    }
}
