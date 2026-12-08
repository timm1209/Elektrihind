import Foundation

enum PriceAnalysis {
    static func current(_ points: [PricePoint], at now: Date) -> PricePoint? {
        points.first { $0.contains(now) }
    }

    /// Perioodid antud päeval: 0 = täna, 1 = homme.
    static func points(_ points: [PricePoint], dayOffset: Int, now: Date) -> [PricePoint] {
        let cal = PriceService.calendar
        let dayStart = cal.date(byAdding: .day, value: dayOffset, to: cal.startOfDay(for: now))!
        let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart)!
        return points.filter { $0.start >= dayStart && $0.start < dayEnd }
    }

    static func hasTomorrow(_ points: [PricePoint], now: Date = .now) -> Bool {
        !self.points(points, dayOffset: 1, now: now).isEmpty
    }

    /// Liidab järjestikused piiri ületavad perioodid plokkideks.
    static func expensiveBlocks(_ points: [PricePoint], settings: AlertSettings) -> [PriceBlock] {
        var blocks: [PriceBlock] = []
        var current: (start: Date, end: Date, max: Double, weighted: Double)?

        func close() {
            if let c = current {
                let duration = c.end.timeIntervalSince(c.start)
                blocks.append(PriceBlock(start: c.start, end: c.end, maxPrice: c.max,
                                         averagePrice: duration > 0 ? c.weighted / duration : c.max))
            }
            current = nil
        }

        for p in points.sorted(by: { $0.start < $1.start }) {
            let price = settings.centsPerKWh(p.eurPerMWh)
            let duration = p.end.timeIntervalSince(p.start)
            guard price >= settings.threshold else {
                close()
                continue
            }
            if let c = current, c.end == p.start {
                current = (c.start, p.end, max(c.max, price), c.weighted + price * duration)
            } else {
                close()
                current = (p.start, p.end, price, price * duration)
            }
        }
        close()
        return blocks
    }

    /// Odavaim järjestikune aken, mis algab praegu või hiljem.
    static func cheapestWindow(_ points: [PricePoint], hours: Int, now: Date, settings: AlertSettings) -> PriceWindow? {
        let upcoming = points.filter { $0.end > now }.sorted { $0.start < $1.start }
        let needed = TimeInterval(hours * 3600)
        var best: PriceWindow?

        for i in upcoming.indices {
            var covered: TimeInterval = 0
            var weighted = 0.0
            var j = i
            while j < upcoming.count, covered < needed {
                if j > i, upcoming[j].start != upcoming[j - 1].end { break }
                let d = upcoming[j].end.timeIntervalSince(upcoming[j].start)
                covered += d
                weighted += settings.centsPerKWh(upcoming[j].eurPerMWh) * d
                j += 1
            }
            guard covered >= needed else { continue }
            let window = PriceWindow(start: upcoming[i].start, end: upcoming[j - 1].end,
                                     averagePrice: weighted / covered)
            if best == nil || window.averagePrice < best!.averagePrice {
                best = window
            }
        }
        return best
    }
}

enum PriceLevel {
    case low, medium, high

    init(price: Double, threshold: Double) {
        if price >= threshold {
            self = .high
        } else if price >= threshold * 0.7 {
            self = .medium
        } else {
            self = .low
        }
    }
}

enum Format {
    private static let etLocale = Locale(identifier: "et_EE")

    static func price(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(etLocale))
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = etLocale
        f.timeZone = PriceService.timeZone
        f.dateFormat = "HH:mm"
        return f
    }()

    static func time(_ date: Date) -> String {
        timeFormatter.string(from: date)
    }

    /// "täna", "homme" või kuupäev.
    static func day(_ date: Date, now: Date = .now) -> String {
        let cal = PriceService.calendar
        if cal.isDate(date, inSameDayAs: now) { return "täna" }
        if let tomorrow = cal.date(byAdding: .day, value: 1, to: now), cal.isDate(date, inSameDayAs: tomorrow) {
            return "homme"
        }
        let f = DateFormatter()
        f.locale = etLocale
        f.timeZone = PriceService.timeZone
        f.dateFormat = "d. MMM"
        return f.string(from: date)
    }

    static func timeRange(_ start: Date, _ end: Date, withDay: Bool = true, now: Date = .now) -> String {
        let range = "\(time(start))–\(time(end))"
        return withDay ? "\(day(start, now: now)) \(range)" : range
    }
}
