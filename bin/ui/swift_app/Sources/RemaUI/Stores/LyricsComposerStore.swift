import Foundation

// 歌詞整理頁面的狀態與操作（解析、逐頁對齊、輸出、工作檔 JSON），資料型別在 Models/Lyrics/LyricsComposerModels.swift
final class LyricsComposerStore: ObservableObject {
    // Section 1：解析混合語言 TXT
    @Published var mixedSourceText: String = ""
    @Published var mixedFormat: MixedFormatPreset = .ce {
        didSet { syncMixedOrder() }
    }
    @Published var mixedLang1: LyricLanguage? = .cn
    @Published var mixedLang2: LyricLanguage? = .en
    @Published var mixedLang3: LyricLanguage?
    @Published var parseStatus: String = "尚未解析混合語言檔案。"

    // Section 2：單語歌詞
    @Published var srcCN: String = ""
    @Published var srcEN: String = ""
    @Published var srcKR: String = ""

    // Section 3：逐頁對齊資料
    @Published var rows: [LyricRow] = []
    @Published var status: String = "尚未建立對齊資料。"

    // Section 4：輸出設定
    @Published var lang1: LyricLanguage? = .cn
    @Published var lang2: LyricLanguage? = .en
    @Published var lang3: LyricLanguage?
    @Published var outputType: LyricsOutputType = .propresenter
    @Published var emptyMode: EmptyTranslationMode = .skip
    @Published var filename: String = "lyrics_CE.txt"
    @Published var lineEnding: LyricsLineEnding = .lf

    init() {
        syncMixedOrder()
    }

    // MARK: - Section 1

    func syncMixedOrder() {
        guard mixedFormat != .custom else { return }
        let order = mixedFormat.order
        mixedLang1 = order.count > 0 ? order[0] : nil
        mixedLang2 = order.count > 1 ? order[1] : nil
        mixedLang3 = order.count > 2 ? order[2] : nil
    }

    func parseMixed() {
        let raw = mixedSourceText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            parseStatus = "請先匯入或貼上混合語言 TXT"
            return
        }
        let langs = [mixedLang1, mixedLang2, mixedLang3].compactMap { $0 }
        guard !langs.isEmpty else {
            parseStatus = "請至少選一個語言"
            return
        }
        guard Set(langs).count == langs.count else {
            parseStatus = "來源語言順序不可重複"
            return
        }

        let lines = raw.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var parsed: [LyricRow] = []
        var incomplete = 0
        var i = 0
        while i < lines.count {
            let group = Array(lines[i..<min(i + langs.count, lines.count)])
            var row = LyricRow()
            for (j, lang) in langs.enumerated() {
                row[lang] = j < group.count ? group[j] : ""
            }
            if group.count < langs.count { incomplete += 1 }
            parsed.append(row)
            i += langs.count
        }

