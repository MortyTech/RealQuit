import AppKit
import os

let log = Logger(subsystem: "local.realquit", category: "clicks")

/// Watches left clicks and turns a click on a red close button into a normal Quit request.
final class ClickInterceptor {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var pending: CloseTarget?
    private let settings: Settings

    init(settings: Settings) { self.settings = settings }

    var isRunning: Bool { tap != nil }

    func start() -> Bool {
        guard tap == nil else { return true }
        let mask = [CGEventType.leftMouseDown, .leftMouseUp, .leftMouseDragged]
            .reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let callback: CGEventTapCallBack = { _, type, event, info in
            guard let info else { return Unmanaged.passUnretained(event) }
            let me = Unmanaged<ClickInterceptor>.fromOpaque(info).takeUnretainedValue()
            return me.handle(type, event) ? nil : Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: mask, callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            log.error("could not create event tap")
            return false
        }
        tap = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        log.info("started")
        return true
    }

    func stop() {
        guard let port = tap else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        CFMachPortInvalidate(port)
        tap = nil; source = nil; pending = nil
        log.info("stopped")
    }

    /// Returns true when the event should be swallowed.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            pending = nil
            if AXIsProcessTrusted(), let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        case .leftMouseDown:
            pending = nil
            guard settings.enabled, let target = closeTarget(at: event.location) else { return false }
            let action = decide(CloseContext(
                enabled: settings.enabled,
                bundleID: target.app.bundleIdentifier,
                isRegularApp: target.app.activationPolicy == .regular,
                isStandardWindow: target.isStandardWindow,
                hasModifier: !event.flags.isDisjoint(with: [.maskCommand, .maskAlternate, .maskControl, .maskShift]),
                otherWindowCount: target.otherWindowCount,
                quitWithOtherWindows: settings.quitWithOtherWindows,
                excluded: settings.excluded))
            log.info("\(target.app.bundleIdentifier ?? "?", privacy: .public) others=\(target.otherWindowCount) quit=\(action == .quit)")
            guard action == .quit else { return false }
            pending = target
            return true
        case .leftMouseDragged:
            return pending != nil
        case .leftMouseUp:
            guard let target = pending else { return false }
            pending = nil
            // Releasing outside the button cancels, like a normal button.
            if target.buttonFrame.insetBy(dx: -2, dy: -2).contains(event.location) {
                DispatchQueue.main.async { Self.quit(target.app) }
            }
            return true
        default:
            return false
        }
    }

    private static func quit(_ app: NSRunningApplication) {
        app.activate() // so a "save changes?" dialog is visible
        if !app.terminate() {
            log.error("quit request failed for \(app.bundleIdentifier ?? "?", privacy: .public)")
            NSSound.beep()
        }
    }
}
