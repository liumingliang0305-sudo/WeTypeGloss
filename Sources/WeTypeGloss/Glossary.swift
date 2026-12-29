import Foundation
import Translation

struct Glossary: Sendable {
    private var words: [String: String] = [:]

    init() throws {
        let file = Bundle.main.url(forResource: "Words", withExtension: "tsv")
            ?? Bundle.module.url(forResource: "Words", withExtension: "tsv")
        guard let file else { throw CocoaError(.fileNoSuchFile) }
        let data = try String(contentsOf: file, encoding: .utf8)
        words.reserveCapacity(155_000)
        for line in data.utf8.split(separator: 10) {
            guard let tab = line.firstIndex(of: 9) else { continue }
            words[String(decoding: line[..<tab], as: UTF8.self)] =
                String(decoding: line[line.index(after: tab)...], as: UTF8.self)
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
    /// Suppress a phonetic echo such as 能利 → Nengli, only on the model path.
    static func isUseful(_ translation: String, for word: String) -> Bool {
        guard translation.utf8.contains(where: { (65...90).contains($0) || (97...122).contains($0) })
        else { return false }
        guard word.unicodeScalars.allSatisfy({ $0.properties.isIdeographic }),
              let pinyin = word.applyingTransform(.mandarinToLatin, reverse: false) else { return true }
        func letters(_ value: String) -> String {
            value.folding(options: [.caseInsensitive, .diacriticInsensitive],
                          locale: Locale(identifier: "en_US_POSIX")).filter(\.isLetter)
        }
        return letters(translation) != letters(pinyin)
    }

    // Only installed languages. Each result is forwarded as soon as it arrives.
    static func stream(_ words: [String], receive: @Sendable (String, String) async -> Void) async throws {
        let session = TranslationSession(installedSource: .init(identifier: "zh-Hans"),
                                         target: .init(identifier: "en"))
        let requests = words.map { TranslationSession.Request(sourceText: $0) }
        for try await response in session.translate(batch: requests) {
            try Task.checkCancellation()
            let english = response.targetText.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if isUseful(english, for: response.sourceText) {
                await receive(response.sourceText, english)
            }
        }
    }
}
