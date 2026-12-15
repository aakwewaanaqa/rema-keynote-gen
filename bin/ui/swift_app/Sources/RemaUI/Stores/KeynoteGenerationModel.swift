import AppKit
import SwiftUI
import UniformTypeIdentifiers

// 「產生 Keynote」整個流程：挑範本 → 挑母片＋要不要匯出 PNG → 挑輸出資料夾 → 真的動 Keynote。
// 結果視窗（BibleSearchResultView）跟進階查詢的結果頁（BibleQueryView）共用，
// 以前寫在 BibleSearchResultView 的 private 方法裡，新版查詢頁也要用才抽出來。
//
// 依序跳範本選擇、母片選單、輸出資料夾面板，都選好才真的動 Keynote（osascript 開檔/加投影片/匯出/關檔），
// 使用者取消任一步就整個放棄，不做部分執行。開著的檔案清單、母片清單都要透過 osascript 問 Keynote
// （母片那步約要等幾秒），所以一開始就把 isGenerating 設起來，讓按鈕轉圈、也擋住重複點擊
@MainActor
final class KeynoteGenerationModel: ObservableObject {
    @Published private(set) var isGenerating = false

    // 成功／失敗訊息用可以選取複製的 ErrorDetailView 顯示（見 sheet 的用法）
    @Published var isSuccessDisplaying = false
    @Published private(set) var successMessage = ""
    @Published var isErrorDisplaying = false
    @Published private(set) var errorDetail = ""

    // 「同時匯出 PNG 圖片」記住上次的選擇：常常只是要把經文貼進簡報、不需要出圖。
    // 跟畫面上 @AppStorage("generateKeynoteExportImages") 是同一個 key
    nonisolated static let exportImagesKey = "generateKeynoteExportImages"
    private var exportImages: Bool {
        get { AppDefaults.store.object(forKey: Self.exportImagesKey) as? Bool ?? true }
        set { AppDefaults.store.set(newValue, forKey: Self.exportImagesKey) }
    }

    // 專案根目錄的 keynotes/ 底下放現成的範本檔，挑範本檔的面板預設從這裡開，使用者少翻幾層資料夾
    private var defaultTemplateDir: URL {
        RemaPaths.repositoryRoot.appendingPathComponent("keynotes")
    }

    func generate(for result: BibleSearchResult, placeholders: [KeynotePlaceholder]) {
        guard !isGenerating else { return }

        isGenerating = true
        Task.detached {
            // 問不到開著的檔案（例如沒給 Keynote 自動化權限）不算錯，直接退回只用檔案面板挑範本
            let openDocuments = (try? listKeynoteOpenDocuments().get()) ?? []
            await MainActor.run {
                guard let templateURL = self.pickTemplate(openDocuments: openDocuments) else {
                    self.isGenerating = false
                    return
                }
                self.chooseMasterAndGenerate(for: result, placeholders: placeholders, templateURL: templateURL)
            }
        }
    }

    private func chooseMasterAndGenerate(
        for result: BibleSearchResult, placeholders: [KeynotePlaceholder], templateURL: URL
    ) {
        Task.detached {
            let layoutsOutcome = listKeynoteLayouts(templatePath: templateURL.path)
            await MainActor.run {
                switch layoutsOutcome {
                case .success(let layouts):
                    guard let options = self.pickGenerateOptions(layouts: layouts),
                          let outputDirURL = self.pickOutputDirectory(exportImages: options.exportImages)
                    else {
                        self.isGenerating = false
                        return
                    }
                    self.run(
                        for: result,
                        placeholders: placeholders,
                        templateURL: templateURL,
                        outputDirURL: outputDirURL,
                        masterName: options.masterName,
                        exportImages: options.exportImages
                    )
                case .failure(let error):
                    self.isGenerating = false
                    self.showError(error)
                }
            }
        }
    }

    private func run(
        for result: BibleSearchResult,
        placeholders: [KeynotePlaceholder],
        templateURL: URL,
        outputDirURL: URL,
        masterName: String?,
        exportImages: Bool
    ) {
        let rawText = result.searchDsl
        let enabledTokens = result.config.enabledTokens

        Task.detached {
            let outcome = await generateBibleKeynote(
                rawText: rawText,
                enabledTokens: enabledTokens,
                templatePath: templateURL.path,
                outputDir: outputDirURL.path,
                placeholders: placeholders,
                masterName: masterName,
                exportImages: exportImages
            )
            await MainActor.run {
                self.isGenerating = false
                switch outcome {
                case .success(let (status, exportDir, keynotePath, warnings)):
                    var lines = [status]
                    if let exportDir { lines.append("輸出位置：\(exportDir)") }
                    if let keynotePath { lines.append("簡報已存成並保持開啟：\(keynotePath)") }
                    lines.append(contentsOf: warnings)
                    self.successMessage = lines.joined(separator: "\n")
                    self.isSuccessDisplaying = true
                case .failure(let error):
                    self.showError(error)
                }
            }
        }
    }

    private func showError(_ error: GenerateKeynoteError) {
        let detail = [error.message, error.detail].compactMap { $0 }.filter { !$0.isEmpty }
        errorDetail = detail.joined(separator: "\n\n---\n\n")
        isErrorDisplaying = true
    }

