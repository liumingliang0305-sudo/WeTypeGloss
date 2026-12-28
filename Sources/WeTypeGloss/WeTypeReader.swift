import Cocoa

struct Snapshot: Equatable, Sendable {
    let row: CandidateRow
    let frame: CGRect // AX coordinates, origin at the top left of the primary display
}

private struct Attributes {
    let values: [AnyObject]

    init?(_ element: AXUIElement, _ names: [String]) {
        var result: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, names as CFArray, [], &result) == .success,
              let values = result as? [AnyObject], values.count == names.count else { return nil }
        self.values = values
    }

    func frame() -> CGRect? {
        var point = CGPoint.zero
        var size = CGSize.zero
        guard CFGetTypeID(values[0]) == AXValueGetTypeID(), CFGetTypeID(values[1]) == AXValueGetTypeID(),
              AXValueGetValue(values[0] as! AXValue, .cgPoint, &point),
              AXValueGetValue(values[1] as! AXValue, .cgSize, &size),
              size.height > 0, size.width > 0 else { return nil }
        return CGRect(origin: point, size: size)
    }

    func text(at index: Int) -> String? {
        for i in index..<(index + 3) {
            if let string = values[i] as? String, !string.isEmpty { return string }
        }
        return nil
    }
}

/// Keep every cross-process call off the AppKit thread.
actor WeTypeReader {
    private let app: AXUIElement

    init(pid: pid_t) {
        app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.025)
    }

    func read() -> Snapshot? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &result) == .success,
              let windows = result as? [AXUIElement] else { return nil }
        let names = ["AXPosition", "AXSize", "AXValue", "AXTitle", "AXDescription"]
        for window in windows.prefix(5) {
            guard let info = Attributes(window, names + ["AXHidden", "AXChildren", "AXMinimized"]),
                  info.values[5] as? Bool != true, info.values[7] as? Bool != true,
                  let frame = info.frame(), frame.height <= 240 else { continue }
            for value in info.values[2...4] {
                if let text = value as? String, let row = CandidateRow(text) {
                    return Snapshot(row: row, frame: frame)
                }
            }
            guard let children = info.values[6] as? [AXUIElement] else { continue }
            var labels = [AXLabel]()
            var nodes = Array(children.prefix(36))
            var i = 0
            while i < nodes.count {
                let node = nodes[i]
                i += 1
                guard let item = Attributes(node, names + ["AXRole", "AXChildren"]) else { continue }
                if item.values[5] as? String == "AXStaticText", let text = item.text(at: 2) {
                    if let row = CandidateRow(text), row.words.count > 1 {
                        return Snapshot(row: row, frame: frame)
                    }
                    if let bounds = item.frame() {
                        labels.append(AXLabel(text: text, frame: bounds))
                    }
                } else if let nested = item.values[6] as? [AXUIElement] {
                    nodes.append(contentsOf: nested.prefix(36 - nodes.count))
                }
            }
            if let row = CandidateRow(labels: labels) ?? CandidateRow(labels.map(\.text).joined(separator: " ")) {
                return Snapshot(row: row, frame: frame)
            }
        }
        return nil
    }
}
