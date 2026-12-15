import RemaUI

// 執行檔只負責啟動；畫面、狀態、Preview 都在 Sources/RemaUI（見 RemaAppLauncher 的說明）
MainActor.assumeIsolated { RemaAppLauncher.run() }
