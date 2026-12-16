import SwiftUI

// 進階查詢的「1. 查詢」分頁：輸入經文、選書卷、勾譯本、查詢。
// 只吃資料跟 closure，真的查詢在 BibleQueryView.runQuery
struct QueryPage: View {
    @Binding var query: String
    @Binding var config: BibleServiceConfig
    // 上一次查詢的狀態（查詢完成幾節、失敗原因、已取消）
    var status: String = ""
    var isRunning: Bool = false
    var onQuery: () -> Void

    private var canQuery: Bool {
        !isRunning && !query.trimmingCharacters(in: .whitespaces).isEmpty && !config.enabledTokens.isEmpty
    }

    private var disabledReason: String? {
        if isRunning { return "查詢中…" }
        if query.trimmingCharacters(in: .whitespaces).isEmpty { return "請先輸入經文" }
        if config.enabledTokens.isEmpty { return "請至少勾選一個譯本" }
        return nil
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
                .help(disabledReason ?? "查詢經文（Enter）")
            }

            // 使用提示（macOS 14 以上）：卡片放在輸入框下面、譯本那排上面，關掉後就不佔位置
            RemaInlineTip(.query)

            HStack(spacing: 4) {
                Spacer()
                Text("譯本").font(.callout).foregroundStyle(.secondary)
                TranslationToggles(config: $config)
                Spacer()
            }

            if !status.isEmpty {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
