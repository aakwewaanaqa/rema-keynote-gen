import AppKit
import SwiftUI
import Vision

// UI smoke test（real run）：加了新功能之後，用真的 App 把每個舊頁面都打開一次，確認沒有壞掉。
// 給 AI agent／腳本用，入口是 ui_smoke.sh；不設環境變數時這支完全不會動作。
//
//   REMA_UI_SMOKE_OUT=<資料夾>       開啟 smoke 模式，截圖跟 report.json 寫到這裡
//   REMA_UI_SMOKE_FIXTURE=<json>     （選用）啟動前塞進 UserDefaults 的「舊版存檔」，
//                                    驗證升級後舊資料還讀得出來；格式見 Tests/UISmoke/fixtures/
//   REMA_UI_SMOKE_EXPECT=<json>      （選用）每個頁面畫面上一定要出現的文字
//
// smoke 模式下 UserDefaults 改用獨立的 suite（AppDefaults），每次啟動先清空，不會碰到平常使用的資料。
// 流程：依序開 pages 裡的每個視窗 → 等畫面穩定 → 截圖 + 從 accessibility 樹抓出畫面上所有文字
// → 檢查視窗有沒有出現、是不是一片空白、預期文字有沒有出現 → 寫 report.json → 結束 App
// （結束代碼：0 全部通過、1 有頁面不通過、2 逾時）
@MainActor
enum UISmoke {
    nonisolated static let suiteName = "com.ponito.AdvancedBibleQueryApp.ui-smoke"
    // 叫進階查詢視窗（BibleQueryView）切到某個分頁，object 是 BibleQueryTab
    nonisolated static let selectTabNotification = Notification.Name("RemaUISmokeSelectBibleQueryTab")

