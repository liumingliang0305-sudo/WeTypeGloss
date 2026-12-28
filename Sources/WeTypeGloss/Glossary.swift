import Foundation
import Translation

struct Glossary: Sendable {
    private var words: [String: String] = [:]

    init() throws {
        let file = Bundle.main.url(forResource: "Words", withExtension: "tsv")
            ?? Bundle.module.url(forResource: "Words", withExtension: "tsv")
        guard let file else { throw CocoaError(.fileNoSuchFile) }
        let data = try String(contentsOf: file, encoding: .utf8)
        words.reserveCapacity(105_000)
        for line in data.utf8.split(separator: 10) {
            guard let tab = line.firstIndex(of: 9) else { continue }
            words[String(decoding: line[..<tab], as: UTF8.self)] =
                String(decoding: line[line.index(after: tab)...], as: UTF8.self)
        }
        for (word, gloss) in [
            "能力": "ability", "能力不足": "lack of ability", "能力强": "capable",
            "你好": "hello", "你好吗": "how are you?", "你好啊": "hi", "你们好": "hello",
            "你好世界": "hello world", "你好呀": "hi", "您好": "hello",
            "工作": "work", "早上好": "good morning", "没关系": "that's OK",
            "谢谢": "thank you", "我": "I", "你": "you", "他": "he", "她": "she",
            "能": "can", "呢": "what about", "是": "be", "好": "good", "不": "no",
            "了": "already", "在": "at", "可以": "can", "的": "of", "有": "have",
            "开发": "develop", "测试": "test", "输入法": "input method", "微信": "WeChat",
            "人工智能": "AI", "没问题": "no problem", "我知道了": "got it"
        ] {
            words[word] = gloss
        }
    }

    var count: Int { words.count }
    subscript(word: String) -> String? { words[word] }
}

struct GlossLine: Equatable, Sendable {
    let row: CandidateRow
    private(set) var english: [String?]

    init(row: CandidateRow, glossary: Glossary) {
        self.row = row
        english = row.words.map { glossary[$0] }
    }

    var unknown: [String] {
        var result = [String]()
        for (word, gloss) in zip(row.words, english) where gloss == nil {
            if word.count <= 40, word.unicodeScalars.contains(where: { $0.properties.isIdeographic }),
               !result.contains(word) {
                result.append(word)
            }
        }
        return result
    }

    mutating func fill(_ word: String, with translation: String) {
        for i in row.words.indices where row.words[i] == word && english[i] == nil {
            english[i] = translation
        }
    }
}

enum LocalTranslation {
    // Only installed languages. Each result is forwarded as soon as it arrives.
    static func stream(_ words: [String], receive: @Sendable (String, String) async -> Void) async throws {
        let session = TranslationSession(installedSource: .init(identifier: "zh-Hans"),
                                         target: .init(identifier: "en"))
        let requests = words.map { TranslationSession.Request(sourceText: $0) }
        for try await response in session.translate(batch: requests) {
            try Task.checkCancellation()
            let english = response.targetText.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if english.utf8.contains(where: { (65...90).contains($0) || (97...122).contains($0) }) {
                await receive(response.sourceText, english)
            }
        }
    }
}