    // 母片選單第一項是「沿用第 1 張投影片的母片」（masterName 為 nil，也就是原本的行為），其後列出範本裡所有母片；
    // 下面再一個「同時匯出 PNG 圖片」勾選框。回傳 nil 代表使用者按了取消；
    // 用一層 struct 包起來，才分得出「取消」跟「選了預設母片」
    private struct GenerateOptions {
        let masterName: String?
        let exportImages: Bool
    }

    private func pickGenerateOptions(layouts: [String]) -> GenerateOptions? {
        let popup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 280, height: 26), pullsDown: false)
        popup.addItem(withTitle: "沿用第 1 張投影片的母片")
        if !layouts.isEmpty {
            popup.menu?.addItem(.separator())
            // 用 NSMenuItem 直接加，不用 addItems(withTitles:)：後者遇到同名項目會把前一個蓋掉
            for layout in layouts {
                popup.menu?.addItem(NSMenuItem(title: layout, action: nil, keyEquivalent: ""))
            }
        }

        let exportCheckbox = NSButton(checkboxWithTitle: "同時匯出 PNG 圖片", target: nil, action: nil)
        exportCheckbox.state = exportImages ? .on : .off

        let stack = NSStackView(views: [popup, exportCheckbox])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.frame = NSRect(x: 0, y: 0, width: 280, height: 56)

        let alert = NSAlert()
        alert.messageText = "選擇母片"
        alert.informativeText = "新投影片會套用這張母片，母片裡的文字框內容要跟 placeholder 對得上才會被替換。簡報會存成 .key 並保持開啟；不勾匯出圖片就只貼上投影片。"
        alert.accessoryView = stack
        alert.addButton(withTitle: "下一步")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }

        exportImages = exportCheckbox.state == .on
        return GenerateOptions(
            masterName: popup.indexOfSelectedItem == 0 ? nil : popup.titleOfSelectedItem,
            exportImages: exportImages
        )
    }

    // Keynote 有開著（且存過檔）的文件就先跳選單讓使用者直接挑，最後一項「選擇其他檔案…」才開檔案面板；
    // 沒有開著的文件就直接開檔案面板，跟原本一樣。產生時用的是範本的暫存複本（見 KeynoteRunner.with_template_copy），
    // 開著的那份文件不會被動到，但也代表沒存檔的變更不會反映出來，所以有未儲存變更的項目要標出來
    private func pickTemplate(openDocuments: [KeynoteOpenDocument]) -> URL? {
        guard !openDocuments.isEmpty else { return pickTemplateFile() }

        let popup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 320, height: 26), pullsDown: false)
        // 用 NSMenuItem 直接加，不用 addItems(withTitles:)：後者遇到同名項目（不同資料夾的同名檔）會把前一個蓋掉
        for document in openDocuments {
            let url = URL(fileURLWithPath: document.path)
            let title = url.lastPathComponent + (document.modified ? "（有未儲存的變更）" : "")
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.toolTip = document.path
            popup.menu?.addItem(item)
        }
        popup.menu?.addItem(.separator())
        popup.menu?.addItem(NSMenuItem(title: "選擇其他檔案…", action: nil, keyEquivalent: ""))

        let alert = NSAlert()
        alert.messageText = "選擇 Keynote 範本"
        alert.informativeText = "可以直接使用 Keynote 中開著的檔案。產生時會用檔案上次儲存的內容，不會更動開著的文件；有未儲存的變更請先存檔。"
        alert.accessoryView = popup
        alert.addButton(withTitle: "下一步")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }

        let index = popup.indexOfSelectedItem
        guard openDocuments.indices.contains(index) else { return pickTemplateFile() }
        return URL(fileURLWithPath: openDocuments[index].path)
    }

    private func pickTemplateFile() -> URL? {
        let panel = NSOpenPanel()
        panel.title = "選擇 Keynote 範本"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "key")].compactMap { $0 }
        if FileManager.default.fileExists(atPath: defaultTemplateDir.path) {
            panel.directoryURL = defaultTemplateDir
        }
        return panel.runModal() == .OK ? panel.url : nil
    }

    // 不出圖時資料夾只用來放產生的 .key，標題跟著改，免得使用者以為還會輸出圖片
    private func pickOutputDirectory(exportImages: Bool) -> URL? {
        let panel = NSOpenPanel()
        panel.title = exportImages ? "選擇投影片輸出資料夾" : "選擇簡報存放資料夾"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }
}

// 成功／失敗彈窗，掛在要顯示的那個 View 上：.keynoteGenerationSheets(model)
extension View {
    func keynoteGenerationSheets(_ model: KeynoteGenerationModel) -> some View {
        self
            .sheet(isPresented: Binding(get: { model.isErrorDisplaying }, set: { model.isErrorDisplaying = $0 })) {
                ErrorDetailView(
                    detail: model.errorDetail,
                    isPresented: Binding(get: { model.isErrorDisplaying }, set: { model.isErrorDisplaying = $0 }))
            }
            .sheet(isPresented: Binding(get: { model.isSuccessDisplaying }, set: { model.isSuccessDisplaying = $0 })) {
                ErrorDetailView(
                    title: "Keynote 已產生",
                    detail: model.successMessage,
                    isPresented: Binding(get: { model.isSuccessDisplaying }, set: { model.isSuccessDisplaying = $0 }))
            }
    }
}
