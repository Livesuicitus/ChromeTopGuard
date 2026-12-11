import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let filter = PointerFilter()
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let stateItem = NSMenuItem()
    private let resultItem = NSMenuItem()
    private let permissionItem = NSMenuItem(title: "打开辅助功能设置…",
                                            action: #selector(showSettings), keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "暂停拦截", action: #selector(togglePause), keyEquivalent: "")
    private var paused = false
    private var clock: Timer?
    private var nextPermissionCheck = 0.0
    private let probes = DispatchQueue(label: "local.ChromeTopGuard.window")
    private var checking = false
    private var generation = 0
    private var currentState = ""

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(withTitle: "Chrome 顶栏防误触", action: nil, keyEquivalent: "")
        menu.addItem(stateItem)
        menu.addItem(resultItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "按住 Control 或在顶部停留 1 秒放行", action: nil, keyEquivalent: "")
        menu.addItem(permissionItem)
        menu.addItem(pauseItem)
        permissionItem.target = self
        pauseItem.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        status.menu = menu
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification,
                     NSWorkspace.activeSpaceDidChangeNotification,
                     NSWorkspace.didWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(contextChanged), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(contextChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = 0.025
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
        refresh()
        if !AXIsProcessTrusted() { askForAccessibility() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        clock?.invalidate()
        filter.stop()
    }

    private func askForAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    @objc private func showSettings() {
        askForAccessibility()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func togglePause() {
        paused.toggle()
        pauseItem.title = paused ? "恢复拦截" : "暂停拦截"
        contextChanged()
    }

    func menuWillOpen(_ menu: NSMenu) {
        resultItem.title = filter.lastAction
        resultItem.isHidden = !filter.installed
    }

    @objc private func contextChanged() {
        generation += 1
        filter.update(nil, zone: nil)
        refresh()
    }

    private func render(_ text: String, icon: String) {
        guard currentState != text else { return }
        currentState = text
        stateItem.title = text
        status.button?.toolTip = "Chrome 顶栏防误触 · " + text
        let image = NSImage(systemSymbolName: icon, accessibilityDescription: "Chrome 顶栏防误触")
        image?.isTemplate = true
        status.button?.image = image
        status.button?.title = image == nil ? "顶" : ""
        permissionItem.isHidden = filter.installed
        pauseItem.isHidden = !filter.installed
    }

    private func refresh() {
        let now = ProcessInfo.processInfo.systemUptime
        if now >= nextPermissionCheck {
            nextPermissionCheck = now + (filter.installed ? 3 : 1)
            guard AXIsProcessTrusted() else {
                if filter.installed { filter.stop() }
                render("等待辅助功能授权", icon: "exclamationmark.triangle")
                return
            }
            guard filter.install() else {
                render("鼠标拦截未启用，请检查辅助功能权限", icon: "exclamationmark.triangle")
                return
            }
        }
        guard filter.installed else { return }
        guard !paused else {
            render("已暂停", icon: "pause.circle")
            return
        }
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier == ChromeWindow.bundleID, app.isActive else {
            filter.update(nil, zone: nil)
            render("待机 · 仅在 Chrome 全屏时生效", icon: "arrow.up.to.line")
            return
        }
        guard !checking else { return }
        checking = true
        let pid = app.processIdentifier
        let token = generation
        // Keep interprocess AX requests off the mouse event callback.
        probes.async { [weak self] in
            let frame = ChromeWindow.fullScreenFrame(pid: pid)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.checking = false
                guard self.generation == token, app.isActive, self.filter.installed, !self.paused
                else { return }
                let zone = frame.flatMap { ChromeWindow.zone(for: $0) }
                self.filter.update(app, zone: zone)
                if self.filter.active {
                    self.render("已启用 · Chrome 全屏", icon: "arrow.up.to.line.circle.fill")
                } else {
                    self.render("待机 · 仅在 Chrome 全屏时生效", icon: "arrow.up.to.line")
                }
            }
        }
    }
}

// Check a copied release without opening another menu item or requesting access.
if CommandLine.arguments.dropFirst().first == "--version" {
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    print("ChromeTopGuard " + (version ?? "unknown"))
    exit(version == nil ? 1 : 0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
