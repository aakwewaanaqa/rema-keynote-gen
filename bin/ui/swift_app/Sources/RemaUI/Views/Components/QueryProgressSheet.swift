import Combine
import SwiftUI

// 查詢中顯示的彈窗：不確定進度圈 + 已耗時秒數 + 現在這台 Mac 的網路上下傳速度 + 取消按鈕。
// 網路速度是量整台機器的網路介面流量（跟 Activity Monitor 同一種數字），不是這次查詢本身傳了多少資料——
// 帶查經班的人在教會現場常常 Wi-Fi 很多人擠，這裡是要讓人一眼看出「現在是不是網路本身就很慢」。
// 取消會真的把進行中的網路請求取消掉，見 BibleQueryTask.cancel()
struct QueryProgressSheet: View {
    let startedAt: Date
    let onCancel: () -> Void

    @State private var elapsed: TimeInterval = 0
    @StateObject private var networkMonitor = NetworkThroughputMonitor()
    private let timer = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("查詢中…")
                .font(.headline)
            Text(String(format: "已耗時 %.1f 秒", elapsed))
                .font(.caption)
                .foregroundColor(.secondary)
                .monospacedDigit()

            HStack(spacing: 16) {
                Label(formatSpeed(networkMonitor.downloadKBps), systemImage: "arrow.down")
                Label(formatSpeed(networkMonitor.uploadKBps), systemImage: "arrow.up")
            }
            .font(.caption)
            .foregroundColor(.secondary)
            .monospacedDigit()

            Button("取消", role: .cancel, action: onCancel)
                .keyboardShortcut(.cancelAction)
        }
        .padding(24)
        .frame(width: 260)
        .onReceive(timer) { now in
            elapsed = now.timeIntervalSince(startedAt)
        }
        .onAppear { networkMonitor.start() }
        .onDisappear { networkMonitor.stop() }
    }

    private func formatSpeed(_ kbps: Double) -> String {
        kbps >= 1024
            ? String(format: "%.1f MB/s", kbps / 1024)
            : String(format: "%.0f KB/s", kbps)
    }
}
