import AppKit
import Carbon

@main
@MainActor
struct WeTypeGloss {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let start = ProcessInfo.processInfo.systemUptime
        let glossary = try Glossary()
        let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
        let delegate = AppDelegate(glossary: glossary, loadMS: elapsed)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let monitor: Monitor
    let loadMS: Double
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let state = NSMenuItem()
    private let permission = NSMenuItem()
    private let toggle = NSMenuItem()
    private var paused = false
    private var permissionCheck: Task<Void, Never>?
    private var enabledPID: pid_t?

    init(glossary: Glossary, loadMS: Double) {
        monitor = Monitor(presenter: Presenter(glossary: glossary))
        self.loadMS = loadMS
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if args.contains("--bench") || args.contains("--translate-test") || args.contains("--check") {
            Task { await Diagnostics.run(monitor, loadMS: loadMS) }
            return
        }

        status.button?.title = "译"
        status.button?.toolTip = "WeTypeGloss · 微信输入法英文提示"
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(withTitle: "WeTypeGloss", action: nil, keyEquivalent: "")
        menu.addItem(state)
        permission.title = "开启辅助功能权限…"
        permission.action = #selector(authorize)
        permission.target = self
        menu.addItem(permission)
        menu.addItem(.separator())
        toggle.target = self
        toggle.action = #selector(togglePause)
        menu.addItem(toggle)
        let model = menu.addItem(withTitle: "用本机翻译补充生词", action: #selector(toggleModel), keyEquivalent: "")
        model.target = self
        model.state = .on
        menu.addItem(.separator())
        menu.addItem(withTitle: "测试微信候选延迟…", action: #selector(testIME), keyEquivalent: "").target = self
        menu.addItem(withTitle: "退出 WeTypeGloss", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        status.menu = menu

        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(refresh), name: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.didWakeNotification, NSWorkspace.didActivateApplicationNotification] {
            workspace.addObserver(self, selector: #selector(workspaceChanged(_:)), name: name, object: nil)
        }
        refresh()
        if args.contains("--ime-test") {
            Task {
                let result = await LiveProbe.run(monitor, repetitions: AXIsProcessTrusted() ? 10 : 1)
                print(result)
                NSApp.terminate(nil)
            }
        }
        if let index = args.firstIndex(of: "--measure"), index + 1 < args.count,
           let duration = Int(args[index + 1]), duration > 0 {
            monitor.measuring = true
            Task {
                try? await Task.sleep(for: .seconds(duration))
                Diagnostics.report(monitor)
                NSApp.terminate(nil)
            }
        }
    }

    func menuWillOpen(_ menu: NSMenu) { refresh() }

    @objc private func workspaceChanged(_ note: Notification) {
        if note.name == NSWorkspace.didActivateApplicationNotification {
            monitor.invalidate()
        }
        refresh()
    }

    @objc private func refresh() {
        let trusted = AXIsProcessTrusted()
        let ime = NSRunningApplication.runningApplications(withBundleIdentifier: Monitor.bundleID).first
        let pinyin = Monitor.isPinyin
        let pid = !paused && trusted && pinyin ? ime?.processIdentifier : nil
        if pid != enabledPID {
            enabledPID = pid
            if let pid { monitor.start(pid: pid) }
            else { monitor.stop() }
        }
        permission.isHidden = trusted
        toggle.title = paused ? "继续显示" : "暂停显示"
        status.button?.appearsDisabled = paused
        if !trusted { state.title = "需要辅助功能权限" }
        else if paused { state.title = "已暂停" }
        else if pid == nil { state.title = "等待切换到微信拼音" }
        else { state.title = "正在跟随微信拼音" }
        status.button?.title = trusted ? "译" : "译!"
        if trusted { permissionCheck?.cancel() }
    }

    @objc private func authorize() {
        let key = "AXTrustedCheckOptionPrompt"
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        permissionCheck?.cancel()
        permissionCheck = Task {
            for _ in 0..<90 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                if AXIsProcessTrusted() { refresh(); return }
            }
        }
    }

    @objc private func testIME() {
        if !AXIsProcessTrusted() { authorize(); return }
        let alert = NSAlert()
        alert.messageText = "微信候选延迟测试"
        alert.informativeText = "请切到微信拼音，保持测试窗口在前台。约 20 秒内会自动试打 30 次，按 Esc 清除候选，不上屏。结果不含屏幕刷新时间。"
        alert.addButton(withTitle: "开始测试")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Task {
            let summary = await LiveProbe.run(monitor, repetitions: 10)
            let result = NSAlert()
            result.messageText = "微信候选测试结果"
            result.informativeText = summary
            result.runModal()
        }
    }

    @objc private func togglePause() {
        paused.toggle()
        refresh()
    }

    @objc private func toggleModel(_ sender: NSMenuItem) {
        monitor.presenter.useModel.toggle()
        sender.state = monitor.presenter.useModel ? .on : .off
        let current = monitor.presenter.snapshot
        monitor.presenter.update(nil)
        monitor.presenter.update(current)
    }
}
