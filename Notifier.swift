import Foundation
import UserNotifications

/// Planeerib kohalikud teavitused. Kuna päev-ette hinnad on ette teada,
/// pannakse teavitused kirja kohe hindade laadimisel ja iOS näitab neid õigel ajal
/// ka siis, kui rakendus on suletud.
enum Notifier {
    private static let alertPrefix = "hind-"
    private static let summaryDayKey = "summaryDay"

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func isAuthorized() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    /// Kustutab vanad hinnahoiatused ja paneb uued kirja.
    static func reschedule(points: [PricePoint], settings: AlertSettings, now: Date = .now) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let old = pending.map(\.identifier).filter { $0.hasPrefix(alertPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)

        guard settings.alertsOn, await isAuthorized() else { return }

        let lead = TimeInterval(settings.leadMinutes * 60)
        let blocks = PriceAnalysis.expensiveBlocks(points, settings: settings)

        // iOS lubab kuni 64 ootel teavitust; jätame varu.
        for block in blocks.prefix(50) {
            let fireDate = block.start.addingTimeInterval(-lead)
            let delay = fireDate.timeIntervalSince(now)
            guard delay > 5 else { continue }

            let content = UNMutableNotificationContent()
            content.title = settings.leadMinutes == 0
                ? "⚡ Elektrihind on nüüd kõrge"
                : "⚡ Elektrihind tõuseb \(settings.leadMinutes) min pärast"
            content.body = "Kell \(Format.timeRange(block.start, block.end, withDay: false)) "
                + "kuni \(Format.price(block.maxPrice)) s/kWh "
                + "(keskmiselt \(Format.price(block.averagePrice))). Lükka suurem tarbimine edasi."
            content.sound = .default

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            let id = alertPrefix + String(Int(block.start.timeIntervalSince1970))
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    /// Kui homsed hinnad tulid taustal, saadab ühe kokkuvõtte.
    static func postTomorrowSummaryIfNeeded(points: [PricePoint], settings: AlertSettings, now: Date = .now) async {
        guard settings.dailySummary, await isAuthorized() else { return }
        let tomorrow = PriceAnalysis.points(points, dayOffset: 1, now: now)
        guard let first = tomorrow.first else { return }

        let key = dayKey(first.start)
        guard UserDefaults.standard.string(forKey: summaryDayKey) != key else { return }
        UserDefaults.standard.set(key, forKey: summaryDayKey)

        let blocks = PriceAnalysis.expensiveBlocks(tomorrow, settings: settings)
        let priced = tomorrow.map { ($0, settings.centsPerKWh($0.eurPerMWh)) }
        guard let maxP = priced.max(by: { $0.1 < $1.1 }),
              let minP = priced.min(by: { $0.1 < $1.1 }) else { return }

        let content = UNMutableNotificationContent()
        content.title = "Homsed elektrihinnad"
        if blocks.isEmpty {
            content.body = "Homme ei tõuse hind üle \(Format.price(settings.threshold)) s/kWh. "
                + "Kõrgeim \(Format.price(maxP.1)) kell \(Format.time(maxP.0.start))."
        } else {
            let ranges = blocks.prefix(4)
                .map { Format.timeRange($0.start, $0.end, withDay: false) }
                .joined(separator: ", ")
            content.body = "Kallis: \(ranges). Kõrgeim \(Format.price(maxP.1)) s/kWh."
        }
        content.body += " Odavaim kell \(Format.time(minP.0.start)) (\(Format.price(minP.1)))."
        content.sound = .default

        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: "kokkuvote-\(key)", content: content, trigger: nil))
    }

    /// Kui kasutaja nägi homseid hindu rakenduses, pole kokkuvõtet vaja.
    static func markTomorrowSeen(points: [PricePoint], now: Date = .now) {
        if let first = PriceAnalysis.points(points, dayOffset: 1, now: now).first {
            UserDefaults.standard.set(dayKey(first.start), forKey: summaryDayKey)
        }
    }

    private static func dayKey(_ date: Date) -> String {
        let c = PriceService.calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year!)-\(c.month!)-\(c.day!)"
    }
}
