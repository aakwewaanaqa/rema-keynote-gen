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

// 批次把一個資料夾裡的歌詞 .txt 套進 Keynote 範本、匯出 PNG，對照原本的 bin/main.rb。
// 輸出結構：<歌詞資料夾>/<歌名>/<歌名>.key（整首歌所有段落一份簡報，留著之後要改字可以直接開來改）
//          <歌詞資料夾>/<歌名>/<段落名稱>/<段落名稱>.001.png
public enum LyricsBatchGenerator {
    public static func lyricsFiles(in folder: URL) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.pathExtension.lowercased() == "txt" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    // log 每完成一步就呼叫一次（可能在背景執行緒），回傳失敗的歌曲數
    @discardableResult
    public static func run(template: URL, lyricsFolder: URL, log: (String) -> Void) throws -> Int {
        let files = lyricsFiles(in: lyricsFolder)
        guard !files.isEmpty else { throw RemaError("資料夾內沒有 .txt 歌詞檔") }

        log("找到 \(files.count) 個歌詞檔")
        var failures = 0

        for file in files {
            let songName = file.deletingPathExtension().lastPathComponent
            log("▶ \(songName)")
            do {
                for line in try generateSong(template: template, lyricsFile: file, songDir: lyricsFolder.appendingPathComponent(songName)) {
                    log("  " + line)
                }
            } catch {
                log("  失敗：\(error.localizedDescription)")
                failures += 1
            }
        }

        log(failures == 0 ? "全部完成" : "完成，但有 \(failures) 首歌失敗")
        return failures
    }

    // 一首歌叫一次 Keynote：所有段落依序貼進同一份簡報、存成 <歌名>.key 後關掉（批次可能好幾首，
    // 不留著開免得一堆視窗），一次匯出全部 PNG，再照各段落張數分回各段落資料夾。回傳要印的 log
    static func generateSong(template: URL, lyricsFile: URL, songDir: URL) throws -> [String] {
        let fm = FileManager.default
        let songName = lyricsFile.deletingPathExtension().lastPathComponent
        let parsed = try LyricsParser.parse(contentsOf: lyricsFile)
        let sections = parsed.sections.filter { !$0.slideGroups.isEmpty }
        guard !sections.isEmpty else { throw RemaError("沒有任何段落有歌詞") }

        // 舊的 .key 移到垃圾桶（不直接刪，手動改過的還救得回來）。正開在 Keynote 裡的話不能動，
        // 不然 Keynote 手上那份跟磁碟上的檔案會對不起來，請使用者先關掉
        let keynotePath = songDir.appendingPathComponent("\(songName).key")
        if fm.fileExists(atPath: keynotePath.path) {
            let target = keynotePath.resolvingSymlinksInPath().path
            if (try? KeynoteRunner.openDocuments())?.contains(where: { URL(fileURLWithPath: $0.path).resolvingSymlinksInPath().path == target }) == true {
                throw RemaError("\(songName).key 正在 Keynote 裡開著，請先關閉再重新產生")
            }
            try fm.trashItem(at: keynotePath, resultingItemURL: nil)
        }

        let exportDir = try KeynoteRunner.export(
            template: template,
            slideGroups: sections.flatMap(\.slideGroups),
            placeholders: parsed.placeholders,
            outputDir: songDir,
            savePath: keynotePath,
            keepOpen: false
        )
        if let exportDir { try splitExportedSlides(from: exportDir, songDir: songDir, sections: sections) }

        return sections.map { "\($0.name)（\($0.slideGroups.count) 張）完成" } + ["已存成 \(songName).key"]
    }

    // KeynoteRunner.export 把整首歌的圖片匯出到 songDir 底下暫存的 keynote_export_TIMESTAMP 子資料夾
    // （避開 Keynote「目的資料夾已存在就匯出失敗」的限制）——這裡照段落順序跟張數切開，
    // 搬到 <songDir>/<段落>/ 並重新命名（如 V1.001.png），搬完把已經空了的暫存資料夾刪掉
    static func splitExportedSlides(from exportDir: URL, songDir: URL, sections: [LyricsParser.Section]) throws {
        let fm = FileManager.default
        let images = KeynoteRunner.exportedImages(in: exportDir)
        let expected = sections.reduce(0) { $0 + $1.slideGroups.count }
        guard images.count == expected else {
            throw RemaError("Keynote 匯出 \(images.count) 張圖，但歌詞應該有 \(expected) 張，圖片留在 \(exportDir.lastPathComponent) 沒有分段")
        }

        var index = 0
        for section in sections {
            let outputDir = songDir.appendingPathComponent(section.name)
            try fm.createDirectory(at: outputDir, withIntermediateDirectories: true)
            for i in 0..<section.slideGroups.count {
                let target = outputDir.appendingPathComponent(String(format: "%@.%03d.png", section.name, i + 1))
                if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
                try fm.moveItem(at: images[index], to: target)
                index += 1
            }
        }
        try fm.removeItem(at: exportDir)
    }
}
