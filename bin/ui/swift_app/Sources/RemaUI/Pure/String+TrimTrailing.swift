import Foundation

extension String {
    // JS 的 trimEnd()：只砍尾端空白，保留開頭縮排（歌詞極少需要，但照原本行為做）
    func trimmingTrailingWhitespace() -> String {
        var view = Substring(self)
        while let last = view.last, last.isWhitespace {
            view.removeLast()
        }
        return String(view)
    }
}
