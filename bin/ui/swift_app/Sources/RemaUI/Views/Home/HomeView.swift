import SwiftUI

// App 開啟後的第一個畫面：選要「查經文」、「歌詞整理」還是「歌詞產生 Keynote」，各自開獨立視窗
// （WindowGroup id "bible-query" / "lyrics-composer" / "lyrics-keynote"，見 AdvancedBibleQueryApp.swift）。
// 這個入口視窗選完之後不會自動關閉，方便之後想切換另一項功能時直接回來點。
struct HomeView: View {
    @Environment(\.openWindow) private var openWindow
    @EnvironmentObject private var resultStore: BibleSearchResultStore

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 6) {
                Text("Rema 工具").font(.largeTitle.bold())
                Text("選擇要處理的項目").foregroundStyle(.secondary)
            }

            HStack(spacing: 20) {
                optionCard(
                    title: "查經文",
                    subtitle: "查詢經文、套範本產生 Keynote",
                    icon: "book.closed"
                ) {
                    openWindow(id: "bible-query")
                }
                optionCard(
                    title: "歌詞整理",
                    subtitle: "解析多語歌詞、逐頁對齊、輸出 TXT",
                    icon: "music.note.list"
                ) {
                    openWindow(id: "lyrics-composer")
                }
                optionCard(
                    title: "歌詞產生 Keynote",
                    subtitle: "整個資料夾的歌詞 TXT 套範本、匯出 PNG",
                    icon: "rectangle.stack"
                ) {
                    openWindow(id: "lyrics-keynote")
                }
            }
        }
        .padding(40)
        .frame(minWidth: 680, minHeight: 320)
        // UI smoke test（REMA_UI_SMOKE_OUT）從這裡開始依序打開每個頁面；平常不會動作
        .onAppear { UISmoke.runIfNeeded(openWindow: openWindow, store: resultStore) }
    }

    private func optionCard(
        title: String, subtitle: String, icon: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 40))
                    .foregroundStyle(.tint)
                Text(title).font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .frame(width: 190, height: 170)
            .background(Color.secondary.opacity(0.08))
            .cornerRadius(14)
        }
        .buttonStyle(.plain)
    }
}
