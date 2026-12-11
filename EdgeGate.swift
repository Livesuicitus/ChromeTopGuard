import CoreGraphics
import Foundation

/// All positions use Quartz global points, with Y increasing downwards.
struct EdgeZone: Equatable {
    let display: CGRect
    let left: CGFloat
    let right: CGFloat
    let line: CGFloat

    init?(bundleID: String?, fullScreen: Bool, frame: CGRect, displays: [CGRect],
          menuHeight: CGFloat) {
        guard bundleID == "com.google.Chrome", fullScreen, !frame.isEmpty,
              let screen = displays.first(where: {
                  $0.contains(CGPoint(x: frame.midX, y: frame.midY))
              }) else { return nil }
        let visibleWindow = screen.intersection(frame)
        guard visibleWindow.height > 80 else { return nil }
        display = screen
        left = visibleWindow.minX
        right = visibleWindow.maxX
        // In full screen Chrome puts the toolbar in a separate window. The AX
        // window begins at the web content, well below the actual trigger.
        line = screen.minY + max(0, menuHeight) + 4
    }

    func contains(_ point: CGPoint) -> Bool {
        display.contains(point) && point.x >= left && point.x < right
    }
}

struct EdgeGate {
    enum Action: Equatable {
        case pass
        case pin(CGPoint)
        case reveal(CGPoint)
    }

    private(set) var zone: EdgeZone?
    private(set) var deadline: TimeInterval?
    private var released = false

    mutating func setZone(_ newZone: EdgeZone?) {
        guard zone != newZone else { return }
        zone = newZone
        reset()
    }

    mutating func reset() {
        deadline = nil
        released = false
    }

    mutating func process(_ point: CGPoint, control: Bool, now: TimeInterval,
                          isMotion: Bool = true) -> Action {
        guard let zone, zone.contains(point), point.y <= zone.line + 1 else {
            reset()
            return .pass
        }
        if released { return .pass }
        if deadline == nil {
            // Only an actual crossing starts the countdown. A timer tick
            // or movement in the adjacent row must not move the pointer.
            guard isMotion, point.y < zone.line else { return .pass }
            if control {
                released = true
                return .pass
            }
            deadline = now + 1
        }
        if control || (deadline.map { now >= $0 } ?? false) {
            released = true
            deadline = nil
            return .reveal(CGPoint(x: point.x, y: zone.display.minY))
        }
        if isMotion && point.y < zone.line {
            return .pin(CGPoint(x: point.x, y: zone.line))
        }
        return .pass
    }
}

/// Only poll during a pending dwell, including while the mouse is stationary.
/// Control is read as a modifier bit, without subscribing to keystrokes.
final class EdgeMonitor {
    private(set) var gate = EdgeGate()
    private var timer: Timer?
    private let snapshot: () -> (point: CGPoint, control: Bool)?
    private let release: (CGPoint, Bool) -> Void

    init(snapshot: @escaping () -> (point: CGPoint, control: Bool)?,
         release: @escaping (CGPoint, Bool) -> Void) {
        self.snapshot = snapshot
        self.release = release
    }

    func setZone(_ zone: EdgeZone?) {
        guard zone != gate.zone else { return }
        cancel()
        gate.setZone(zone)
    }

    func cancel() {
        gate.reset()
        stopPolling()
    }

    func motion(_ point: CGPoint, control: Bool) -> EdgeGate.Action {
        let action = gate.process(point, control: control, now: ProcessInfo.processInfo.systemUptime)
        if gate.deadline == nil {
            stopPolling()
        } else if timer == nil {
            let tick = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
                self?.checkDwell()
            }
            timer = tick
            RunLoop.main.add(tick, forMode: .common)
        }
        return action
    }

    private func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    private func checkDwell() {
        guard gate.deadline != nil, let sample = snapshot() else {
            cancel()
            return
        }
        let action = gate.process(sample.point, control: sample.control,
                                  now: ProcessInfo.processInfo.systemUptime, isMotion: false)
        if gate.deadline == nil { stopPolling() }
        if case .reveal(let point) = action { release(point, sample.control) }
    }
}
