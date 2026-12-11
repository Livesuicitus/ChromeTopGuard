import AppKit
import ApplicationServices

enum ChromeWindow {
    static let bundleID = "com.google.Chrome"

    private static func attribute(_ key: String, of element: AXUIElement) -> CFTypeRef? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &result) == .success
        else { return nil }
        return result
    }

    static func fullScreenFrame(pid: pid_t) -> CGRect? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.06)
        guard let rawWindow = attribute(kAXFocusedWindowAttribute, of: app),
              CFGetTypeID(rawWindow) == AXUIElementGetTypeID() else { return nil }
        let window = rawWindow as! AXUIElement
        AXUIElementSetMessagingTimeout(window, 0.06)
        guard (attribute("AXFullScreen", of: window) as? Bool) == true,
              let origin = attribute(kAXPositionAttribute, of: window),
              let size = attribute(kAXSizeAttribute, of: window),
              CFGetTypeID(origin) == AXValueGetTypeID(),
              CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(origin as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
        return CGRect(origin: point, size: extent)
    }

    static func zone(for frame: CGRect) -> EdgeZone? {
        let screens = NSScreen.screens.compactMap { screen -> (NSScreen, CGRect)? in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
                    as? NSNumber else { return nil }
            return (screen, CGDisplayBounds(number.uint32Value))
        }
        let center = CGPoint(x: frame.midX, y: frame.midY)
        guard let (screen, bounds) = screens.first(where: { $0.1.contains(center) }) else { return nil }
        let alwaysVisible = CFPreferencesCopyAppValue("AppleMenuBarVisibleInFullscreen" as CFString,
                                                       bundleID as CFString) as? Bool
            ?? UserDefaults.standard.bool(forKey: "AppleMenuBarVisibleInFullscreen")
        let topInset = screen.frame.maxY - screen.visibleFrame.maxY
        let minimum = alwaysVisible ? NSStatusBar.system.thickness : 0
        let height = max(screen.safeAreaInsets.top, topInset, minimum)
        return EdgeZone(bundleID: bundleID, fullScreen: true, frame: frame, displays: [bounds],
                        menuHeight: height)
    }
}
