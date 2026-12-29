import Testing
@testable import WeTypeGloss

@Test func firstSixCandidates() {
    let row = CandidateRow("1 能力 2 能利 3 能离 4 能来 5 能立 6 能里 7 能")
    #expect(row?.words == ["能力", "能利", "能离", "能来", "能立", "能里"])
}

@Test func keepsEmojiAndPhrasesAligned() {
    #expect(CandidateRow("1 你好 2 👋 3 hello world")?.words == ["你好", "👋", "hello world"])
}

@Test func rejectsOtherLabels() {
    #expect(CandidateRow("候选") == nil)
    #expect(CandidateRow("1") == nil)
}

import AppKit

@Test func splitLabelsUseTheNumberedLine() {
    let labels = ["3", "能离", "2", "能利", "1", "能力", "nengli"]
    let positions = [160, 182, 90, 110, 15, 36, 42]
    let elements = labels.indices.map { i in
        AXLabel(text: labels[i], frame: CGRect(x: positions[i], y: i == 6 ? 10 : 32, width: 15, height: 16))
    }
    #expect(CandidateRow(labels: elements)?.words == ["能力", "能利", "能离"])
    #expect(CandidateRow(labels: Array(elements.prefix(4))) == nil)
}

@Test func wrapsAtBottomOfSecondaryDisplay() {
    let screen = CGRect(x: 1512, y: -98, width: 1920, height: 1080)
    let anchor = Placement.cocoaFrame(CGRect(x: 3350, y: 1000, width: 82, height: 60), primaryHeight: 982)
    #expect(anchor.minY == -78)
    let rect = Placement.panel(near: anchor, width: 525, in: screen)
    #expect(screen.contains(rect))
    #expect(rect.maxX == screen.maxX)
    #expect(rect.minY == anchor.maxY + 4)
}

@Test func followsBelowOnLeftDisplay() {
    let screen = CGRect(x: -1200, y: 0, width: 1200, height: 880)
    let anchor = CGRect(x: -500, y: 400, width: 400, height: 60)
    let rect = Placement.panel(near: anchor, width: 350, in: screen)
    #expect(rect.minX == anchor.minX)
    #expect(rect.maxY == anchor.minY - 4)
}

@Test func shipsWordsAndPhrases() throws {
    let glossary = try Glossary()
    #expect(glossary.count > 100_000)
    #expect(glossary["世界"] == "world")
    #expect(glossary["能力"] == "ability")
    #expect(glossary["你好"] == "hello")
    #expect(glossary["能力不足"] == "lack of ability")
}

@Test func unknownsNeverBlockOrDisplaceHits() throws {
    let row = try #require(CandidateRow("1 很长的临时测试短语 2 你好 3 👋 4 hello world 5 很长的临时测试短语 6 能力"))
    var line = GlossLine(row: row, glossary: try Glossary())
    #expect(line.unknown == ["很长的临时测试短语"])
    #expect(line.english == [nil, "hello", nil, nil, nil, "ability"])
    line.fill("很长的临时测试短语", with: "temporary phrase")
    line.fill("你好", with: "wrong")
    #expect(line.english == ["temporary phrase", "hello", nil, nil, "temporary phrase", "ability"])
    #expect(line.unknown.isEmpty)
}

@MainActor
@Test func staleResultsAfterRapidEditMoveAndDismiss() throws {
    _ = NSApplication.shared
    let presenter = Presenter(glossary: try Glossary())
    presenter.useModel = false
    let a = try #require(CandidateRow("1 能力 2 很长的临时测试短语"))
    let b = try #require(CandidateRow("1 你好 2 很长的临时测试短语"))
    // Offscreen fixture exercises the real presenter without showing windows in swift test.
    let offscreen = CGRect(x: 100_000, y: 20, width: 300, height: 32)
    presenter.update(Snapshot(row: a, frame: offscreen))
    let first = presenter.revision
    presenter.update(Snapshot(row: b, frame: offscreen))
    presenter.update(Snapshot(row: a, frame: offscreen))
    presenter.accept("很长的临时测试短语", "late", ticket: first)
    #expect(presenter.line?.english == ["ability", nil])
    let newest = presenter.revision
    presenter.update(Snapshot(row: a, frame: offscreen.offsetBy(dx: 100, dy: 0)))
    #expect(presenter.revision == newest)
    presenter.accept("很长的临时测试短语", "correct", ticket: newest)
    #expect(presenter.line?.english == ["ability", "correct"])
    presenter.update(nil)
    presenter.accept("很长的临时测试短语", "late again", ticket: newest)
    #expect(presenter.line == nil)
    #expect(!presenter.panel.visible)
}

@Test func emojiWithHiddenShortcut() {
    let row = CandidateRow("1 你好 👋 3 泥嚎 4 你号 5 拟好 6 倪浩 7 你哈哦")
    #expect(row?.words == ["你好", "👋", "泥嚎", "你号", "拟好", "倪浩"])
}

@Test func prefersEverydayAndSoftwareSenses() throws {
    let dictionary = try Glossary()
    let expected = [
        "项目": "project", "登录": "log in", "部署": "deploy", "权限": "permissions",
        "性能": "performance", "库存": "inventory", "消息": "message", "任务": "task",
        "收到": "got it", "没事": "it's okay", "在吗": "are you there?",
        "辛苦了": "thanks for your hard work", "等一下": "wait a moment",
        "软件工程师": "software engineer", "多线程": "multithreading",
        "编程语言": "programming language", "中药": "Chinese medicine",
        "北京": "Beijing", "拼音": "pinyin"
    ]
    for (word, gloss) in expected {
        #expect(dictionary[word] == gloss, "Unexpected translation for \(word)")
    }
}

@Test func ignoresModelPinyinEchoesOnly() {
    for (word, text) in [("能利", "Nengli"), ("能里", "Néng Lǐ."), ("倪浩", "Ni-Hao"),
                         ("你号", "NI HAO"), ("能立", "能立"), ("能来", "…")] {
        #expect(!LocalTranslation.isUseful(text, for: word))
    }
    for (word, text) in [("能离", "Can leave"), ("能来", "Can come"),
                         ("你号", "Your account"), ("你好啊", "Hello!"), ("测试版2", "Beta 2")] {
        #expect(LocalTranslation.isUseful(text, for: word))
    }
}
