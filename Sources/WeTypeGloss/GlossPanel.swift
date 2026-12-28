import AppKit
import QuartzCore

enum Placement {
    static func cocoaFrame(_ frame: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: frame.minX, y: primaryHeight - frame.maxY, width: frame.width, height: frame.height)
    }

    static func panel(near anchor: CGRect, width: CGFloat, in screen: CGRect) -> CGRect {
        let height: CGFloat = 32
        let width = min(width, screen.width)
        let x = max(screen.minX, min(anchor.minX, screen.maxX - width))
        let below = anchor.minY - height - 4
        let y = below >= screen.minY ? below : anchor.maxY + 4
        return CGRect(x: x.rounded(), y: max(screen.minY, min(y, screen.maxY - height)).rounded(),
                      width: width, height: height)
    }
}

@MainActor
final class GlossPanel {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
    private let strip = GlossStrip()
    private(set) var submissions = 0
    var visible: Bool { panel.isVisible }

    init() {
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.animationBehavior = .none
        panel.contentView = strip
    }

    func hide() {
        if panel.isVisible { panel.orderOut(nil) }
        strip.items.removeAll(keepingCapacity: true)
    }

    func show(_ line: GlossLine, at frame: CGRect) {
        let screens = NSScreen.screens
        guard let primary = screens.first else { return hide() }
        let anchor = Placement.cocoaFrame(frame, primaryHeight: primary.frame.height)
        guard let screen = screens.first(where: { $0.frame.contains(anchor.origin) })
                ?? screens.first(where: { $0.frame.intersects(anchor) }) else { return hide() }
        let area = screen.visibleFrame
        let width = strip.layout(line.english, limit: area.width)
        guard width > 0 else { return hide() }
        let rect = Placement.panel(near: anchor, width: width, in: area)
        if panel.frame != rect { panel.setFrame(rect, display: false, animate: false) }
        strip.needsDisplay = true
        if !panel.isVisible { panel.orderFrontRegardless() }
        panel.displayIfNeeded()
        CATransaction.flush()
        submissions += 1
    }
}

private final class GlossStrip: NSView {
    struct Item {
        let number: String
        let text: NSString
        let width: CGFloat
        let first: Bool
    }
    var items = [Item]()
    private let normal = NSFont.systemFont(ofSize: 14, weight: .regular)
    private let bold = NSFont.systemFont(ofSize: 14, weight: .semibold)
    private let digit = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
    private let style: NSParagraphStyle = {
        let p = NSMutableParagraphStyle()
        p.lineBreakMode = .byTruncatingTail
        return p
    }()

    func layout(_ values: [String?], limit: CGFloat) -> CGFloat {
        items.removeAll(keepingCapacity: true)
        let n = values.compactMap { $0 }.count
        guard n > 0 else { return 0 }
        let cap = floor((limit - 6) / CGFloat(n)) - 34
        var width: CGFloat = 6
        for (i, value) in values.enumerated() {
            guard let value else { continue }
            let text = value as NSString
            let size = ceil(text.size(withAttributes: [.font: i == 0 ? bold : normal]).width)
            let w = min(cap, min(size, i == 0 ? 220 : 148))
            items.append(Item(number: String(i + 1), text: text, width: w, first: i == 0))
            width += w + 34
        }
        return width
    }

    override func draw(_ dirtyRect: NSRect) {
        let box = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 9, yRadius: 9)
        NSColor.windowBackgroundColor.setFill()
        box.fill()
        NSColor.separatorColor.setStroke()
        box.lineWidth = 1
        box.stroke()
        var x: CGFloat = 12
        for item in items {
            let color = item.first ? NSColor.systemBlue : .secondaryLabelColor
            (item.number as NSString).draw(at: NSPoint(x: x, y: 9),
                                          withAttributes: [.font: digit, .foregroundColor: color])
            item.text.draw(in: NSRect(x: x + 13, y: 7, width: item.width + 1, height: 18),
                           withAttributes: [.font: item.first ? bold : normal,
                                            .foregroundColor: NSColor.labelColor, .paragraphStyle: style])
            x += item.width + 34
        }
    }
}
