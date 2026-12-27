import Foundation

let base = CloseContext(enabled: true, bundleID: "org.mozilla.firefox", isRegularApp: true, isStandardWindow: true,
                        hasModifier: false, otherWindowCount: 0, quitWithOtherWindows: false, excluded: [])
var failures = 0
func check(_ name: String, _ expected: CloseAction, _ change: (inout CloseContext) -> Void) {
    var c = base; change(&c)
    let ok = decide(c) == expected
    print(ok ? "ok  " : "FAIL", name)
    if !ok { failures += 1 }
}
check("last window quits", .quit) { _ in }
check("other window open closes only", .passThrough) { $0.otherWindowCount = 1 }
check("other window open, option on, quits", .quit) { $0.otherWindowCount = 1; $0.quitWithOtherWindows = true }
check("disabled", .passThrough) { $0.enabled = false }
check("modifier held", .passThrough) { $0.hasModifier = true }
check("dialog", .passThrough) { $0.isStandardWindow = false }
check("background app", .passThrough) { $0.isRegularApp = false }
check("excluded app", .passThrough) { $0.excluded = ["org.mozilla.firefox"] }
check("Finder", .passThrough) { $0.bundleID = "com.apple.finder"; $0.quitWithOtherWindows = true }
check("unknown bundle", .passThrough) { $0.bundleID = nil }
exit(failures == 0 ? 0 : 1)
