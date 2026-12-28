import AppKit

@MainActor
enum Diagnostics {
    static func stats(_ name: String, _ values: [Double]) {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { print("\(name): no samples"); return }
        func percentile(_ fraction: Double) -> Double {
            sorted[Int(ceil(Double(sorted.count) * fraction)) - 1]
        }
        print(String(format: "%@ n=%d p50=%.5f p95=%.5f max=%.5f ms", name, sorted.count,
                     percentile(0.5), percentile(0.95), sorted.last!))
    }

    static func report(_ monitor: Monitor) {
        print("trusted=\(AXIsProcessTrusted()) pinyin=\(Monitor.isPinyin) reads=\(monitor.reads)")
        stats("last wake to changed AX result", monitor.measures.map(\.afterEvent))
        stats("AX read of changed row", monitor.measures.map(\.read))
        stats("AX result to initial panel submission", monitor.measures.map(\.submit))
    }

    static func run(_ monitor: Monitor, loadMS: Double) async {
        let presenter = monitor.presenter
        print("entries=\(presenter.glossary.count) load=\(loadMS) ms trusted=\(AXIsProcessTrusted()) pinyin=\(Monitor.isPinyin)")
        if CommandLine.arguments.contains("--translate-test") {
            let start = ProcessInfo.processInfo.systemUptime
            do {
                try await LocalTranslation.stream(["今天适合去散步", "我们一起去吃饭吧"]) { source, target in
                    print(source, target, (ProcessInfo.processInfo.systemUptime - start) * 1000, "ms")
                }
            } catch {
                print("Apple Translation failed:", error)
                exit(1)
            }
        }
        if CommandLine.arguments.contains("--bench") {
            let inputs = [
                ("nengli", "1 能力 2 能利 3 能离 4 能来 5 能立 6 能里 7 能", "ability"),
                ("nihao", "1 你好 👋 3 泥嚎 4 你号 5 拟好 6 倪浩 7 你哈哦", "hello"),
                ("nenglibuzu", "1 能力不足 2 能力 3 不足 4 能 5 工作 6 测试", "lack of ability")
            ]
            let frame = CGRect(x: 160, y: 120, width: 420, height: 58)
            presenter.useModel = false
            var lookup = [Double]()
            var total = [Double]()
            var parse = [Double]()
            for i in 0..<303 {
                let item = inputs[i % inputs.count]
                let begin = ProcessInfo.processInfo.systemUptime
                let row = CandidateRow(item.1)!
                let parsed = ProcessInfo.processInfo.systemUptime
                presenter.update(Snapshot(row: row, frame: frame))
                let end = ProcessInfo.processInfo.systemUptime
                precondition(presenter.line?.english.first == item.2 && presenter.panel.visible)
                let t = ProcessInfo.processInfo.systemUptime
                let result = GlossLine(row: row, glossary: presenter.glossary)
                let done = ProcessInfo.processInfo.systemUptime
                precondition(result == presenter.line)
                if i < 3 {
                    print(item.0, item.2, "first pass", (end - begin) * 1000, "ms")
                } else {
                    lookup.append((done - t) * 1000)
                    parse.append((parsed - begin) * 1000)
                    total.append((end - begin) * 1000)
                }
                try? await Task.sleep(for: .milliseconds(9))
            }
            presenter.update(nil)
            precondition(!presenter.panel.visible && presenter.panel.submissions == 303)
            stats("parse", parse)
            stats("six dictionary lookups", lookup)
            stats("sample text to panel submission", total)
        }
        NSApp.terminate(nil)
    }
}
