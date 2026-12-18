import AppKit

/// Applications où le double ⌘C n'ouvre pas le panneau (terminal, éditeur de code…).
enum ExcludedApps {
    static var bundleIDs: [String] {
        UserDefaults.standard.stringArray(forKey: Prefs.excludedApps) ?? []
    }

    static func contains(_ app: NSRunningApplication?) -> Bool {
        guard let id = app?.bundleIdentifier else { return false }
        return bundleIDs.contains(id)
    }

    static func add(_ bundleID: String) {
        var ids = bundleIDs
        guard !ids.contains(bundleID) else { return }
        ids.append(bundleID)
        UserDefaults.standard.set(ids, forKey: Prefs.excludedApps)
    }

    static func remove(_ bundleID: String) {
        UserDefaults.standard.set(bundleIDs.filter { $0 != bundleID }, forKey: Prefs.excludedApps)
    }
}
