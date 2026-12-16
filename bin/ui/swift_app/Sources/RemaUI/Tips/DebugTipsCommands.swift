#if DEBUG
import AppKit
import SwiftUI
import TipKit

// 錄教學影片用的提示控制，整個檔案只在 Debug 版編譯（Release 版不會出現選單，也沒有這些程式碼）。
//
// 選單列「提示（錄影）」：
//   - 錄影模式：每次都顯示全部提示 —— 打勾後重新開啟 App 生效（Tips.showAllTipsForTesting）
//   - 重置提示記錄並重新開啟 —— 清掉「看過／關掉」的記錄（Tips.resetDatastore），提示回到第一次使用的狀態
// 兩個都要在 Tips.configure 之前呼叫，所以存成設定、下次啟動時套用（DebugTips.applyBeforeConfigure）。
//
// 也可以不用選單，直接用啟動參數（只影響這一次啟動，不會存起來）：
//   AdvancedBibleQueryApp.app/Contents/MacOS/AdvancedBibleQueryApp -RemaDebugShowAllTips YES
//   AdvancedBibleQueryApp.app/Contents/MacOS/AdvancedBibleQueryApp -RemaDebugResetTips YES

enum DebugTips {
    static let showAllKey = "RemaDebugShowAllTips"
    static let resetKey = "RemaDebugResetTips"

    // 啟動參數（-RemaDebugShowAllTips YES）也會從這裡讀到：UserDefaults 的 argument domain
    private static var defaults: UserDefaults { AppDefaults.store }

    @available(macOS 14, *)
    @MainActor
    static func applyBeforeConfigure() {
        if defaults.bool(forKey: resetKey) {
            try? Tips.resetDatastore()
            // 選單設的是一次性的，用完就清掉（啟動參數本來就只有這次）
            defaults.removeObject(forKey: resetKey)
        }
        if defaults.bool(forKey: showAllKey) {
            Tips.showAllTipsForTesting()
        }
    }

    /// 重新開啟 App，讓設定生效。只有打包成 .app 時才能自動重開，裸執行檔（swift run）就請使用者自己重開
    @MainActor
    static func relaunch() {
        let bundlePath = Bundle.main.bundlePath
        guard bundlePath.hasSuffix(".app") else {
            let alert = NSAlert()
            alert.messageText = "請手動重新開啟 App"
            alert.informativeText = "目前不是從 .app 執行（例如 swift run），沒辦法自動重開。設定已經存好，下次啟動就會生效。"
            alert.runModal()
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        // -n：開新的一份（這份馬上就會關掉）
        process.arguments = ["-n", bundlePath]
        try? process.run()
        NSApp.terminate(nil)
    }
}

struct DebugTipsCommands: Commands {
    @AppStorage(DebugTips.showAllKey, store: AppDefaults.store) private var showAllTips = false

    var body: some Commands {
        CommandMenu("提示（錄影）") {
            Toggle("錄影模式：每次都顯示全部提示", isOn: Binding(
                get: { showAllTips },
                set: { newValue in
                    showAllTips = newValue
                    askRelaunch(newValue ? "開啟錄影模式" : "關閉錄影模式")
                }
            ))
            Button("重置提示記錄並重新開啟") {
                AppDefaults.store.set(true, forKey: DebugTips.resetKey)
                DebugTips.relaunch()
            }
            Divider()
            Text("只有 Debug 版有這個選單")
        }
    }

    @MainActor
    private func askRelaunch(_ action: String) {
        let alert = NSAlert()
        alert.messageText = "要重新開啟 App 嗎？"
        alert.informativeText = "\(action)要重新開啟 App 才會生效。"
        alert.addButton(withTitle: "立即重新開啟")
        alert.addButton(withTitle: "稍後")
        if alert.runModal() == .alertFirstButtonReturn {
            DebugTips.relaunch()
        }
    }
}
#endif

import SwiftUI

extension Scene {
    /// Debug 版加上「提示（錄影）」選單；Release 版原樣不動
    func debugTipsCommands() -> some Scene {
        #if DEBUG
        return commands { DebugTipsCommands() }
        #else
        return self
        #endif
    }
}
