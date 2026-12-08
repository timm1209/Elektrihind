import BackgroundTasks
import Foundation

/// Taustal uuendamine: laeb homsed hinnad pärast nende avaldamist (~kell 14 Eesti aja järgi)
/// ja paneb hoiatused kirja. Täpse käivitusaja otsustab iOS.
enum BackgroundRefresh {
    /// Peab ühtima Info.plist-i BGTaskSchedulerPermittedIdentifiers väärtusega.
    static let taskID = "ee.hinnahoiatus.refresh"

    static func schedule(hasTomorrow: Bool, now: Date = .now) {
        let request = BGAppRefreshTaskRequest(identifier: taskID)
        request.earliestBeginDate = nextRunDate(hasTomorrow: hasTomorrow, now: now)
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskID)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func nextRunDate(hasTomorrow: Bool, now: Date) -> Date {
        let cal = PriceService.calendar
        let todayRelease = cal.date(bySettingHour: 14, minute: 15, second: 0, of: now)!
        if hasTomorrow {
            return cal.date(byAdding: .day, value: 1, to: todayRelease)!
        }
        if now < todayRelease {
            return todayRelease
        }
        return now.addingTimeInterval(30 * 60)
    }

    static func handle() async {
        let settings = AlertSettings.load()
        do {
            let points = try await PriceService.fetch(region: settings.region)
            PriceCache.save(points, region: settings.region)
            await Notifier.reschedule(points: points, settings: settings)
            await Notifier.postTomorrowSummaryIfNeeded(points: points, settings: settings)
            schedule(hasTomorrow: PriceAnalysis.hasTomorrow(points))
        } catch {
            schedule(hasTomorrow: false)
        }
    }
}
