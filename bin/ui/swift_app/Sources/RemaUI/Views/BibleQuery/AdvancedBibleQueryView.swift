import AppKit
import SwiftUI

struct AdvancedBibleQueryView: View {
    @EnvironmentObject var resultStore: BibleSearchResultStore
    @Environment(\.openWindow) private var openWindow

    @State var isSearchConfirmDisplaying = false
    @State var isCommonFormatPopupDisplaying = false

    @State var status = ""
    @State var isRunning = false

    // 查詢中彈窗：擋住整個視窗讓使用者不用管它，裡面有不確定進度圈跟取消按鈕。
    // currentQueryTask 留著是為了讓「取消」按鈕能取消還在進行的查詢
    @State var isProgressSheetDisplaying = false
    @State var queryStartedAt: Date?
    @State var currentQueryTask: BibleQueryTask?

    // 查詢失敗時把完整錯誤訊息存起來，用彈窗顯示方便複製，
    // 不然逾時這種情況光看 status 那行文字根本看不出卡在哪一步
    @State var errorDetail: String?
    @State var isErrorDetailDisplaying = false

    // 查詢「成功」但個別來源掛掉（例如某聖經網站故障）的警告，跟上面的失敗彈窗共用
    // ErrorDetailView，只是換個標題——這種訊息使用者常常要整段複製貼給我回報狀況，
    // 塞進 status 那行 caption 太短會被截斷，且不能選取文字
    @State var sourceErrorDetail: String?
    @State var isSourceErrorDetailDisplaying = false

    // 查詢負責把經文貼進預覽；#region/{token} 範本代換留到「產生 Keynote」那一步再處理，
    // placeholders 表格不跟著查詢結果走，放在 resultStore 共用（見 BibleSearchResultStore）
    func runQuery() {
        guard !isRunning else { return }
        isRunning = true
        isProgressSheetDisplaying = true
        queryStartedAt = Date()
        status = "查詢中..."
        let rawText = resultStore.searchDsl
        let enabledTokens = resultStore.bibleServiceConfig.enabledTokens
        let config = resultStore.bibleServiceConfig

        let task = BibleQueryTask()
        currentQueryTask = task
        task.start(rawText: rawText, enabledTokens: enabledTokens) { result in
            self.isRunning = false
            self.isProgressSheetDisplaying = false
            self.currentQueryTask = nil
            switch result {
            case .success(let (status, verses, sourceErrors)):
                self.status = status
                self.resultStore.results.append(
                    BibleSearchResult(searchDsl: rawText, config: config, verses: verses))
                if !sourceErrors.isEmpty {
                    self.sourceErrorDetail = sourceErrors.joined(separator: "\n\n---\n\n")
                    self.isSourceErrorDetailDisplaying = true
                }
            case .failure(let error):
                // 使用者主動取消不算查詢失敗，不用彈錯誤詳情視窗
                if error is QueryCancelledError {
                    self.status = "已取消查詢"
                    return
                }
                guard let queryError = error as? QueryError else { return }
                self.status = "查詢失敗: \(queryError.message)"
                let detail = [queryError.message, queryError.detail].compactMap { $0 }.filter {
                    !$0.isEmpty
                }
                self.errorDetail = detail.joined(separator: "\n\n---\n\n")
                self.isErrorDetailDisplaying = true
            }
        }
    }

    func cancelQuery() {
        currentQueryTask?.cancel()
    }

    func binding<Item: Identifiable, Value>(
        _ items: Binding<[Item]>,
        id: Item.ID,
        _ keypath: WritableKeyPath<Item, Value>
    ) -> Binding<Value> {
        Binding(
            get: { items.wrappedValue.first { $0.id == id }![keyPath: keypath] },
            set: { newVal in
                guard let idx = items.wrappedValue.firstIndex(where: { $0.id == id }) else {
                    return
                }
                items.wrappedValue[idx][keyPath: keypath] = newVal
            })
    }