    private static let env = ProcessInfo.processInfo.environment
    static let outDir: URL? = env["REMA_UI_SMOKE_OUT"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    static var isActive: Bool { outDir != nil }

    private static var started = false
    private static var pages: [PageReport] = []

    struct PageReport: Codable {
        var name: String
        var windowTitle: String?
        var ok: Bool
        var problems: [String]
        var screenshot: String?
        var width: Int?
        var height: Int?
        var texts: [String]
    }

    struct Report: Codable {
        var ok: Bool
        var appVersion: String?
        var persistedResultCount: Int
        var pages: [PageReport]
    }

    // MARK: - 啟動前：準備隔離的 UserDefaults

    /// 在 App 建立任何 store 之前呼叫（main.swift）
    static func prepareDefaults() {
        guard isActive else { return }
        let defaults = AppDefaults.store
        defaults.removePersistentDomain(forName: suiteName)

        guard let path = env["REMA_UI_SMOKE_FIXTURE"] else { return }
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: path))
            guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                fatalError("REMA_UI_SMOKE_FIXTURE 必須是 JSON 物件：\(path)")
            }
            for (key, value) in dict where !key.hasPrefix("_") {
                // 物件／陣列 = App 用 JSONEncoder 存成 Data 的那種 key（例如 PersistedState）；其他原樣存
                if value is [String: Any] || value is [Any] {
                    defaults.set(try JSONSerialization.data(withJSONObject: value), forKey: key)
                } else {
                    defaults.set(value, forKey: key)
                }
            }
        } catch {
            fatalError("讀不到 REMA_UI_SMOKE_FIXTURE（\(path)）：\(error)")
        }
    }

    // MARK: - 依序打開每個頁面

    static func runIfNeeded(openWindow: OpenWindowAction, store: BibleSearchResultStore) {
        guard isActive, !started else { return }
        started = true

        // 某個頁面卡死（例如跳出 modal）時不要讓 agent 一直等
        DispatchQueue.main.asyncAfter(deadline: .now() + 90) {
            pages.append(PageReport(name: "timeout", ok: false, problems: ["90 秒內沒跑完"], texts: []))
            finish(store: store, exitCode: 2)
        }

        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            // 首頁是啟動時就開好的
            await capture(name: "home", window: NSApp.windows.first { $0.isVisible && $0.title == "Rema 工具" })

            // 進階查詢：一個視窗三個分頁，開出來預設在「查詢」，再依序切到「記錄」「經文查詢結果」各截一次
            if let queryWindow = await open(name: "bible-query", action: { openWindow(id: "bible-query") }) {
                for (name, tab) in [("bible-history", BibleQueryTab.history), ("bible-results", .result)] {
                    NotificationCenter.default.post(name: selectTabNotification, object: tab)
                    await capture(name: name, window: queryWindow)
                }
            }
            if let first = store.results.first {
                await open(name: "bible-result") { openWindow(value: first.id) }
            } else {
                pages.append(PageReport(
                    name: "bible-result", ok: true,
                    problems: ["略過：沒有已存的查詢結果（fixture 沒給 results）"], texts: []))
            }
            await open(name: "lyrics-composer") { openWindow(id: "lyrics-composer") }
            await open(name: "lyrics-keynote") { openWindow(id: "lyrics-keynote") }

            finish(store: store, exitCode: pages.allSatisfy(\.ok) ? 0 : 1)
        }
    }

    @discardableResult
    private static func open(name: String, action: () -> Void) async -> NSWindow? {
        let before = Set(NSApp.windows.map(ObjectIdentifier.init))
        action()
        var window: NSWindow?
        for _ in 0..<50 {  // 最多等 5 秒
            try? await Task.sleep(nanoseconds: 100_000_000)
            window = NSApp.windows.first { $0.isVisible && !before.contains(ObjectIdentifier($0)) }
            if window != nil { break }
        }
        await capture(name: name, window: window)
        return window
    }

    private static func capture(name: String, window: NSWindow?) async {
        guard let window else {
            pages.append(PageReport(name: name, ok: false, problems: ["視窗沒有出現"], texts: []))
            return
        }
        window.makeKeyAndOrderFront(nil)
        // 等 SwiftUI 排版、.task／onAppear 跑完
        try? await Task.sleep(nanoseconds: 1_500_000_000)

        var problems: [String] = []
        var report = PageReport(name: name, windowTitle: window.title, ok: true, problems: [], texts: [])
        var texts: [String] = []

        // 包含標題列跟 toolbar 的整個視窗框
        if let view = window.contentView?.superview ?? window.contentView,
           let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: rep)
            report.width = Int(view.bounds.width)
            report.height = Int(view.bounds.height)
            if isBlank(rep) { problems.append("畫面一片空白") }
            if let cg = rep.cgImage { texts += await recognizeText(cg) }
            if let png = rep.representation(using: .png, properties: [:]), let outDir {
                let file = "\(name).png"
                do {
                    try png.write(to: outDir.appendingPathComponent(file))
                    report.screenshot = file
                } catch {
                    problems.append("截圖存檔失敗：\(error.localizedDescription)")
                }
            }
        } else {
            problems.append("無法截圖")
        }

        collectTexts(window, depth: 0, into: &texts)
        var seen = Set<String>()
        report.texts = texts.filter { seen.insert($0).inserted }

        for expected in expectations[name] ?? [] {
            if !report.texts.contains(where: { $0.contains(expected) }) {
                problems.append("畫面上找不到預期文字「\(expected)」")
            }
        }

        report.problems = problems
        report.ok = problems.isEmpty
        pages.append(report)
    }

    // MARK: - 檢查工具

    private static let expectations: [String: [String]] = {
        guard let path = env["REMA_UI_SMOKE_EXPECT"],
              let data = FileManager.default.contents(atPath: path),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return [:] }
        return dict.compactMapValues { $0 as? [String] }
    }()

    /// 抽樣 24×24 個點，顏色種類少於 3 種就當作空白（沒畫出任何內容）
    private static func isBlank(_ rep: NSBitmapImageRep) -> Bool {
        var colors = Set<String>()
        let w = rep.pixelsWide, h = rep.pixelsHigh
        guard w > 0, h > 0 else { return true }
        for i in 0..<24 {
            for j in 0..<24 {
                guard let c = rep.colorAt(x: w * i / 24, y: h * j / 24) else { continue }
                colors.insert(String(format: "%.2f,%.2f,%.2f", c.redComponent, c.greenComponent, c.blueComponent))
                if colors.count >= 3 { return false }
            }
        }
        return true
    }

    /// 純 SwiftUI 的 Text／按鈕在沒有外部 accessibility client 時不會出現在 accessibility 樹裡，
    /// 所以再用 Vision OCR 讀截圖上實際畫出來的字（App 內處理，不需要額外權限）
    private static func recognizeText(_ image: CGImage) async -> [String] {
        await Task.detached {
            // 原圖跟放大 3 倍各辨識一次、結果合併（只給 OCR 用，存檔的 PNG 不變）：
            // 原圖（1 倍）常漏讀表格裡的小字、淺灰色字（例如記錄頁的「譯本」欄），
            // 放大後讀得到那些，但反而會把路徑裡的「/tmp」讀成「/mp」——兩種各有盲點，合併最穩
            var images = [image]
            if let big = upscaled(image, by: 3) { images.append(big) }
            return images.flatMap { target -> [String] in
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["zh-Hant", "en-US"]
                request.usesLanguageCorrection = false
                try? VNImageRequestHandler(cgImage: target).perform([request])
                return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            }
        }.value
    }

    nonisolated private static func upscaled(_ image: CGImage, by scale: Int) -> CGImage? {
        let width = image.width * scale, height = image.height * scale
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    /// 走訪 accessibility 樹收集畫面上的文字（label、title、value）。
    /// SwiftUI 的元素是私有類別，用 AnyObject 動態呼叫 NSAccessibility 的方法
    private static func collectTexts(_ element: Any, depth: Int, into texts: inout [String]) {
        guard depth < 60 else { return }
        let obj = element as AnyObject
        for value in [obj.accessibilityLabel?(), obj.accessibilityTitle?(), obj.accessibilityValue?() as Any?] {
            if let s = value as? String {
                let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { texts.append(t) }
            }
        }
        // NSWindow 的 accessibility children 不一定含 SwiftUI 的 hosting view，NSView 的 subviews 也要走
        var children: [Any] = obj.accessibilityChildren?() ?? []
        if let window = element as? NSWindow, let frame = window.contentView?.superview ?? window.contentView {
            children.append(frame)
        } else if let view = element as? NSView {
            children.append(contentsOf: view.subviews)
        }
        for child in children {
            collectTexts(child, depth: depth + 1, into: &texts)
        }
    }

    private static func finish(store: BibleSearchResultStore, exitCode: Int32) {
        let report = Report(
            ok: exitCode == 0,
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
            persistedResultCount: store.results.count,
            pages: pages
        )
        if let outDir {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try? encoder.encode(report).write(to: outDir.appendingPathComponent("report.json"))
        }
        exit(exitCode)
    }
}

// 平常用 UserDefaults.standard；smoke 模式改用獨立的 suite，不污染使用者的資料
enum AppDefaults {
    static let store: UserDefaults = {
        if ProcessInfo.processInfo.environment["REMA_UI_SMOKE_OUT"] != nil,
           let suite = UserDefaults(suiteName: UISmoke.suiteName) {
            return suite
        }
        return .standard
    }()
}
