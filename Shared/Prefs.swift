import Foundation

/// All settings, tokens and small state, backed by UserDefaults.
final class Prefs {
    static let shared = Prefs()

    /// App Group so the widget extension reads the same session and settings as the app.
    static let appGroup = "group.com.halfmoonlabs.kekaautoclock"
    private let d = UserDefaults(suiteName: Prefs.appGroup) ?? .standard

    private func str(_ key: String, _ fallback: String) -> String { d.string(forKey: key) ?? fallback }
    private func boolDefault(_ key: String, _ fallback: Bool) -> Bool {
        d.object(forKey: key) == nil ? fallback : d.bool(forKey: key)
    }

    // session (captured at sign-in)
    var baseUrl: String { get { str("baseUrl", "") } set { d.set(newValue, forKey: "baseUrl") } }
    var accessToken: String { get { str("accessToken", "") } set { d.set(newValue, forKey: "accessToken") } }
    var refreshToken: String { get { str("refreshToken", "") } set { d.set(newValue, forKey: "refreshToken") } }
    var email: String { get { str("email", "") } set { d.set(newValue, forKey: "email") } }
    var signedIn: Bool { !accessToken.isEmpty }

    // schedule
    var enabled: Bool { get { boolDefault("enabled", true) } set { d.set(newValue, forKey: "enabled") } }
    var weekdaysOnly: Bool { get { boolDefault("weekdaysOnly", true) } set { d.set(newValue, forKey: "weekdaysOnly") } }
    var inTarget: String { get { str("inTarget", "10:00") } set { d.set(newValue, forKey: "inTarget") } }
    var outTarget: String { get { str("outTarget", "18:45") } set { d.set(newValue, forKey: "outTarget") } }
    var varianceMin: Int { get { d.object(forKey: "varianceMin") == nil ? 10 : d.integer(forKey: "varianceMin") } set { d.set(newValue, forKey: "varianceMin") } }
    var comment: String { get { str("comment", "in") } set { d.set(newValue, forKey: "comment") } }
    var skipDate: String { get { str("skipDate", "") } set { d.set(newValue, forKey: "skipDate") } }

    func saveSession(access: String, refresh: String, base: String, email: String) {
        accessToken = access
        refreshToken = refresh
        if !base.isEmpty { baseUrl = base }
        if !email.isEmpty { self.email = email }
    }

    func clearSession() {
        accessToken = ""
        refreshToken = ""
        email = ""
    }
}