        rows = parsed
        status = "已由混合語言檔建立 \(rows.count) 頁。"
        parseStatus = "解析完成：\(rows.count) 頁；\(langs.count) 種語言。"
            + (incomplete > 0 ? " 最後一組行數不足，請檢查。" : "")
    }

    var splitCN: String { rows.map(\.cn).filter { !$0.isEmpty }.joined(separator: "\n") }
    var splitEN: String { rows.map(\.en).filter { !$0.isEmpty }.joined(separator: "\n") }
    var splitKR: String { rows.map(\.kr).filter { !$0.isEmpty }.joined(separator: "\n") }

    func sendSplitToSingle() {
        srcCN = splitCN
        srcEN = splitEN
        srcKR = splitKR
    }

    // MARK: - Section 2 / 3

    func buildRows() {
        func normalize(_ text: String) -> [String] {
            text.replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\r", with: "\n")
                .split(separator: "\n", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }
        let cn = normalize(srcCN)
        let en = normalize(srcEN)
        let kr = normalize(srcKR)
        let n = max(cn.count, en.count, kr.count)
        rows = (0..<n).map { i in
            LyricRow(
                cn: i < cn.count ? cn[i] : "",
                en: i < en.count ? en[i] : "",
                kr: i < kr.count ? kr[i] : "")
        }
        status = "已建立 \(n) 頁。CN \(cn.count) 行／EN \(en.count) 行／KR \(kr.count) 行。"
    }

    func addRow() { rows.append(LyricRow()) }
    func deleteRow(id: UUID) { rows.removeAll { $0.id == id } }

    // MARK: - Section 4 / 5

    func applyOutputPreset(_ preset: OutputPreset) {
        let order = preset.order
        lang1 = order[0]; lang2 = order[1]; lang3 = order[2]
        filename = "lyrics_\(preset.code).txt"
    }

    var selectedOutputLangs: [LyricLanguage] { [lang1, lang2, lang3].compactMap { $0 } }

    private func baseSlides() -> [[String]] {
        let langs = selectedOutputLangs
        let slides = rows.map { row -> [String] in
            var lines: [String] = []
            for lang in langs {
                let value = row[lang].trimmingTrailingWhitespace()
                if !value.isEmpty {
                    lines.append(value)
                } else if emptyMode == .keep {
                    lines.append("")
                } else if emptyMode == .mark {
                    lines.append("[缺少翻譯]")
                }
            }
            return lines
        }
        return slides.filter { !$0.isEmpty || emptyMode == .keep }
    }

    func getOutput() -> LyricsOutput {
        let langs = selectedOutputLangs
        let slides = baseSlides()
        var out: String
        if outputType == .wrapped {
            let body = slides.flatMap { $0 }.joined(separator: "\n")
            out = "#! line= \(langs.count)\n#! placeholders= \(langs.map(\.rawValue).joined(separator: ","))\n# all\n\(body)\n# end all"
        } else {
            out = slides.map { $0.joined(separator: "\n") }.joined(separator: "\n\n")
        }
        if lineEnding == .crlf {
            out = out.replacingOccurrences(of: "\n", with: "\r\n")
        }
        return LyricsOutput(text: out, slideCount: slides.count)
    }

    // MARK: - 工作檔 JSON（跟 web/lyric-composer.html 的 saveProject()/loadProject() 同一個格式，
    // 兩邊存的檔案可以互開）

    private struct ProjectRow: Codable {
        var cn: String
        var en: String
        var kr: String
    }

    private struct ProjectSettings: Codable {
        var lang1: String
        var lang2: String
        var lang3: String
        var outputType: String
        var emptyMode: String
        var filename: String
        var lineEnding: String
    }

    private struct ProjectFile: Codable {
        var version: Int
        var data: [ProjectRow]
        var settings: ProjectSettings
    }

    func exportProjectJSON() throws -> Data {
        let file = ProjectFile(
            version: 4,
            data: rows.map { ProjectRow(cn: $0.cn, en: $0.en, kr: $0.kr) },
            settings: ProjectSettings(
                lang1: lang1?.rawValue ?? "",
                lang2: lang2?.rawValue ?? "",
                lang3: lang3?.rawValue ?? "",
                outputType: outputType.rawValue,
                emptyMode: emptyMode.rawValue,
                filename: filename,
                lineEnding: lineEnding.rawValue
            )
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        return try encoder.encode(file)
    }

    func loadProjectJSON(_ data: Data) throws {
        let file = try JSONDecoder().decode(ProjectFile.self, from: data)
        rows = file.data.map { LyricRow(cn: $0.cn, en: $0.en, kr: $0.kr) }
        lang1 = LyricLanguage(rawValue: file.settings.lang1)
        lang2 = LyricLanguage(rawValue: file.settings.lang2)
        lang3 = LyricLanguage(rawValue: file.settings.lang3)
        outputType = LyricsOutputType(rawValue: file.settings.outputType) ?? .propresenter
        emptyMode = EmptyTranslationMode(rawValue: file.settings.emptyMode) ?? .skip
        filename = file.settings.filename
        lineEnding = LyricsLineEnding(rawValue: file.settings.lineEnding) ?? .lf
        status = "已載入工作檔，共 \(rows.count) 頁。"
    }
}
