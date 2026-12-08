import Foundation
import Observation

@MainActor
@Observable
final class PriceStore {
    private(set) var points: [PricePoint] = []
    private(set) var region: Region?
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var lastUpdated: Date?

    init() {
        if let cached = PriceCache.load() {
            let today = PriceService.calendar.startOfDay(for: .now)
            points = cached.points.filter { $0.end > today }
            region = cached.region
            lastUpdated = cached.fetchedAt
        }
    }

    /// Laeb hinnad uuesti. Ilma `force`-ita jäetakse vahele, kui andmed on värsked.
    func refresh(force: Bool = false) async {
        guard !isLoading else { return }
        let settings = AlertSettings.load()

        if !force, region == settings.region, let last = lastUpdated,
           Date.now.timeIntervalSince(last) < 10 * 60, !points.isEmpty {
            await Notifier.reschedule(points: points, settings: settings)
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let fresh = try await PriceService.fetch(region: settings.region)
            points = fresh
            region = settings.region
            lastUpdated = .now
            errorMessage = nil
            PriceCache.save(fresh, region: settings.region)
            Notifier.markTomorrowSeen(points: fresh)
            await Notifier.reschedule(points: fresh, settings: settings)
        } catch {
            errorMessage = error.localizedDescription
        }
        BackgroundRefresh.schedule(hasTomorrow: PriceAnalysis.hasTomorrow(points))
    }

    /// Kutsutakse pärast seadete muutmist.
    func settingsChanged() async {
        let settings = AlertSettings.load()
        if settings.region != region {
            await refresh(force: true)
        } else {
            await Notifier.reschedule(points: points, settings: settings)
        }
    }
}
