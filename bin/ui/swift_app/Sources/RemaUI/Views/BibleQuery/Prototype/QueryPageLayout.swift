import SwiftUI

// ⚠️ 排版原型：進階查詢改成三個頁面，只用 #Preview 看版面，還沒接到 App 裡（App 用的仍是 AdvancedBibleQueryView）。
// 資料全是下面 PreviewSamples 的假資料；「查詢」只會假裝查到、跳到結果頁，不會真的連網，產生 Keynote 也不會動作。
// 版面定案後再把 resultStore、runQuery 等邏輯接進來，取代 AdvancedBibleQueryView。
//
// 三個頁面（視窗上方分頁切換）：
//   1. QueryPage    查詢：輸入經文、選書卷、勾譯本 →（按查詢）→ 自動跳到 3
//   2. HistoryPage  記錄：查過的清單 →（點一筆）→ 跳到 3
//   3. ResultPage   經文查詢結果 ＆ placeholders：左邊經文（ResultSection）、右邊 PlaceholderSection
//
// Preview 在 Previews/QueryPageLayoutPreviews.swift（Xcode 開那個檔案 → Editor → Canvas ⌥⌘↩），假資料在 Previews/PreviewSamples.swift

enum QueryPageTab: Hashable {
    case query, history, result
}

// MARK: - 整個視窗：三個分頁

struct QueryPageLayout: View {
    @State var tab: QueryPageTab
    @State var query = ""
    @State var config = BibleServiceConfig.appDefault
    @State var history: [BibleSearchResult]
    @State var placeholders: [KeynotePlaceholder]
    @State var selectedID: UUID?

    init(tab: QueryPageTab = .query, history: [BibleSearchResult] = [], placeholders: [KeynotePlaceholder] = []) {
        _tab = State(initialValue: tab)
        _history = State(initialValue: history)
        _placeholders = State(initialValue: placeholders)
        _selectedID = State(initialValue: history.last?.id)
    }

    private var selected: BibleSearchResult? {
        history.first { $0.id == selectedID }
    }

    var body: some View {
        TabView(selection: $tab) {
            QueryPage(query: $query, config: $config) {
                // 原型：假裝查到了，用假資料塞一筆記錄再跳到結果頁
                let fake = BibleSearchResult(searchDsl: query, config: config, verses: PreviewSamples.john316.verses)
                history.append(fake)
                selectedID = fake.id
                tab = .result
            }
            .tabItem { Label("查詢", systemImage: "magnifyingglass") }
            .tag(QueryPageTab.query)

            HistoryPage(history: $history) { id in
                selectedID = id
                tab = .result
            }
            .tabItem { Label("記錄", systemImage: "clock") }
            .tag(QueryPageTab.history)

            ResultPage(result: selected, placeholders: $placeholders) { old, newConfig in
                // 原型：假裝用同樣的查詢字串＋調整後的譯本重查，新增一筆記錄並顯示。
                // 假資料只有和合本／NIV，所以取消勾選會看到該譯本消失，新增的譯本不會有內容
                let tokens = Set(newConfig.enabledTokens.split(separator: ",").map(String.init))
                let verses = old.verses.map { group in
                    QueriedVerseGroup(chapter: group.chapter, verse: group.verse,
                                      translations: group.translations.filter { tokens.contains($0.service) })
                }
                let again = BibleSearchResult(searchDsl: old.searchDsl, config: newConfig, verses: verses)
                history.append(again)
                selectedID = again.id
            }
                .tabItem { Label("經文查詢結果", systemImage: "book") }
                .tag(QueryPageTab.result)
        }
        .padding(.top, 8)
        .navigationTitle("進階查詢")
    }
}

// MARK: - 1. 查詢頁

struct QueryPage: View {
    @Binding var query: String
    @Binding var config: BibleServiceConfig
    var onQuery: () -> Void

    private var canQuery: Bool {
        !query.trimmingCharacters(in: .whitespaces).isEmpty && !config.enabledTokens.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                TextField("輸入經文，例：「約3:16、詩23、創1:1-5、代上21:15,18,22-24」", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { if canQuery { onQuery() } }
                Button(action: onQuery) {
                    Text("查詢").frame(minWidth: 60)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!canQuery)
            }

            HStack(spacing: 4) {
                Spacer()
                Text("譯本").font(.callout).foregroundStyle(.secondary)
                TranslationToggles(config: $config)
                Spacer()
            }

            Divider()

            // 書卷直接攤在查詢頁上（點書卷 → 選章 → 帶入輸入框）
            BookPickerGrid(query: $query)
        }
        .padding(20)
    }
}