    var body: some View {
        NavigationSplitView {
            List {
                Section("舊約") {
                    ForEach(oldTestamentBooks, id: \.self) { book in
                        BookRow(book: book, searchDsl: $resultStore.searchDsl)
                    }
                }
                Section("新約") {
                    ForEach(newTestamentBooks, id: \.self) { book in
                        BookRow(book: book, searchDsl: $resultStore.searchDsl)
                    }
                }
            }
            .listStyle(.sidebar)
            .environment(\.defaultMinListRowHeight, 20)
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                FlowLayout(spacing: 4) {
                    Toggle(isOn: $resultStore.bibleServiceConfig.fhl) {
                        Text("信望愛 CUV").font(.caption)
                    }.toggleStyle(.button)
                    Toggle(isOn: $resultStore.bibleServiceConfig.biblegatewayNiv) {
                        Text("NIV").font(.caption)
                    }.toggleStyle(.button)
                    Toggle(isOn: $resultStore.bibleServiceConfig.biblegatewayNkjv) {
                        Text("NKJV").font(.caption)
                    }.toggleStyle(.button)
                    Toggle(isOn: $resultStore.bibleServiceConfig.biblegatewayKjv) {
                        Text("KJV").font(.caption)
                    }.toggleStyle(.button)
                    Toggle(isOn: $resultStore.bibleServiceConfig.holynetGaeYeogGaeJeong) {
                        Text("개역개겅").font(.caption)
                    }.toggleStyle(.button)
                }.padding(.vertical, 8).padding(.horizontal, 12)

                Text(status)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Table(resultStore.results) {
                    TableColumn("") { result in
                        Button {
                            resultStore.results.removeAll { $0.id == result.id }
                        } label: {
                            Image(systemName: "trash")
                        }.foregroundColor(.red).buttonStyle(.borderless)
                    }.width(30)

                    TableColumn("查詢") { result in
                        if #available(macOS 26.0, *) {
                            Button {
                                openWindow(value: result.id)
                            } label: {
                                Text(result.searchDsl)
                            }.buttonStyle(.glassProminent)
                        } else {
                            Button {
                                openWindow(value: result.id)
                            } label: {
                                Text(result.searchDsl)
                            }.buttonStyle(.borderedProminent)
                        }
                    }

                    TableColumn("譯本") { result in
                        Text(result.config.displayNames.joined(separator: "、"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    TableColumn("節數") { result in
                        Text("\(result.verses.count)")
                    }.width(50)
                }
                .frame(minHeight: 200)
            }
        } detail: {
            VStack(alignment: .leading) {
                Button {
                    isCommonFormatPopupDisplaying = true
                } label: {
                    Image(systemName: "hare")
                }
                .popover(isPresented: $isCommonFormatPopupDisplaying) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("動畫").font(.caption).foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))]) {
                            Button {
                                resultStore.placeholders = KeynotePlaceholder.preset(
                                    languages: resultStore.bibleServiceConfig.selectedLanguages,
                                    layout: .allMerged
                                )
                            } label: {
                                Text("全合")
                            }
                        }
                        Divider()
                        Text("字幕").font(.caption).foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))]) {
                            Button {
                                resultStore.placeholders = KeynotePlaceholder.preset(
                                    languages: resultStore.bibleServiceConfig.selectedLanguages,
                                    layout: .bookMergedRangeSeparate
                                )
                            } label: {
                                Text("書合")
                            }
                            Button {
                                resultStore.placeholders = KeynotePlaceholder.preset(
                                    languages: resultStore.bibleServiceConfig.selectedLanguages,
                                    layout: .bookSplitRangeSeparate
                                )
                            } label: {
                                Text("書分")
                            }
                        }
                    }.padding(.all, 16).frame(width: 250)
                }
            }.padding(.all, 8)
            Table(resultStore.placeholders) {
                TableColumn("") { item in
                    HStack(alignment: .center, spacing: 16) {
                        Button {
                            guard resultStore.placeholders.count > 1 else { return }
                            resultStore.placeholders.removeAll(where: { $0.id == item.id })
                        } label: {
                            Image(systemName: "trash")
                        }.foregroundColor(.red).buttonStyle(.borderless)

                        Button {
                            let newItem = KeynotePlaceholder(
                                placeholder: "String", format: "String")
                            guard
                                let idx = resultStore.placeholders.firstIndex(where: {
                                    $0.id == item.id
                                })
                            else {
                                resultStore.placeholders.append(newItem)
                                return
                            }
                            resultStore.placeholders.insert(newItem, at: idx + 1)
                        } label: {
                            Image(systemName: "plus")
                        }.foregroundColor(.green).buttonStyle(.borderless)
                    }
                }.width(60)

                TableColumn("佔位符") { item in
                    TextField(
                        "佔位符", text: binding($resultStore.placeholders, id: item.id, \.placeholder)
                    )
                    .textFieldStyle(.roundedBorder)
                }

                TableColumn("格式") { item in
                    TextField("格式", text: binding($resultStore.placeholders, id: item.id, \.format))
                        .textFieldStyle(.roundedBorder)
                }
            }

        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    openWindow(id: "lyrics-composer")
                } label: {
                    Label("歌詞整理", systemImage: "music.note.list")
                }
            }
        }
        .searchable(text: $resultStore.searchDsl, prompt: "找聖經")
        .onSubmit(of: .search) {
            isSearchConfirmDisplaying = true
        }
        .alert("要查詢經文嗎？", isPresented: $isSearchConfirmDisplaying) {
            Button("查詢") { runQuery() }
            Button("取消", role: .cancel) {}
        } message: {
            Text(resultStore.searchDsl)
        }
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
            QueryProgressSheet(startedAt: queryStartedAt ?? Date(), onCancel: cancelQuery)
                .interactiveDismissDisabled()
        }
    }
}
