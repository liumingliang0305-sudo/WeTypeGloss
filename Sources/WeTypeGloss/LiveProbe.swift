import AppKit

/// Deliver synthetic events to our own view only. Never post into the system event stream.
@MainActor
enum LiveProbe {
    static func run(_ monitor: Monitor, repetitions: Int) async -> String {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 680, height: 240),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = "WeTypeGloss · 微信拼音测试，关闭窗口可停止"
        let view = NSTextView(frame: window.contentView!.bounds)
        view.font = .systemFont(ofSize: 20)
        view.textContainerInset = NSSize(width: 40, height: 40)
        window.contentView = view
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.makeFirstResponder(view)
        defer {
            monitor.expectedFirst = nil
            view.inputContext?.discardMarkedText()
            window.close()
        }
        try? await Task.sleep(for: .milliseconds(600))
        guard let input = view.inputContext, Monitor.isPinyin else { return "请先切换到微信拼音，再运行测试。" }
        let cases: [(String, String, [UInt16])] = [
            ("nengli", "能力", [45, 14, 45, 5, 37, 34]),
            ("nihao", "你好", [45, 34, 4, 0, 31]),
            ("nenglibuzu", "能力不足", [45, 14, 45, 5, 37, 34, 11, 32, 6, 32])
        ]
        func deliver(_ key: UInt16) {
            for down in [true, false] {
                if let cg = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down),
                   let event = NSEvent(cgEvent: cg) {
                    _ = input.handleEvent(event)
                }
            }
            // In-process events do not reach NSEvent's global monitor.
            monitor.wake()
        }

        var discovery = [Double]()
        var submission = [Double]()
        var total = [Double]()
        var compositions = 0
        var matched = [String: Int]()
        for _ in 0..<repetitions {
            for (name, expected, keys) in cases {
                for key in keys.dropLast() {
                    guard window.isKeyWindow, Monitor.isPinyin else { return "窗口失焦或输入法已切换，测试已停止。" }
                    deliver(key)
                    try? await Task.sleep(for: .milliseconds(45))
                }
                guard window.isKeyWindow else { return "窗口失焦，测试已停止。" }
                let alreadyVisible = monitor.presenter.snapshot?.row.words.first == expected
                monitor.expectedFirst = expected
                let start = ProcessInfo.processInfo.systemUptime
                deliver(keys.last!)
                try? await Task.sleep(for: .milliseconds(225))
                if view.hasMarkedText() { compositions += 1 }
                if !alreadyVisible, monitor.matchedAt >= start,
                   monitor.presenter.snapshot?.row.words.first == expected,
                   monitor.presenter.line?.english.first == monitor.presenter.glossary[expected] {
                    matched[name, default: 0] += 1
                    discovery.append((monitor.matchedAt - start) * 1000)
                    submission.append((monitor.submittedAt - monitor.matchedAt) * 1000)
                    total.append((monitor.submittedAt - start) * 1000)
                }
                monitor.expectedFirst = nil
                deliver(53)
                try? await Task.sleep(for: .milliseconds(125))
                view.string = ""
            }
        }
        let counts = cases.map { "\($0.0) \(matched[$0.0, default: 0])/\(repetitions)" }.joined(separator: " · ")
        let header = "已进入拼音组合 \(compositions)/\(repetitions * 3) 次。有效首选词样本\n" + counts
        guard !total.isEmpty else {
            return header + "\n没有有效计时。请检查辅助功能权限、暂停状态和微信首选词。"
        }
        func p95(_ values: [Double]) -> String {
            let value = values.sorted()[Int(ceil(Double(values.count) * 0.95)) - 1]
            return String(format: "%.2f ms", value)
        }
        return header + "\nP95 末键到读到首选词 \(p95(discovery))\n读到首选词到浮窗提交 \(p95(submission))\n末键到浮窗提交 \(p95(total))\n仅统计末键后发生变化并命中的首选词，不含屏幕刷新。"
    }
}
