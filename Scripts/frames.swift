// Optional external test. Run with swift Scripts/frames.swift.
// Only retain timing and pixel fingerprints of the two first slots in the test window.
import Cocoa
import ScreenCaptureKit
import CoreMedia

final class FrameProbe: NSObject, SCStreamOutput {
    struct Sample {
        let time: Double
        let chinese: Int
        let english: Int
    }
    var samples = [Sample]()
    var intervals = [Double]()
    var rows = 0
    var timebase = mach_timebase_info_data_t()

    func finishRow() {
        defer { samples.removeAll(keepingCapacity: true) }
        guard let final = samples.last, samples.count > 1 else { return }
        rows += 1
        guard let previousChinese = samples.lastIndex(where: { $0.chinese != final.chinese }),
              let previousEnglish = samples.lastIndex(where: { $0.english != final.english }) else {
            print("row", rows, "missing a visible transition")
            return
        }
        let chinese = samples[previousChinese + 1].time
        let english = samples[previousEnglish + 1].time
        let delta = english - chinese
        print(String(format: "row %d delta %.2f ms", rows, delta))
        intervals.append(delta)
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard let image = buffer.imageBuffer,
              let meta = (CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]])?.first,
              let stamp = meta[.displayTime] as? UInt64,
              let status = meta[.status] as? Int, status == SCFrameStatus.complete.rawValue else { return }
        CVPixelBufferLockBaseAddress(image, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(image, .readOnly) }
        let stride = CVPixelBufferGetBytesPerRow(image)
        guard let bytes = CVPixelBufferGetBaseAddress(image)?.assumingMemoryBound(to: UInt8.self),
              CVPixelBufferGetWidth(image) >= 96, CVPixelBufferGetHeight(image) >= 68 else { return }
        // The selected WeType candidate has a green background. Reject other themes/geometry.
        var green = 0
        for y in 4..<28 {
            for x in 4..<32 {
                let i = y * stride + 4 * x
                if Int(bytes[i + 1]) > Int(bytes[i + 2]) + 50 { green += 1 }
            }
        }
        guard green > 70 else { finishRow(); return }
        func fingerprint(x: Int, y: Int, width: Int) -> Int {
            var hash = Hasher()
            for row in y..<(y + 18) {
                hash.combine(bytes: UnsafeRawBufferPointer(start: bytes + row * stride + x * 4, count: width * 4))
            }
            return hash.finalize()
        }
        let time = Double(stamp) * Double(timebase.numer) / Double(timebase.denom) / 1e6
        samples.append(Sample(time: time, chinese: fingerprint(x: 20, y: 7, width: rows % 3 == 2 ? 62 : 30),
                              english: fingerprint(x: 25, y: 43, width: 30)))
    }
}

let app = Process()
let probe = FrameProbe()
mach_timebase_info(&probe.timebase)
let queue = DispatchQueue(label: "WeTypeGloss.frames")
Task { @MainActor in
    guard CGPreflightScreenCaptureAccess() else {
        print("Terminal screen recording unavailable. Skipping frame test.")
        exit(2)
    }
    app.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    do { try await runTest(); exit(0) } catch { print(error); exit(1) }
}

@MainActor
func runTest() async throws {
    let log = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: log) }
    app.arguments = ["-n", "-W", "--stdout", log.path, NSHomeDirectory() + "/Applications/WeTypeGloss.app", "--args", "--ime-test"]
    try app.run()
    try await Task.sleep(for: .milliseconds(500))
    let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
    print("Test windows", content.windows.filter { $0.owningApplication?.bundleIdentifier == "local.liumingliang.WeTypeGloss" }.map(\.frame))
    guard let window = content.windows.first(where: { $0.owningApplication?.bundleIdentifier == "local.liumingliang.WeTypeGloss" && $0.frame.width == 680 }),
          let display = content.displays.first(where: { $0.frame.contains(window.frame) }) else {
        print("Test window not detected")
        exit(2)
    }
    let apps = content.applications.filter {
        $0.bundleIdentifier == "com.tencent.inputmethod.wetype" || $0.processID == window.owningApplication?.processID
    }
    guard apps.count == 2 else { print("Missing WeType or WeTypeGloss"); exit(2) }
    let filter = SCContentFilter(display: display, including: apps, exceptingWindows: [])
    let config = SCStreamConfiguration()
    config.sourceRect = CGRect(x: window.frame.minX - display.frame.minX + 45, y: window.frame.minY - display.frame.minY + 103, width: 96, height: 68)
    config.width = 96
    config.height = 68
    config.pixelFormat = kCVPixelFormatType_32BGRA
    config.showsCursor = false
    config.minimumFrameInterval = CMTime(value: 1, timescale: 120)
    let stream = SCStream(filter: filter, configuration: config, delegate: nil)
    try stream.addStreamOutput(probe, type: .screen, sampleHandlerQueue: queue)
    try await stream.startCapture()
    while app.isRunning { try await Task.sleep(for: .milliseconds(100)) }
    try await stream.stopCapture()
    let report = try String(contentsOf: log, encoding: .utf8)
    print(report)
    let completed = report.contains("拼音组合 30/30")
    queue.sync {
        probe.finishRow()
        print("rows:", probe.rows, "paired transitions:", probe.intervals.count)
        let ordered = probe.intervals.sorted()
        // A target may already be visible before the last key. Keep screen timing independent.
        if completed, ordered.count == 30, probe.rows == 30 {
            print("estimated screen transition P95 (ms):", ordered[28])
            print("negative deltas:", ordered.filter { $0 < 0 }.count, "— verify visually before accepting")
        } else {
            print("Incomplete run. No screen P95.")
        }
    }
}

dispatchMain()
