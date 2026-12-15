import Foundation

// 解析 Rema 用歌詞 TXT，對照原本的 src/lyrics_parser.rb。格式見 README：
//   #! line=3
//   #! placeholders=kr,cn,en
//   # Chorus
//   （歌詞，空行分隔投影片）
//   # end Chorus
public enum LyricsParser {
    public struct Section: Equatable, Sendable {
        public let name: String
        public var slideGroups: [[String]]  // 每張投影片一組，每組裡一行對應一個 placeholder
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

        func flush() {
            if let currentSection, !currentGroup.isEmpty {
                result.sections[currentSection].slideGroups.append(currentGroup)
            }
            currentGroup = []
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
                    currentSection = existing
                } else {
                    result.sections.append(Section(name: name, slideGroups: []))
                    currentSection = result.sections.count - 1
                }
            } else if line.isEmpty {
                flush()
            } else if currentSection != nil {
                currentGroup.append(line)
            }
        }
        flush()
        return result
    }
}
