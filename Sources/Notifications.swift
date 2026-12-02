import UserNotifications

/// Reminder notifications with a one-tap action. iOS cannot run a silent auto-punch at an
/// exact time, so at the scheduled minute you get a reminder with a "Clock in" / "Clock out"
/// button; tapping it does the punch in the background without opening the app.
enum Notifications {
    static let catIn = "KEKA_IN"
    static let catOut = "KEKA_OUT"
    static let actIn = "CLOCK_IN"
    static let actOut = "CLOCK_OUT"

    static func registerCategories() {
        let inAction = UNNotificationAction(identifier: actIn, title: "Clock in", options: [])
        let outAction = UNNotificationAction(identifier: actOut, title: "Clock out", options: [])
        let inCat = UNNotificationCategory(identifier: catIn, actions: [inAction], intentIdentifiers: [], options: [])
        let outCat = UNNotificationCategory(identifier: catOut, actions: [outAction], intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([inCat, outCat])
    }

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func showResult(wantIn: Bool, result: KekaClient.Result) {
        let title: String
        let body: String
        switch result {
        case .clockedIn: title = "\u{1F7E2} Clocked in"; body = "You're clocked in on Keka."
        case .clockedOut: title = "\u{1F534} Clocked out"; body = "You're clocked out on Keka."
        case .alreadyIn: title = "\u{1F44D} Already clocked in"; body = "Nothing changed."
        case .alreadyOut: title = "\u{1F44D} Already clocked out"; body = "Nothing changed."
        case .notLoggedIn: title = "\u{1F511} Sign in needed"; body = "Open the app and sign in."
        case .statusFailed: title = "\u{26A0}\u{FE0F} Couldn't check status"; body = "Clock \(wantIn ? "in" : "out") on Keka yourself."
        case .failed: title = "\u{26A0}\u{FE0F} Couldn't clock \(wantIn ? "in" : "out")"; body = "Do it on Keka yourself."
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }
}
