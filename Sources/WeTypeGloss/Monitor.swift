import AppKit
import Carbon

@MainActor
final class Monitor {
    static let bundleID = "com.tencent.inputmethod.wetype"
    static var isPinyin: Bool {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let id = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return false }
        return Unmanaged<CFString>.fromOpaque(id).takeUnretainedValue() as String == "com.tencent.inputmethod.wetype.pinyin"
    }

    let presenter: Presenter
    private var reader: WeTypeReader?
    private var observer: AXObserver?
    private var events: Any?
    private var nextSample: Task<Void, Never>?
    private var reading = false
    private var burstEnd = 0.0
    private var requestTime = 0.0
    private var epoch = 0
    private(set) var reads = 0
    private(set) var measures = [Measurement]()
    var measuring = false
    var expectedFirst: String?
    private(set) var matchedAt = 0.0
    private(set) var submittedAt = 0.0
    struct Measurement {
        let afterEvent: Double
        let read: Double
        let submit: Double
    }

    init(presenter: Presenter) {
        self.presenter = presenter
    }

    func start(pid: pid_t) {
        stop()
        reader = WeTypeReader(pid: pid)
        // Wake on activity only. Never examine the key or the foreground document.
        events = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) {
            [weak self] _ in
            MainActor.assumeIsolated { self?.wake() }
        }
        var token: AXObserver?
        let error = AXObserverCreate(pid, { _, _, _, context in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<Monitor>.fromOpaque(context).takeUnretainedValue().wake()
            }
        }, &token)
        if error == .success, let token {
            observer = token
            let app = AXUIElementCreateApplication(pid)
            for event in ["AXWindowCreated", "AXUIElementDestroyed", "AXValueChanged", "AXMoved", "AXLayoutChanged"] {
                AXObserverAddNotification(token, app, event as CFString, Unmanaged.passUnretained(self).toOpaque())
            }
            CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(token), .commonModes)
        }
        wake()
    }

    func stop() {
        if let events { NSEvent.removeMonitor(events) }
        events = nil
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        observer = nil
        reader = nil
        invalidate()
    }

    func invalidate() {
        epoch += 1
        nextSample?.cancel()
        presenter.update(nil)
        reading = false
    }

    func wake() {
        guard reader != nil else { return }
        requestTime = ProcessInfo.processInfo.systemUptime
        burstEnd = requestTime + 0.105
        if !reading { schedule(after: 0) }
    }

    private func schedule(after delay: Int) {
        nextSample?.cancel()
        let ticket = epoch
        nextSample = Task { [weak self] in
            if delay > 0 { try? await Task.sleep(for: .milliseconds(delay)) }
            guard let self, !Task.isCancelled, let reader, ticket == epoch else { return }
            reading = true
            let start = ProcessInfo.processInfo.systemUptime
            let event = requestTime
            let sample = await reader.read()
            guard ticket == epoch else { return }
            reading = false
            let obtained = ProcessInfo.processInfo.systemUptime
            reads += 1
            let changed = sample?.row != presenter.snapshot?.row
            presenter.update(sample)
            let end = ProcessInfo.processInfo.systemUptime
            if let expectedFirst, changed, sample?.row.words.first == expectedFirst, presenter.panel.visible {
                matchedAt = obtained
                submittedAt = end
                self.expectedFirst = nil
            }
            if measuring, changed, sample != nil, presenter.panel.visible {
                measures.append(.init(afterEvent: (obtained - event) * 1000, read: (obtained - start) * 1000,
                                      submit: (end - obtained) * 1000))
            }
            if end < burstEnd {
                schedule(after: 4)
            } else if sample != nil {
                schedule(after: 90)
            }
        }
    }
}
