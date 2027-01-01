import AppKit
import SwiftUI

// Spotlight／捷徑的「查經文」（執行檔 target 的 LookupVerseIntent）查完後，交給 App 顯示：
// 存進查詢紀錄（跟在「進階查詢」裡查的一樣），再打開那一筆的「查詢結果」視窗。
//
// 開視窗為什麼繞一圈用 URL（rema-bible://result/<id>，Info.plist 的 CFBundleURLTypes）：
// SwiftUI 的 openWindow 只能在 View 裡拿到，intent 在畫面外面呼叫不到。URL 會由 SwiftUI 送進
// 某個視窗的 onOpenURL（見下面的 handlesSpotlightResultURL），就算 App 一個視窗都沒開，
// SwiftUI 也會用入口視窗的 WindowGroup 開一個新的來接（見 AdvancedBibleQueryApp 的 handlesExternalEvents）
public enum SpotlightLookupHandoff {
    // 跟 App 預設勾選的來源一樣（信望愛 CUV + NIV）
    public static var sources: Set<BibleSource> {
        BibleSource.parse(tokens: BibleServiceConfig.appDefault.enabledTokens)
    }

    @MainActor
    public static func present(query: String, verses: [QueriedVerseGroup]) {
        let record = BibleSearchResult(searchDsl: query, config: .appDefault, verses: verses)
        BibleSearchResultStore.shared.results.append(record)
        NSWorkspace.shared.open(url(for: record.id))
    }

    static let urlScheme = "rema-bible"

    static func url(for id: UUID) -> URL {
        URL(string: "\(urlScheme)://result/\(id.uuidString)")!
    }

    static func resultID(from url: URL) -> UUID? {
        guard url.scheme == urlScheme, url.host == "result" else { return nil }
        return UUID(uuidString: url.lastPathComponent)
    }
}

private struct SpotlightResultURLHandler: ViewModifier {
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content
            // 已經開著的視窗優先接這個 URL，不要每次都多開一個入口視窗
            .handlesExternalEvents(preferring: [SpotlightLookupHandoff.urlScheme], allowing: [SpotlightLookupHandoff.urlScheme])
            .onOpenURL { url in
                guard let id = SpotlightLookupHandoff.resultID(from: url) else { return }
                openWindow(value: id)
                NSApp.activate(ignoringOtherApps: true)
            }
    }
}

extension View {
    // 每個視窗的根 View 都掛，不管目前開著的是哪個視窗都能接 Spotlight 查完的結果
    func handlesSpotlightResultURL() -> some View {
        modifier(SpotlightResultURLHandler())
    }
}
