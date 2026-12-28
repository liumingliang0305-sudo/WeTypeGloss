import CoreGraphics
import Foundation

/// 微信输入法 3.0.2 将整行候选按数字编号暴露为一段辅助功能文本。
struct CandidateRow: Equatable {
    let words: [String]

    init?(_ text: String) {
        let fields = text.split(whereSeparator: \.isWhitespace)
        guard fields.first == "1" else { return nil }
        var words: [String] = []
        var current: [Substring] = []
        for field in fields.dropFirst() {
            // WeType may hide the shortcut for an emoji (e.g. 1 你好 👋 3 泥嚎).
            if current.count >= 2, field == String(words.count + 3),
               let last = current.last, last.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation }) {
                words.append(current.dropLast().joined(separator: " "))
                if words.count == 6 { current.removeAll(); break }
                words.append(String(last))
                current.removeAll(keepingCapacity: true)
                if words.count == 6 { break }
                continue
            }
            if !current.isEmpty && field == String(words.count + 2) {
                words.append(current.joined(separator: " "))
                current.removeAll(keepingCapacity: true)
                if words.count == 6 { break }
            } else {
                current.append(field)
            }
        }
        if !current.isEmpty { words.append(current.joined(separator: " ")) }
        guard !words.isEmpty else { return nil }
        self.words = words
    }
}

/// Some versions expose each number and word as their own AXStaticText.
struct AXLabel: Sendable {
    let text: String
    let frame: CGRect
}

extension CandidateRow {
    init?(labels: [AXLabel]) {
        let sorted = labels.sorted { $0.frame.midX < $1.frame.midX }
        guard let first = sorted.first(where: { $0.text == "1" }) else { return nil }
        let line = sorted.filter {
            $0.frame.midX >= first.frame.midX && abs($0.frame.midY - first.frame.midY) <= first.frame.height * 0.6
        }
        guard line.count > 1, line[1].text != "2" else { return nil }
        self.init(line.map(\.text).joined(separator: " "))
    }
}
