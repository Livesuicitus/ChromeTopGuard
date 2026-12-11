import Cocoa

final class PointerFilter {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var owner: NSRunningApplication?
    private var lastProbe = 0.0
    private(set) var lastAction = "等待首次触顶"
    private var movement: CGEventType = .mouseMoved
    private var button: CGMouseButton = .left
    var installed: Bool { tap != nil }
    var active: Bool { monitor.gate.zone != nil }

    private lazy var monitor = EdgeMonitor(snapshot: { [weak self] in
        guard let self, self.inScope, let event = CGEvent(source: nil) else { return nil }
        return (event.location, CGEventSource.flagsState(.combinedSessionState).contains(.maskControl))
    }, release: { [weak self] point, control in
        self?.revealStationaryPointer(point, control: control)
    })

    // Stop filtering if the app has gone away or a Chrome AX probe has stalled.
    private var inScope: Bool {
        owner?.isActive == true && ProcessInfo.processInfo.systemUptime - lastProbe < 0.6
    }

    func update(_ app: NSRunningApplication?, zone: EdgeZone?) {
        lastProbe = ProcessInfo.processInfo.systemUptime
        if owner?.processIdentifier != app?.processIdentifier { monitor.cancel() }
        owner = app
        monitor.setZone(zone)
        guard let tap else { return }
        let shouldEnable = app != nil && zone != nil
        if CGEvent.tapIsEnabled(tap: tap) != shouldEnable {
            CGEvent.tapEnable(tap: tap, enable: shouldEnable)
        }
    }

    func install() -> Bool {
        if installed { return true }
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged,
                                    .otherMouseDragged, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        let callback: CGEventTapCallBack = { _, type, event, pointer in
            if let pointer {
                let filter = Unmanaged<PointerFilter>.fromOpaque(pointer).takeUnretainedValue()
                filter.handle(type, event: event)
            }
            return Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        CGEvent.tapEnable(tap: port, enable: false)
        guard let runSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0) else {
            CFMachPortInvalidate(port)
            return false
        }
        tap = port
        source = runSource
        CFRunLoopAddSource(CFRunLoopGetMain(), runSource, .commonModes)
        return true
    }

    func stop() {
        update(nil, zone: nil)
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
    }

    private func handle(_ type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            monitor.cancel()
            if let tap, inScope, active { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        guard inScope, active else {
            monitor.cancel()
            return
        }
        if type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown {
            if monitor.gate.deadline != nil { monitor.cancel() }
            return
        }
        movement = type
        button = CGMouseButton(rawValue: UInt32(clamping: event.getIntegerValueField(.mouseEventButtonNumber))) ?? .left
        let control = event.flags.contains(.maskControl)
        let point = event.location
        let action = monitor.motion(point, control: control)
        switch action {
        case .pass:
            if control, let zone = monitor.gate.zone, zone.contains(point), point.y < zone.line {
                lastAction = "已按 Control 放行"
            }
        case .pin(let target):
            event.location = target
            event.setIntegerValueField(.mouseEventDeltaY, value: 0)
            CGWarpMouseCursorPosition(target)
            lastAction = "已拦截触顶"
        case .reveal(let target):
            event.location = target
            CGWarpMouseCursorPosition(target)
            lastAction = control ? "已按 Control 放行" : "已停留 1 秒，放行"
        }
    }

    private func revealStationaryPointer(_ target: CGPoint, control: Bool) {
        guard inScope, let owner,
              let frame = ChromeWindow.fullScreenFrame(pid: owner.processIdentifier),
              ChromeWindow.zone(for: frame) == monitor.gate.zone,
              let current = CGEvent(source: nil)?.location,
              let zone = monitor.gate.zone, zone.contains(current), current.y <= zone.line + 1,
              owner.isActive else {
            monitor.cancel()
            return
        }
        // A warp alone creates no mouse-moved event, so AppKit may miss it.
        let destination = CGPoint(x: current.x, y: target.y)
        let source = CGEventSource(stateID: .combinedSessionState)
        source?.localEventsSuppressionInterval = 0
        let dragging = movement != .mouseMoved &&
            CGEventSource.buttonState(.combinedSessionState, button: button)
        guard let move = CGEvent(mouseEventSource: source, mouseType: dragging ? movement : .mouseMoved,
                                 mouseCursorPosition: destination, mouseButton: button) else {
            monitor.cancel()
            return
        }
        move.flags = CGEventSource.flagsState(.combinedSessionState)
        CGWarpMouseCursorPosition(destination)
        move.post(tap: .cgSessionEventTap)
        lastAction = control ? "已按 Control 放行" : "已停留 1 秒，放行"
    }
}
