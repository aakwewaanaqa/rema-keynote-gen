import SwiftUI

// 進階查詢的「2. 記錄」分頁：查過的清單，點一列（任何地方）就到結果頁顯示那一筆。
// history 直接綁 BibleSearchResultStore.results，在這裡刪除就是真的刪掉那筆記錄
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
            VStack(spacing: 0) {
                // 使用提示（macOS 14 以上）：放在表格上方，關掉後就不佔位置
                RemaInlineTip(.history)
                    .padding([.horizontal, .top], 12)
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
}
