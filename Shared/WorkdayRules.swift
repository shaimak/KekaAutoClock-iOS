import Foundation

/// Shared between the app and the widget: is today a day the app skips, and why.
/// The app only tracks weekends (weekdaysOnly) and a single skip date, so those are the
/// reasons we can show. There is no holiday feed in the app, so holidays are not detected.
enum WorkdayRules {
    static func isoDay(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    /// A short reason when today is a non-working day the app skips, else nil.
    /// Mirrors the Android widget: on these days show the reason and no button.
    static func offDayReason(now: Date = Date()) -> String? {
        let prefs = Prefs.shared
        if prefs.weekdaysOnly {
            let weekday = Calendar.current.component(.weekday, from: now) // 1 = Sun, 7 = Sat
            if weekday == 1 { return "Weekend" }
            if weekday == 7 { return "Weekend" }
        }
        if prefs.skipDate == isoDay(now) { return "Skipped today" }
        return nil
    }
}
