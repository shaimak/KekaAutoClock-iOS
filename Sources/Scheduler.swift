import Foundation
import UserNotifications

/// Schedules the next clock-in and clock-out reminders at the target time plus or minus a
/// random variance, weekdays only, re-armed on launch and after each action.
enum Scheduler {
    static func reschedule() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["keka_in", "keka_out"])
        guard Prefs.shared.enabled else { return }

        if let inDate = nextFire(target: Prefs.shared.inTarget) {
            schedule(id: "keka_in", date: inDate,
                     title: "Time to clock in", body: "Tap Clock in to punch in on Keka.",
                     category: Notifications.catIn)
        }
        if let outDate = nextFire(target: Prefs.shared.outTarget) {
            schedule(id: "keka_out", date: outDate,
                     title: "Time to clock out", body: "Tap Clock out to punch out on Keka.",
                     category: Notifications.catOut)
        }
    }

    /// Next valid day at target plus or minus the day's rolled variance, still in the future.
    static func nextFire(target: String) -> Date? {
        let parts = target.split(separator: ":")
        guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
        let cal = Calendar.current
        let now = Date()
        for day in 0...8 {
            guard let base = cal.date(byAdding: .day, value: day, to: now) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: base)
            guard let date0 = cal.date(from: comps) else { continue }
            let weekday = cal.component(.weekday, from: date0) // 1 = Sunday, 7 = Saturday
            if Prefs.shared.weekdaysOnly && (weekday == 1 || weekday == 7) { continue }
            let dayKey = isoDay(date0)
            if Prefs.shared.skipDate == dayKey { continue }
            let offset = variance(for: dayKey + target)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0
            guard let targetDate = cal.date(from: comps) else { continue }
            let fire = targetDate.addingTimeInterval(Double(offset) * 60)
            if fire > now.addingTimeInterval(30) { return fire }
        }
        return nil
    }

    private static func variance(for key: String) -> Int {
        let v = Prefs.shared.varianceMin
        if v <= 0 { return 0 }
        let storeKey = "offset_" + key
        let d = UserDefaults.standard
        if d.object(forKey: storeKey) != nil { return d.integer(forKey: storeKey) }
        let rolled = Int.random(in: -v...v)
        d.set(rolled, forKey: storeKey)
        return rolled
    }

    private static func schedule(id: String, date: Date, title: String, body: String, category: String) {
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = category
        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req)
    }

    static func isoDay(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
