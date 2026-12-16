import AppKit

// 執行檔 target（AdvancedBibleQueryApp/main.swift）唯一會呼叫的入口。
// 介面全部放在 RemaUI 這個 library 而不是執行檔 target，是因為 Xcode 不支援在 SwiftPM 執行檔 target 裡跑 #Preview
//（會要求 ENABLE_DEBUG_DYLIB，SwiftPM 沒辦法設）；放在 library 裡，選 RemaUI scheme 就能看 Preview
public enum RemaAppLauncher {
    @MainActor
    public static func run() {
        // UI smoke test 模式（REMA_UI_SMOKE_OUT）要在任何 store 讀 UserDefaults 之前先塞好 fixture
        UISmoke.prepareDefaults()

        // 使用提示（TipKit，macOS 14 以上才有）：要在任何畫面出現之前設定好
        RemaTips.configure()

        // `swift run` 這種裸執行檔預設不是「正常前景 App」，鍵盤輸入焦點不會轉過來
        // （即使畫面被 activate 拉到最前面，打字還是會跑進原本的 Terminal），要先設成 .regular
        NSApplication.shared.setActivationPolicy(.regular)
        AdvancedBibleQueryApp.main()
    }
}
