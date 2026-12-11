import CoreGraphics
import Foundation

@main
enum GuardTests {
    static var count = 0
    static let primary = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    static let upper = CGRect(x: 0, y: -900, width: 1440, height: 900)
    static let left = CGRect(x: -1440, y: 0, width: 1440, height: 900)
    static let edge = CGPoint(x: 730, y: 0)
    static let inside = CGPoint(x: 730, y: 160)
    static let pinned = CGPoint(x: 730, y: 34)

    static func zone(_ frame: CGRect = primary, app: String? = "com.google.Chrome",
                     fullscreen: Bool = true, menu: CGFloat = 30) -> EdgeZone? {
        EdgeZone(bundleID: app, fullScreen: fullscreen, frame: frame,
                 displays: [primary, upper, left], menuHeight: menu)
    }

    static func check(_ value: Bool, _ label: String) {
        guard value else { fatalError("FAILED: " + label) }
        count += 1
        print("PASS", label)
    }

    static func main() {
        check(zone(app: "com.apple.Safari") == nil, "other foreground app")
        check(zone(app: "com.google.Chrome.helper") == nil, "exact bundle match")
        check(zone(fullscreen: false) == nil, "Fill and ordinary windows")
        check(zone(.zero) == nil, "unavailable window")
        check(zone(menu: 0)?.line == 4, "auto-hidden menu")
        check(zone()?.line == 34, "persistent menu")
        check(zone(CGRect(x: 0, y: 38, width: 1920, height: 1042), menu: 38)?.line == 42,
              "actual window top below camera cutout")
        let mac = EdgeZone(bundleID: "com.google.Chrome", fullScreen: true,
                           frame: CGRect(x: 0, y: 114, width: 1728, height: 1003),
                           displays: [CGRect(x: 0, y: 0, width: 1728, height: 1117)], menuHeight: 33)
        check(mac?.line == 37, "Chrome toolbar is a separate window on this Mac")
        var macGuard = EdgeGate()
        macGuard.setZone(mac)
        check(macGuard.process(CGPoint(x: 659, y: 46), control: false, now: 0) == .pass,
              "address bar below the trigger is usable")
        check(macGuard.process(CGPoint(x: 659, y: 33), control: false, now: 1) ==
              .pin(CGPoint(x: 659, y: 37)), "actual title bar trigger is blocked")
        var gate = EdgeGate()
        check(gate.process(edge, control: false, now: 0) == .pass, "inactive")
        gate.setZone(zone())
        check(gate.process(inside, control: false, now: 0) == .pass, "normal toolbar motion")
        check(gate.process(edge, control: false, now: 0) == .pin(pinned), "quick approach")
        check(gate.process(inside, control: false, now: 0.8) == .pass && gate.deadline == nil,
              "leave early cancels")
        check(gate.process(edge, control: true, now: 1) == .pass && gate.deadline == nil,
              "Control held on entry")
        check(gate.process(edge, control: false, now: 1.1) == .pass, "Control up while using menu")
        _ = gate.process(inside, control: false, now: 1.2)
        check(gate.process(edge, control: false, now: 2) == .pin(pinned), "new visit re-arms")
        check(gate.process(pinned, control: true, now: 2.1, isMotion: false) == .reveal(edge),
              "Control while stationary")
        gate.reset()
        _ = gate.process(edge, control: false, now: 3)
        let shifted = CGPoint(x: 995, y: 0)
        check(gate.process(shifted, control: false, now: 3.5) == .pin(CGPoint(x: 995, y: 34))
              && gate.deadline == 4, "lateral motion preserves X and deadline")
        check(gate.process(pinned, control: false, now: 3.999, isMotion: false) == .pass,
              "no early reveal at 999 ms")
        check(gate.process(pinned, control: false, now: 4, isMotion: false) == .reveal(edge),
              "exact 1 s deadline")
        check(gate.process(edge, control: false, now: 4.2) == .pass, "own release event is not blocked")
        gate.reset()
        _ = gate.process(edge, control: false, now: 5)
        gate.setZone(nil)
        check(gate.deadline == nil && gate.process(edge, control: false, now: 6) == .pass,
              "exit fullscreen mid-wait")
        gate.setZone(zone(upper, menu: 0))
        check(gate.process(edge, control: false, now: 7) == .pass, "separate monitor below")
        let top = CGPoint(x: 10, y: -900)
        check(gate.process(top, control: false, now: 8) == .pin(CGPoint(x: 10, y: -896)),
              "negative Y display")
        gate.setZone(zone(left))
        check(gate.deadline == nil && gate.process(CGPoint(x: -72, y: 1), control: false, now: 9)
              == .pin(CGPoint(x: -72, y: 34)), "switch display with negative X")
        gate.setZone(zone(CGRect(x: 0, y: 30, width: 960, height: 1050)))
        check(gate.process(CGPoint(x: 960, y: 0), control: false, now: 10) == .pass,
              "other half of split screen")
        testClock()
        print("Passed", count, "checks")
    }

    static func testClock() {
        var cursor = pinned
        var holdingControl = false
        var results: [(CGPoint, Bool, TimeInterval)] = []
        let monitor = EdgeMonitor(snapshot: { (cursor, holdingControl) }, release: { point, control in
            results.append((point, control, ProcessInfo.processInfo.systemUptime))
        })
        func run(_ seconds: TimeInterval) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }
        monitor.setZone(zone())
        let start = ProcessInfo.processInfo.systemUptime
        _ = monitor.motion(edge, control: false)
        run(0.92)
        check(results.isEmpty, "live timer holds before 1 s")
        run(0.3)
        check(results.count == 1 && results[0].0 == edge && !results[0].1, "stationary one-shot release")
        let elapsed = results[0].2 - start
        print(String(format: "Measured dwell: %.3f s", elapsed))
        check(elapsed >= 1 && elapsed < 1.2, "measured 1 s dwell")
        monitor.cancel()
        _ = monitor.motion(edge, control: false)
        run(0.1)
        holdingControl = true
        run(0.08)
        check(results.count == 2 && results[1].1, "Control while timer active")
        holdingControl = false
        monitor.cancel()
        _ = monitor.motion(edge, control: false)
        cursor = inside
        run(0.08)
        check(monitor.gate.deadline == nil, "stationary cancellation after pointer leaves")
        cursor = pinned
        _ = monitor.motion(edge, control: false)
        monitor.setZone(nil)
        run(1.1)
        check(results.count == 2, "no late callback after switching apps")
    }
}