// 五個譯本的開關，查詢頁跟結果頁的「重新查詢」共用
struct TranslationToggles: View {
    @Binding var config: BibleServiceConfig
    var font: Font = .body

    var body: some View {
        toggle("信望愛 CUV", $config.fhl)
        toggle("NIV", $config.biblegatewayNiv)
        toggle("NKJV", $config.biblegatewayNkjv)
        toggle("KJV", $config.biblegatewayKjv)
        toggle("개역개정", $config.holynetGaeYeogGaeJeong)
    }

    private func toggle(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(title).font(font) }
            .toggleStyle(.button)
    }
}

// 舊約／新約書卷，點書卷跳出選章（沿用 BookRow 的選章 popover）
private struct BookPickerGrid: View {
    @Binding var query: String

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 4)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                section("舊約", oldTestamentBooks)
                section("新約", newTestamentBooks)
            }
        }
    }

    private func section(_ title: String, _ books: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 4) {
                ForEach(books, id: \.self) { book in
                    BookRow(book: book, searchDsl: $query)
                }
            }
        }
    }
}

// MARK: - 2. 記錄頁

struct HistoryPage: View {
    @Binding var history: [BibleSearchResult]
    var onOpen: (UUID) -> Void
    @State private var selectedRow: UUID?

    var body: some View {
        if history.isEmpty {
            ContentUnavailableHint(
                icon: "clock.arrow.circlepath",
                title: "還沒有查詢記錄",
                message: "到「查詢」頁輸入經文後按「查詢」"
            )
        } else {
            // 新的在上面。點一整列任何地方（含空白處）都開啟：用 Table 的列選取，
            // 不是在每個 Text 掛 onTapGesture（那樣只有點到字本身才有反應）
            Table(history.reversed(), selection: $selectedRow) {
                TableColumn("查詢") { item in
                    Text(item.searchDsl)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.tint)
                }
                TableColumn("譯本") { item in
                    Text(item.config.displayNames.joined(separator: "、"))
                        .foregroundStyle(.secondary)
                }
                TableColumn("節數") { item in
                    Text("\(item.verses.count)")
                }
                .width(50)
                TableColumn("") { item in
                    Button {
                        history.removeAll { $0.id == item.id }
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.red)
                    .help("刪除這筆記錄")
                }
                .width(28)
            }
            // 右鍵選單：開啟／刪除
            .contextMenu(forSelectionType: UUID.self) { ids in
                if let id = ids.first {
                    Button("開啟") { onOpen(id) }
                    Button("刪除", role: .destructive) { history.removeAll { $0.id == id } }
                }
            }
            .onChange(of: selectedRow) { id in
                guard let id else { return }
                // 等這一輪點擊處理完再判斷：點垃圾桶時這筆已經被刪掉，就不要跳頁
                DispatchQueue.main.async {
                    selectedRow = nil  // 清掉選取，下次點同一列還會再觸發
                    if history.contains(where: { $0.id == id }) { onOpen(id) }
                }
            }
        }
    }
}

// MARK: - 3. 經文查詢結果 ＆ placeholders 頁

struct ResultPage: View {
    let result: BibleSearchResult?
    @Binding var placeholders: [KeynotePlaceholder]
    var onRequery: ((BibleSearchResult, BibleServiceConfig) -> Void)?

    var body: some View {
        HSplitView {
            // 最小寬度要放得下底部列（五個譯本開關＋還原＋用新譯本查詢）
            ResultSection(result: result, onRequery: onRequery)
                .frame(minWidth: 480)
            PlaceholderSection(placeholders: $placeholders)
                .frame(minWidth: 280, idealWidth: 340)
        }
    }
}

// MARK: - 3. 經文查詢結果

struct ResultSection: View {
    let result: BibleSearchResult?
    // 「重新查詢」：用這筆的查詢字串＋底部列調整過的譯本再查一次（nil 就不顯示按鈕）
    var onRequery: ((BibleSearchResult, BibleServiceConfig) -> Void)?

    var body: some View {
        if let result {
            ResultContent(result: result, onRequery: onRequery)
        } else {
            ContentUnavailableHint(
                icon: "book",
                title: "尚未選擇查詢結果",
                message: "查詢後，或在「記錄」頁點一筆，經文會顯示在這裡"
            )
        }
    }
}

