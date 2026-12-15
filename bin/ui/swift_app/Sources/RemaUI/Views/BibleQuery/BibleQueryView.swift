import AppKit
import SwiftUI

// 「進階查詢」視窗：三個分頁（視窗上方切換），取代舊的 AdvancedBibleQueryView（側欄書卷＋右上角搜尋框）
//   1. 查詢        QueryPage：輸入經文、選書卷、勾譯本 →（按查詢）→ 查到後自動跳到 3
//   2. 記錄        HistoryPage：查過的清單 →（點一筆）→ 跳到 3
//   3. 經文查詢結果 ResultPage：左邊經文＋可切換譯本重查，右邊 placeholders＋產生 Keynote
//
// 這個 View 負責資料（BibleSearchResultStore）跟動作（真的查詢、產生 Keynote）；
// 三個分頁本身只吃資料跟 closure、不碰 store，所以 Previews/BibleQueryPreviews.swift 可以用假資料預覽
struct BibleQueryView: View {
    @EnvironmentObject var resultStore: BibleSearchResultStore
    @Environment(\.openWindow) private var openWindow

    @State private var tab: BibleQueryTab
    // 結果頁顯示哪一筆；nil 時用最新一筆
    @State private var selectedID: UUID?

    @State private var status = ""
    @State private var isRunning = false

    // 查詢中彈窗：擋住整個視窗，裡面有不確定進度圈跟取消按鈕（也擋住查詢中重複送出）。
    // currentQueryTask 留著是為了讓「取消」按鈕能取消還在進行的查詢
    @State private var isProgressSheetDisplaying = false
    @State private var queryStartedAt: Date?
    @State private var currentQueryTask: BibleQueryTask?

    // 查詢失敗時把完整錯誤訊息存起來，用可以選取複製的彈窗顯示，
    // 不然逾時這種情況光看 status 那行文字根本看不出卡在哪一步
    @State private var errorDetail: String?
    @State private var isErrorDetailDisplaying = false

    // 查詢「成功」但個別來源掛掉（例如某聖經網站故障）的警告，這種訊息常常要整段複製貼出來回報
    @State private var sourceErrorDetail: String?
    @State private var isSourceErrorDetailDisplaying = false

    @StateObject private var keynote = KeynoteGenerationModel()

    init(initialTab: BibleQueryTab = .query) {
        _tab = State(initialValue: initialTab)
    }

    private var selectedResult: BibleSearchResult? {
        if let selectedID, let result = resultStore.results.first(where: { $0.id == selectedID }) {
            return result
        }
        return resultStore.results.last
    }

    var body: some View {
        TabView(selection: $tab) {
            QueryPage(
                query: $resultStore.searchDsl,
                config: $resultStore.bibleServiceConfig,
                status: status,
                isRunning: isRunning
            ) {
                runQuery(text: resultStore.searchDsl, config: resultStore.bibleServiceConfig)
            }
            .tabItem { Label("查詢", systemImage: "magnifyingglass") }
            .tag(BibleQueryTab.query)

            HistoryPage(history: $resultStore.results) { id in
                selectedID = id
                tab = .result
            }
            .tabItem { Label("記錄", systemImage: "clock") }
            .tag(BibleQueryTab.history)

            ResultPage(
                result: selectedResult,
                placeholders: $resultStore.placeholders,
                isRequerying: isRunning,
                isGeneratingKeynote: keynote.isGenerating,
                actions: ResultPageActions(
                    requery: { result, config in runQuery(text: result.searchDsl, config: config) },
                    openInWindow: { openWindow(value: $0.id) },
                    generateKeynote: { keynote.generate(for: $0, placeholders: resultStore.placeholders) }
                )
            )
            .tabItem { Label("經文查詢結果", systemImage: "book") }
            .tag(BibleQueryTab.result)
        }
        .padding(.top, 8)
        .frame(minWidth: 820, minHeight: 560)
        .navigationTitle("進階查詢")
        .sheet(isPresented: $isErrorDetailDisplaying) {
            ErrorDetailView(detail: errorDetail ?? "", isPresented: $isErrorDetailDisplaying)
        }
        .sheet(isPresented: $isSourceErrorDetailDisplaying) {
            ErrorDetailView(
                title: "查詢完成，但有來源出狀況",
                detail: sourceErrorDetail ?? "",
                isPresented: $isSourceErrorDetailDisplaying
            )
        }
        // 查詢中彈窗：擋住整個視窗（macOS 的 sheet 不會被點外面或滑動手勢關掉），
        // 使用者只能按裡面的「取消」，不用擔心誤觸別的地方
        .sheet(isPresented: $isProgressSheetDisplaying) {
            QueryProgressSheet(startedAt: queryStartedAt ?? Date(), onCancel: { currentQueryTask?.cancel() })
                .interactiveDismissDisabled()
        }
        .keynoteGenerationSheets(keynote)
        // UI smoke test 用：切換分頁截圖（見 Testing/UISmoke.swift）；平常不會收到這個通知
        .onReceive(NotificationCenter.default.publisher(for: UISmoke.selectTabNotification)) { note in
            if let target = note.object as? BibleQueryTab { tab = target }
        }
    }

    // 查詢負責把經文貼進預覽；#region/{token} 範本代換留到「產生 Keynote」那一步再處理，
    // placeholders 表格不跟著查詢結果走，放在 resultStore 共用（見 BibleSearchResultStore）。
    // 查詢頁的「查詢」跟結果頁的「重新查詢」都走這裡；查到後新增一筆記錄、顯示在結果頁
    private func runQuery(text: String, config: BibleServiceConfig) {
        // 查詢中不再送出（按鈕也會停用、進度彈窗擋住整個視窗），避免重複打外部聖經網站
        guard !isRunning else { return }
        isRunning = true
        isProgressSheetDisplaying = true
        queryStartedAt = Date()
        status = "查詢中..."

        let task = BibleQueryTask()
        currentQueryTask = task
        task.start(rawText: text, enabledTokens: config.enabledTokens) { result in
            isRunning = false
            isProgressSheetDisplaying = false
            currentQueryTask = nil
            switch result {
            case .success(let (newStatus, verses, sourceErrors)):
                status = newStatus
                let record = BibleSearchResult(searchDsl: text, config: config, verses: verses)
                resultStore.results.append(record)
                selectedID = record.id
                tab = .result
                if !sourceErrors.isEmpty {
                    sourceErrorDetail = sourceErrors.joined(separator: "\n\n---\n\n")
                    isSourceErrorDetailDisplaying = true
                }
            case .failure(let error):
                // 使用者主動取消不算查詢失敗，不用彈錯誤詳情視窗
                if error is QueryCancelledError {
                    status = "已取消查詢"
                    return
                }
                guard let queryError = error as? QueryError else { return }
                status = "查詢失敗: \(queryError.message)"
                let detail = [queryError.message, queryError.detail].compactMap { $0 }.filter { !$0.isEmpty }
                errorDetail = detail.joined(separator: "\n\n---\n\n")
                isErrorDetailDisplaying = true
            }
        }
    }
}

enum BibleQueryTab: Hashable {
    case query, history, result
}
