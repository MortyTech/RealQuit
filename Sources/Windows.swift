import AppKit
import ApplicationServices

struct CloseTarget {
    let app: NSRunningApplication
    let buttonFrame: CGRect
    let isStandardWindow: Bool
    let otherWindowCount: Int
}

// MARK: - Accessibility helpers

private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

private func elementAttribute(_ element: AXUIElement, _ name: String) -> AXUIElement? {
    guard let v = attribute(element, name), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
    return (v as! AXUIElement)
}

private func frame(of element: AXUIElement) -> CGRect? {
    guard let p = attribute(element, kAXPositionAttribute), CFGetTypeID(p) == AXValueGetTypeID(),
          let s = attribute(element, kAXSizeAttribute), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
    var origin = CGPoint.zero, size = CGSize.zero
    guard AXValueGetValue(p as! AXValue, .cgPoint, &origin),
          AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
    return CGRect(origin: origin, size: size)
}

private func isStandard(_ window: AXUIElement) -> Bool {
    attribute(window, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole
}

// MARK: - Window server helpers

private struct ServerWindow {
    let id: CGWindowID
    let pid: pid_t
    let bounds: CGRect
}

private func serverWindows(_ options: CGWindowListOption) -> [ServerWindow] {
    let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
    return list.compactMap { info in
        guard info[kCGWindowLayer as String] as? Int == 0,
              (info[kCGWindowAlpha as String] as? Double ?? 0) > 0,
              let id = info[kCGWindowNumber as String] as? CGWindowID,
              let pid = info[kCGWindowOwnerPID as String] as? pid_t,
              let dict = info[kCGWindowBounds as String] as? NSDictionary,
              let bounds = CGRect(dictionaryRepresentation: dict) else { return nil }
        return ServerWindow(id: id, pid: pid, bounds: bounds)
    }
}

/// Accessibility only lists windows on the current desktop. There is no public API for the others,
/// so this looks up the window-server calls at runtime and returns nothing if they are missing.
private enum Spaces {
    typealias Connection = @convention(c) () -> Int32
    typealias Copy = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?

    private static func symbol<T>(_ name: String, _ type: T.Type) -> T? {
        guard let p = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil } // RTLD_DEFAULT
        return unsafeBitCast(p, to: type)
    }
    private static let connection = symbol("CGSMainConnectionID", Connection.self)
    private static let copy = symbol("CGSCopySpacesForWindows", Copy.self)

    static func containing(_ id: CGWindowID) -> Set<Int> {
        guard let connection, let copy,
              let ids = copy(connection(), 7, [id] as CFArray)?.takeRetainedValue() as? [Int] else { return [] }
        return Set(ids)
    }
}

private func windowsOnOtherSpaces(pid: pid_t, visible: [ServerWindow]) -> Int {
    let visibleIDs = Set(visible.map(\.id))
    let current = visible.reduce(into: Set<Int>()) { $0.formUnion(Spaces.containing($1.id)) }
    return serverWindows([.optionAll, .excludeDesktopElements]).filter { w in
        guard w.pid == pid, !visibleIDs.contains(w.id), w.bounds.width >= 100, w.bounds.height >= 100 else { return false }
        let spaces = Spaces.containing(w.id)
        return !spaces.isEmpty && spaces.isDisjoint(with: current)
    }.count
}

// MARK: - Lookup

/// Returns the close button under `point`, or nil whenever anything is uncertain (the click then behaves normally).
func closeTarget(at point: CGPoint) -> CloseTarget? {
    let visible = serverWindows([.optionOnScreenOnly, .excludeDesktopElements])
    // Cheap filter: ordinary clicks end here, without any calls into other apps.
    guard let top = visible.first(where: { $0.bounds.contains(point) }),
          point.y - top.bounds.minY < 80,
          top.pid != getpid(),
          let app = NSRunningApplication(processIdentifier: top.pid) else { return nil }

    // Make sure nothing else (a menu, another app's overlay) is covering the button.
    var hit: AXUIElement?
    var hitPID: pid_t = 0
    guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &hit) == .success,
          let hit, AXUIElementGetPid(hit, &hitPID) == .success, hitPID == top.pid else { return nil }
    let role = attribute(hit, kAXRoleAttribute) as? String
    if role == kAXMenuItemRole || role == kAXMenuRole { return nil }

    let windows = attribute(AXUIElementCreateApplication(top.pid), kAXWindowsAttribute) as? [AXUIElement] ?? []
    for window in windows {
        guard let windowFrame = frame(of: window),
              abs(windowFrame.minX - top.bounds.minX) < 2, abs(windowFrame.minY - top.bounds.minY) < 2,
              let button = elementAttribute(window, kAXCloseButtonAttribute),
              attribute(button, kAXEnabledAttribute) as? Bool != false,
              let buttonFrame = frame(of: button), buttonFrame.contains(point) else { continue }
        let here = windows.filter { !CFEqual($0, window) && isStandard($0) }.count
        let others = here > 0 ? here : windowsOnOtherSpaces(pid: top.pid, visible: visible)
        return CloseTarget(app: app, buttonFrame: buttonFrame, isStandardWindow: isStandard(window), otherWindowCount: others)
    }
    return nil
}
