import Foundation

final class Settings {
    private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        store.register(defaults: ["enabled": true, "quitWithOtherWindows": false])
    }
    var enabled: Bool {
        get { store.bool(forKey: "enabled") }
        set { store.set(newValue, forKey: "enabled") }
    }
    var quitWithOtherWindows: Bool {
        get { store.bool(forKey: "quitWithOtherWindows") }
        set { store.set(newValue, forKey: "quitWithOtherWindows") }
    }
    var excluded: Set<String> {
        get { Set(store.stringArray(forKey: "excluded") ?? []) }
        set { store.set(newValue.sorted(), forKey: "excluded") }
    }
}
