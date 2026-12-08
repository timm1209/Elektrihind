import SwiftUI
import UserNotifications

@main
struct HinnaHoiatusApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = PriceStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.taskID)) {
            await BackgroundRefresh.handle()
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        AlertSettings.registerDefaults()
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Näita hoiatust ka siis, kui rakendus on parasjagu lahti.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
