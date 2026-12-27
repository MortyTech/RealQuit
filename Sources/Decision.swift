import Foundation

/// Everything the close-button policy depends on, captured as plain values so it can be tested.
struct CloseContext {
    var enabled: Bool
    var bundleID: String?
    var isRegularApp: Bool
    var isStandardWindow: Bool
    var hasModifier: Bool
    var otherWindowCount: Int
    var quitWithOtherWindows: Bool
    var excluded: Set<String>
}

enum CloseAction: Equatable {
    case quit
    case passThrough
}

/// Apps that must never be quit from their close button.
let alwaysExcluded: Set<String> = ["com.apple.finder"]

func decide(_ c: CloseContext) -> CloseAction {
    guard c.enabled, c.isRegularApp, c.isStandardWindow, !c.hasModifier else { return .passThrough }
    guard let id = c.bundleID, !alwaysExcluded.contains(id), !c.excluded.contains(id) else { return .passThrough }
    if c.otherWindowCount > 0 && !c.quitWithOtherWindows { return .passThrough }
    return .quit
}
