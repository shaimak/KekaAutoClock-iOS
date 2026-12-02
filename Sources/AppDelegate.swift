import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifications.registerCategories()
        Scheduler.reschedule()
        return true
    }

    // Show the banner even when the app is in the foreground.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    // Handle the Clock in / Clock out action buttons.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let wantIn: Bool
        switch response.actionIdentifier {
        case Notifications.actIn: wantIn = true
        case Notifications.actOut: wantIn = false
        default:
            completionHandler()
            return
        }
        Task {
            let result = await KekaClient().run(wantIn: wantIn)
            Notifications.showResult(wantIn: wantIn, result: result)
            Scheduler.reschedule()
            completionHandler()
        }
    }
}
