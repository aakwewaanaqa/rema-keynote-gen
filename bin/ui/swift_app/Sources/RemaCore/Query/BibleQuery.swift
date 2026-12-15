import Foundation

// 對照原本的 src/domain/bible_query.rb
public enum BibleQuery {
    // sources 是 [(要不要查, service)]。各來源同時查（以前 Ruby 版是一個查完才查下一個），
    // 個別來源掛掉只記錄錯誤，不讓其他已勾選的來源也查不到。
    // 呼叫端的 Task 被取消時，進行中的網路請求會跟著取消，最後丟出 CancellationError
    public static func run(_ rawText: String, sources: [(enabled: Bool, service: any BibleService)]) async throws -> BibleQueryOutcome {
        let query = SearchDsl.parse(rawText)

        // 子任務的結果用具名 struct 回傳，不要用 (Int, Result<[BibleVerse], Error>) 這種 tuple：
        // Swift 6.4 release 編譯（package_app.sh 用的就是 release）下，task group 回傳這個 tuple 時
        // Int 會變成 0，所有來源的經文都塞進第 0 格（麥可陳）互相覆蓋；debug 編譯正常，所以只有打包後的 App 會錯
        struct SourceResult: Sendable {
            let index: Int
            let result: Result<[BibleVerse], Error>
        }

        let results = await withTaskGroup(of: SourceResult.self) { group in
            for (idx, source) in sources.enumerated() where source.enabled {
                group.addTask {
                    do {
                        return SourceResult(index: idx, result: .success(try await source.service.query(query)))
                    } catch {
                        return SourceResult(index: idx, result: .failure(error))
                    }
                }
            }
            var collected: [SourceResult] = []
            for await item in group { collected.append(item) }
            return collected.sorted { $0.index < $1.index }
        }
        try Task.checkCancellation()

        // 同一節經文，各語言來源合併成同一筆；key 用 書卷/章/節 而不是只用節，
        // 避免查詢橫跨多卷書時節號互相覆蓋
        struct Key: Hashable { let book: String; let chapter: Int; let verse: Int }
        var grouped: [Key: [String]] = [:]
        var sourceErrors: [String] = []

        for item in results {
            let idx = item.index
            switch item.result {
            case .success(let verses):
                for v in verses {
                    let key = Key(book: v.book, chapter: v.chapter, verse: v.verse)
                    grouped[key, default: Array(repeating: "", count: sources.count)][idx] = v.text
                }
            case .failure(let error):
                sourceErrors.append("\(sources[idx].service.name): \(error.localizedDescription)")
            }
        }

        let entries = grouped
            .map { BibleQueryEntry(book: $0.key.book, chapter: $0.key.chapter, verse: $0.key.verse, texts: $0.value) }
            .sorted {
                let a = (Bible.index(code: $0.book) ?? 0, $0.chapter, $0.verse)
                let b = (Bible.index(code: $1.book) ?? 0, $1.chapter, $1.verse)
                return a < b
            }

        return BibleQueryOutcome(entries: entries, sourceErrors: sourceErrors)
    }
}