private struct ResultContent: View {
    let result: BibleSearchResult
    var onRequery: ((BibleSearchResult, BibleServiceConfig) -> Void)?
    // 底部列調整過的譯本勾選，以結果 id 為 key 各筆分開記；沒調過的就是那筆原本查的譯本。
    // 不用「換一筆就重設」的做法：macOS 13 的 onChange 閉包拿到的是換之前那筆的舊值，會重設成錯的譯本
    @State private var editedConfigs: [UUID: BibleServiceConfig] = [:]

    private var requeryConfig: BibleServiceConfig {
        get { editedConfigs[result.id] ?? result.config }
        nonmutating set { editedConfigs[result.id] = newValue }
    }

    private var requeryConfigBinding: Binding<BibleServiceConfig> {
        Binding(get: { requeryConfig }, set: { requeryConfig = $0 })
    }

    private var isChanged: Bool { requeryConfig.enabledTokens != result.config.enabledTokens }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(result.searchDsl).font(.title2.bold())
                Spacer()
                Button {} label: { Label("複製", systemImage: "doc.on.doc") }
                Button {} label: { Label("另開視窗", systemImage: "macwindow") }
            }
            .padding(12)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(result.verses, id: \.self) { group in
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(group.translations, id: \.self) { t in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(t.book) \(group.chapter):\(group.verse) · \(t.translation)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(t.content).textSelection(.enabled)
                                }
                            }
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()

            // 底部列：譯本開關（預設是這筆原本查的）＋ 重新查詢（高度跟右邊「產生 Keynote」列對齊）
            HStack(spacing: 4) {
                Text("譯本").font(.caption).foregroundStyle(.secondary)
                TranslationToggles(config: requeryConfigBinding, font: .caption)
                if isChanged {
                    Button("還原") { editedConfigs[result.id] = nil }
                        .buttonStyle(.link)
                        .font(.caption)
                        .help("回到這筆原本查的譯本")
                }
                Spacer()
                if let onRequery {
                    Button {
                        onRequery(result, requeryConfig)
                    } label: {
                        Label(isChanged ? "用新譯本查詢" : "重新查詢", systemImage: "arrow.clockwise")
                    }
                    .disabled(requeryConfig.enabledTokens.isEmpty)
                    .help(requeryConfig.enabledTokens.isEmpty
                          ? "請至少勾選一個譯本"
                          : "用「\(result.searchDsl)」和勾選的譯本再查一次")
                }
            }
            .padding(12)
        }
    }
}

// MARK: - 3. placeholders

struct PlaceholderSection: View {
    @Binding var placeholders: [KeynotePlaceholder]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Placeholders").font(.headline)
                Spacer()
                Menu {
                    Button("{中}") {}
                    Button("{英}") {}
                } label: {
                    Label("常用格式", systemImage: "hare")
                }
                .fixedSize()
                Button {
                    placeholders.append(KeynotePlaceholder(placeholder: "", format: ""))
                } label: {
                    Label("新增", systemImage: "plus")
                }
            }
            .padding(12)

            Table(placeholders) {
                TableColumn("佔位符") { item in
                    TextField("佔位符", text: binding(item.id, \.placeholder))
                        .textFieldStyle(.roundedBorder)
                }
                TableColumn("格式") { item in
                    TextField("格式", text: binding(item.id, \.format))
                        .textFieldStyle(.roundedBorder)
                }
                TableColumn("") { item in
                    Button {
                        placeholders.removeAll { $0.id == item.id }
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.red)
                }
                .width(28)
            }

            Divider()

            HStack {
                Toggle("同時匯出 PNG", isOn: .constant(true))
                Spacer()
                Button {} label: { Label("產生 Keynote", systemImage: "play.rectangle") }
                    .buttonStyle(.borderedProminent)
            }
            .padding(12)
        }
    }

    private func binding(_ id: UUID, _ keyPath: WritableKeyPath<KeynotePlaceholder, String>) -> Binding<String> {
        Binding(
            get: { placeholders.first { $0.id == id }?[keyPath: keyPath] ?? "" },
            set: { value in
                guard let i = placeholders.firstIndex(where: { $0.id == id }) else { return }
                placeholders[i][keyPath: keyPath] = value
            })
    }
}
