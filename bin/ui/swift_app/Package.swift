// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BibleQueryApp",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "AdvancedBibleQueryApp", targets: ["AdvancedBibleQueryApp"]),
        // 宣告成 product，Xcode 才會產生 RemaUI scheme（看 #Preview 要選這個 scheme）
        .library(name: "RemaUI", targets: ["RemaUI"]),
    ],
    targets: [
        // 查經文（search DSL、各聖經來源）、範本代換、Keynote（osascript）、歌詞解析——
        // 以前是 src/ 底下的 Ruby，App 透過 Process 呼叫 *_cli.rb；現在全部搬進這個 library，App 直接呼叫
        .target(
            name: "RemaCore",
            linkerSettings: [.linkedLibrary("xml2")]
        ),
        // SwiftUI 介面（畫面、狀態、#Preview）。獨立成 library 是因為 Xcode 不支援在執行檔 target 跑 Preview：
        // 看 Preview 時 Xcode 上方 scheme 選 RemaUI
        .target(
            name: "RemaUI",
            dependencies: ["RemaCore"]
        ),
        // 只有 main.swift，呼叫 RemaUI 的 RemaAppLauncher.run()
        .executableTarget(
            name: "AdvancedBibleQueryApp",
            dependencies: ["RemaUI"]
        ),
        .testTarget(
            name: "RemaCoreTests",
            dependencies: ["RemaCore"]
        ),
    ]
)
