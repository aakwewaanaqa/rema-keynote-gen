import AppKit
import SwiftUI

// 進階查詢的「3. 經文查詢結果」分頁：左邊經文（ResultSection）、右邊 placeholders（PlaceholderSection）。
// 只吃資料跟 closure，真的動作（查詢、開視窗、產生 Keynote）由 BibleQueryView 透過 ResultPageActions 傳進來；
// Preview 不傳 actions 時，需要動作的按鈕（重新查詢、另開視窗、產生 Keynote）就不顯示

struct ResultPageActions {
    // 用這筆的查詢字串＋底部列調整過的譯本再查一次
    var requery: (BibleSearchResult, BibleServiceConfig) -> Void
    var openInWindow: (BibleSearchResult) -> Void
    var generateKeynote: (BibleSearchResult) -> Void
}

struct ResultPage: View {
    let result: BibleSearchResult?
    @Binding var placeholders: [KeynotePlaceholder]
    var isRequerying = false
    var isGeneratingKeynote = false
    var actions: ResultPageActions?

    var body: some View {
        HSplitView {
            // 最小寬度要放得下底部列（五個譯本開關＋還原＋用新譯本查詢）
            ResultSection(result: result, isRequerying: isRequerying, actions: actions)
                .frame(minWidth: 480)
            PlaceholderSection(
                placeholders: $placeholders,
                // 「常用格式」依這筆結果查了哪些譯本產生對應的 placeholder
                presetLanguages: result?.config.selectedLanguages ?? BibleServiceConfig.appDefault.selectedLanguages,
                isGenerating: isGeneratingKeynote,
                generate: result.flatMap { result in actions.map { actions in { actions.generateKeynote(result) } } }
            )
            .frame(minWidth: 280, idealWidth: 340)
        }
    }
}

// MARK: - 經文

struct ResultSection: View {
    let result: BibleSearchResult?
    var isRequerying = false
    var actions: ResultPageActions?

    var body: some View {
        if let result {
            ResultContent(result: result, isRequerying: isRequerying, actions: actions)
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
    var isRequerying: Bool
    var actions: ResultPageActions?

    // 底部列調整過的譯本勾選，以結果 id 為 key 各筆分開記；沒調過的就是那筆原本查的譯本。
    // 不用「換一筆就重設」的做法：macOS 13 的 onChange 閉包拿到的是換之前那筆的舊值，會重設成錯的譯本
    @State private var editedConfigs: [UUID: BibleServiceConfig] = [:]
    @State private var didCopy = false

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
                Button {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(result.shareText, forType: .string)
                    didCopy = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { didCopy = false }
                } label: {
                    Label(didCopy ? "已複製" : "複製", systemImage: didCopy ? "checkmark" : "doc.on.doc")
                }
                .disabled(result.verses.isEmpty)
                .help("複製全部經文")
                if let actions {
                    Button {
                        actions.openInWindow(result)
                    } label: {
                        Label("另開視窗", systemImage: "macwindow")
                    }
                    .help("在獨立視窗開這筆結果（可以搜尋經文、分享）")
                }
            }
            .padding(12)

            Divider()

            if result.verses.isEmpty {
                ContentUnavailableHint(
                    icon: "text.magnifyingglass",
                    title: "沒有查到經文",
                    message: "檢查查詢字串，或換個譯本再查一次"
                )
            } else {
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
            }

            // 使用提示（macOS 14 以上）：說明下面這排譯本開關＋重新查詢。
            // 結果頁的提示都用卡片不用 popover：按鈕在視窗右下角，popover 會伸出視窗或蓋住表格（見 Tips/RemaTips.swift）
            RemaInlineTip(.requery)
                .padding([.horizontal, .bottom], 12)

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
                if let actions {
                    Button {
                        actions.requery(result, requeryConfig)
                    } label: {
                        Label(isChanged ? "用新譯本查詢" : "重新查詢", systemImage: "arrow.clockwise")
                    }
                    .disabled(isRequerying || requeryConfig.enabledTokens.isEmpty)
                    .help(requeryConfig.enabledTokens.isEmpty
                          ? "請至少勾選一個譯本"
                          : "用「\(result.searchDsl)」和勾選的譯本再查一次（會新增一筆記錄）")
                }
            }
            .padding(12)
        }
    }
}

// MARK: - placeholders

struct PlaceholderSection: View {
    @Binding var placeholders: [KeynotePlaceholder]
    var presetLanguages: [TranslationLanguage] = BibleServiceConfig.appDefault.selectedLanguages
    var isGenerating = false
    // nil：沒有可以產生的結果（或 Preview），不顯示「產生 Keynote」
    var generate: (() -> Void)?

    // 跟產生 Keynote 時「選擇母片」對話框裡的勾選框是同一個設定（KeynoteGenerationModel.exportImagesKey）
    @AppStorage(KeynoteGenerationModel.exportImagesKey) private var exportImages = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Placeholders").font(.headline)
                Spacer()
                Menu {
                    Section("動畫") {
                        Button("全合") { applyPreset(.allMerged) }
                    }
                    Section("字幕") {
                        Button("書合") { applyPreset(.bookMergedRangeSeparate) }
                        Button("書分") { applyPreset(.bookSplitRangeSeparate) }
                    }
                } label: {
                    Label("常用格式", systemImage: "hare")
                }
                .fixedSize()
                .help("依這筆結果的譯本，整組換成常用的 placeholder")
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
                    // 至少留一列（跟舊版一樣），不然產生 Keynote 沒東西可以代換
                    .disabled(placeholders.count <= 1)
                    .help(placeholders.count <= 1 ? "至少要留一列" : "刪除這列")
                }
                .width(28)
            }

            // 使用提示（macOS 14 以上）：說明下面的「產生 Keynote」；用卡片的原因見 ResultContent 的 requery 提示
            if generate != nil {
                RemaInlineTip(.generateKeynote)
                    .padding(12)
            }

            Divider()

            HStack {
                Toggle("同時匯出 PNG", isOn: $exportImages)
                Spacer()
                if let generate {
                    Button(action: generate) {
                        if isGenerating {
                            ProgressView().controlSize(.small)
                        } else {
                            Label("產生 Keynote", systemImage: "play.rectangle")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isGenerating)
                    .help("挑範本、母片、輸出資料夾後產生投影片")
                }
            }
            .padding(12)
        }
    }

    private func applyPreset(_ layout: PlaceholderLayout) {
        placeholders = KeynotePlaceholder.preset(languages: presetLanguages, layout: layout)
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
