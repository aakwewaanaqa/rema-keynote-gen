import AppKit
import SwiftUI

// 另開視窗顯示單筆查詢結果的經文（不是 popover/sheet，是獨立視窗），
// 透過 AdvancedBibleQueryApp 的第二個 WindowGroup(for: UUID.self) 開啟
struct BibleSearchResultView: View {
    @EnvironmentObject var store: BibleSearchResultStore
    let resultID: UUID?

    @State private var filterText = ""
    @State private var currentMatchIndex = 0

    // 產生 Keynote 的整個流程（挑範本、母片、輸出資料夾）在 KeynoteGenerationModel，跟進階查詢的結果頁共用
    @StateObject private var keynote = KeynoteGenerationModel()

    var result: BibleSearchResult? {
        guard let resultID else { return nil }
        return store.results.first { $0.id == resultID }
    }

    // 符合搜尋字串的經節在 result.verses 中的索引；只要該節任一譯本符合就算
    var matchedIndices: [Int] {
        guard let result, !filterText.isEmpty else { return [] }
        return result.verses.indices.filter { idx in
            result.verses[idx].translations.contains { translation in
                translation.content.localizedCaseInsensitiveContains(filterText) ||
                translation.book.localizedCaseInsensitiveContains(filterText)
            }
        }
    }

    // 分享／複製用的純文字（見 Pure/BibleSearchResult+ShareText.swift）
    private var shareText: String {
        result?.shareText ?? ""
    }

    // 把 shareText 寫成暫存檔給分享用（見 SharingPickerButtonView 的說明：AirDrop 對純文字
    // 支援不穩定，分享檔案才穩定會出現 AirDrop）。用查詢字串當檔名，方便對方收到後看得懂內容
    private func writeShareFile() -> URL? {
        guard let result, !shareText.isEmpty else { return nil }
        let safeName = result.searchDsl
            .replacingOccurrences(of: "/", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let fileName = (safeName.isEmpty ? "經文" : safeName) + ".txt"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try shareText.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    var body: some View {
        Group {
            if let result {
                ScrollViewReader { proxy in
                    verseList(result: result)
                        .navigationTitle(result.searchDsl)
                        .searchable(text: $filterText, prompt: "在結果中搜尋經節內容")
                        .onSubmit(of: .search) {
                            goToNextMatch(proxy: proxy)
                        }
                        .onChange(of: filterText) { _ in
                            currentMatchIndex = 0
                            scrollToCurrentMatch(proxy: proxy)
                        }
                        .toolbar {
                            searchNavigationToolbar(proxy: proxy)
                        }
                }
            } else {
                Text("找不到這筆查詢結果")
                    .foregroundColor(.secondary)
                    .padding()
            }
        }
        .frame(minWidth: 420, minHeight: 400)
        .keynoteGenerationSheets(keynote)
    }

    // 用連續的 VStack 排版（不是 List），視覺上是一整段文字，
    // 沒有 List 自帶的分隔線與選取底色
    private func verseList(result: BibleSearchResult) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(Array(result.verses.enumerated()), id: \.offset) { index, verseGroup in
                    VerseRow(
                        verseGroup: verseGroup,
                        filterText: filterText,
                        isCurrentMatch: currentMatchIndex < matchedIndices.count && matchedIndices[currentMatchIndex] == index
                    )
                    .id(index)
                }
            }
            .padding()
        }
    }

    @ToolbarContentBuilder
    private func searchNavigationToolbar(proxy: ScrollViewProxy) -> some ToolbarContent {
        ToolbarItem {
            Button {
                if let result { keynote.generate(for: result, placeholders: store.placeholders) }
            } label: {
                if keynote.isGenerating {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "hammer")
                }
            }
            .keyboardShortcut("b", modifiers: [.command])
            .disabled(result == nil || keynote.isGenerating)
            .help("產生 Keynote")
        }
        ToolbarItem {
            Button {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(shareText, forType: .string)
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(result == nil)
            .help("複製全部經文")
        }
        ToolbarItem {
            SharingPickerToolbarButton(
                itemsProvider: { writeShareFile().map { [$0] } ?? [] },
                isEnabled: result != nil
            )
            .help("分享（AirDrop、訊息…）")
        }
        if !filterText.isEmpty {
            ToolbarItemGroup {
                Text(matchLabel)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
                    .padding(.leading, 10)
                Button {
                    goToPreviousMatch(proxy: proxy)
                } label: {
                    Image(systemName: "chevron.up")
                }
                .keyboardShortcut(.upArrow, modifiers: [])
                .disabled(matchedIndices.isEmpty)

                Button {
                    goToNextMatch(proxy: proxy)
                } label: {
                    Image(systemName: "chevron.down")
                }
                .keyboardShortcut(.downArrow, modifiers: [])
                .disabled(matchedIndices.isEmpty)
            }
        }
    }

    private var matchLabel: String {
        guard !matchedIndices.isEmpty else { return "0/0" }
        return "\(currentMatchIndex + 1)/\(matchedIndices.count)"
    }

    private func goToNextMatch(proxy: ScrollViewProxy) {
        guard !matchedIndices.isEmpty else { return }
        currentMatchIndex = (currentMatchIndex + 1) % matchedIndices.count
        scrollToCurrentMatch(proxy: proxy)
    }

    private func goToPreviousMatch(proxy: ScrollViewProxy) {
        guard !matchedIndices.isEmpty else { return }
        currentMatchIndex = (currentMatchIndex - 1 + matchedIndices.count) % matchedIndices.count
        scrollToCurrentMatch(proxy: proxy)
    }

    private func scrollToCurrentMatch(proxy: ScrollViewProxy) {
        guard matchedIndices.indices.contains(currentMatchIndex) else { return }
        withAnimation {
            proxy.scrollTo(matchedIndices[currentMatchIndex], anchor: .center)
        }
    }
}

