import AppKit
import SwiftUI

// 原生 .alert 在 macOS 上文字沒辦法選取複製，逾時、來源網站故障這種要貼給別人看的訊息，
// 用可以整段選取/複製的 sheet 取代單純顯示用的 alert。title 可以套失敗也可以套「成功但有警告」，
// 不是 private：BibleSearchResultView 的「產生 Keynote」錯誤/警告也共用這個元件
struct ErrorDetailView: View {
    var title: String = "查詢失敗"
    var detail: String
    @Binding var isPresented: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            ScrollView {
                Text(detail)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minWidth: 480, minHeight: 240)
            HStack {
                Spacer()
                Button("複製") {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(detail, forType: .string)
                }
                Button("關閉") { isPresented = false }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
    }
}
