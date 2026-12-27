import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings()
    private lazy var interceptor = ClickInterceptor(settings: settings)
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var timer: Timer?

    func applicationDidFinishLaunching(_ note: Notification) {
        // Never let a frozen app hold up the mouse for long.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.2)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        sync()
        // Follows the permission: starts once granted, and lets go of the mouse if it is revoked.
        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.sync() }
        t.tolerance = 1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func sync() {
        if AXIsProcessTrusted() && settings.enabled { _ = interceptor.start() } else { interceptor.stop() }
        let name = interceptor.isRunning ? "xmark.circle.fill" : "xmark.circle"
        if item.button?.image?.name() != name {
            let image = NSImage(systemSymbolName: name, accessibilityDescription: "RealQuit")
            image?.setName(name)
            item.button?.image = image
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !AXIsProcessTrusted() {
            add(menu, "Grant Accessibility Access…", #selector(openAccessibility))
            menu.addItem(.separator())
        }
        add(menu, "Enabled", #selector(toggleEnabled), on: settings.enabled)
        add(menu, "Quit Even If Other Windows Are Open", #selector(toggleOthers), on: settings.quitWithOtherWindows)
        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier,
           !alwaysExcluded.contains(id), app.processIdentifier != getpid() {
            add(menu, "Never Quit \(app.localizedName ?? id)", #selector(toggleExcluded(_:)),
                on: settings.excluded.contains(id), object: id)
        }
        menu.addItem(.separator())
        add(menu, "Launch at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add(menu, "Quit RealQuit", #selector(quitSelf))
    }

    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, on: Bool = false, object: Any? = nil) {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        entry.state = on ? .on : .off
        entry.representedObject = object
        menu.addItem(entry)
    }

    @objc private func toggleEnabled() { settings.enabled.toggle(); sync() }
    @objc private func toggleOthers() { settings.quitWithOtherWindows.toggle() }
    @objc private func toggleExcluded(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        settings.excluded.formSymmetricDifference([id])
    }
    @objc private func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            log.error("login item: \(error.localizedDescription, privacy: .public)")
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }
    @objc private func quitSelf() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