// 實測發現：分享「純文字字串」時 AirDrop 常常不會出現在清單裡（不管是 ShareLink 還是
// NSSharingServicePicker 都一樣），但分享「檔案」AirDrop 就一定在——這是 AirDrop 本身
// 對文字型別支援不穩定，不是這兩個 API 的問題。所以改成點下分享才把經文寫成暫存 .txt 檔，
// 拿檔案去觸發分享，跟 Finder 分享檔案走同一條路。itemsProvider 用閉包延後到點擊當下才算，
// 避免每次畫面重繪都在寫暫存檔。
//
// 按鈕本身用 SwiftUI 的 Button（跟旁邊的產生 Keynote／複製一樣），toolbar 才會給它同樣的圖示大小與樣式；
// 以前整顆用 NSButton 包 NSViewRepresentable，圖示是 NSImage 預設的小尺寸，在 toolbar 裡又小又被擠扁。
// NSSharingServicePicker 需要一個 NSView 決定選單從哪裡彈出，所以在按鈕背景墊一個看不見的 NSView 當錨點
private struct SharingPickerToolbarButton: View {
    let itemsProvider: () -> [Any]
    let isEnabled: Bool

    @State private var anchor = SharingPickerAnchor()

    var body: some View {
        Button {
            let items = itemsProvider()
            guard !items.isEmpty, let view = anchor.view else { return }
            NSSharingServicePicker(items: items).show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
        } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .disabled(!isEnabled)
        .background(SharingPickerAnchorView(anchor: anchor))
    }
}

private final class SharingPickerAnchor {
    weak var view: NSView?
}

private struct SharingPickerAnchorView: NSViewRepresentable {
    let anchor: SharingPickerAnchor

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        anchor.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        anchor.view = nsView
    }
}

// 抽成獨立的 View，避免整個 body 表達式太複雜讓編譯器 type-check 逾時。
// 一節經文一個 row，裡面疊多個譯本（每個譯本各自一小段）
private struct VerseRow: View {
    let verseGroup: QueriedVerseGroup
    let filterText: String
    let isCurrentMatch: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(verseGroup.translations, id: \.self) { translation in
                TranslationRow(
                    verseGroup: verseGroup,
                    translation: translation,
                    filterText: filterText
                )
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
        .background(backgroundColor)
        .cornerRadius(6)
    }

    private var backgroundColor: Color {
        isCurrentMatch ? Color.accentColor.opacity(0.15) : Color.clear
    }
}

// 同一節經文底下，單一譯本的內容
private struct TranslationRow: View {
    let verseGroup: QueriedVerseGroup
    let translation: VerseTranslation
    let filterText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(translation.book) \(verseGroup.chapter):\(verseGroup.verse) · \(translation.translation)")
                .font(.caption)
                .foregroundColor(.secondary)
            content
                .textSelection(.enabled)
        }
    }

    @ViewBuilder
    private var content: some View {
        if filterText.isEmpty {
            Text(translation.content)
        } else {
            Text(highlightedAttributedString)
        }
    }

    // 把經文內容中符合搜尋字串的片段標黃，其餘保持原樣
    private var highlightedAttributedString: AttributedString {
        var attributed = AttributedString(translation.content)
        guard !filterText.isEmpty else { return attributed }
        var searchStart = attributed.startIndex
        while searchStart < attributed.endIndex,
              let range = attributed[searchStart...].range(of: filterText, options: .caseInsensitive) {
            attributed[range].backgroundColor = .yellow
            attributed[range].foregroundColor = .black
            searchStart = range.upperBound
        }
        return attributed
    }
}

