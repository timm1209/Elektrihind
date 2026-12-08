import Foundation

enum PriceError: LocalizedError {
    case badResponse(Int)
    case noData

    var errorDescription: String? {
        switch self {
        case .badResponse(let code):
            return "Hinnaserver vastas veaga (\(code)). Proovi hiljem uuesti."
        case .noData:
            return "Hinnaandmeid ei leitud."
        }
    }
}

/// Laeb Nord Pooli päev-ette turu hinnad Eleringi avalikust API-st.
enum PriceService {
    /// Kõik neli piirkonda (EE, LV, LT, FI) on samas ajavööndis.
    static let timeZone = TimeZone(identifier: "Europe/Tallinn")!

    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal
    }

    private struct Response: Decodable {
        let success: Bool
        let data: [String: [Entry]]

        struct Entry: Decodable {
            let timestamp: TimeInterval
            let price: Double
        }
    }

    /// Tänased ja (kui juba avaldatud) homsed hinnad.
    static func fetch(region: Region, now: Date = .now) async throws -> [PricePoint] {
        let cal = calendar
        let start = cal.startOfDay(for: now)
        let end = cal.date(byAdding: .day, value: 2, to: start)!

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var comps = URLComponents(string: "https://dashboard.elering.ee/api/nps/price")!
        comps.queryItems = [
            URLQueryItem(name: "start", value: iso.string(from: start)),
            URLQueryItem(name: "end", value: iso.string(from: end)),
        ]

        var request = URLRequest(url: comps.url!)
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw PriceError.badResponse(http.statusCode)
        }

        let decoded = try JSONDecoder().decode(Response.self, from: data)
        guard decoded.success, let entries = decoded.data[region.rawValue], !entries.isEmpty else {
            throw PriceError.noData
        }
        return makePoints(from: entries.map { ($0.timestamp, $0.price) }, until: end)
    }

    /// Muudab API kirjed perioodideks. Perioodi pikkus (15 min või 1 h) tuletatakse andmetest.
    static func makePoints(from entries: [(timestamp: TimeInterval, price: Double)], until end: Date) -> [PricePoint] {
        let sorted = entries.sorted { $0.timestamp < $1.timestamp }
        let gaps = zip(sorted, sorted.dropFirst())
            .map { $1.timestamp - $0.timestamp }
            .filter { $0 > 0 }
        let step = gaps.min() ?? 3600

        var seen = Set<TimeInterval>()
        return sorted.compactMap { entry in
            guard seen.insert(entry.timestamp).inserted else { return nil }
            let start = Date(timeIntervalSince1970: entry.timestamp)
            guard start < end else { return nil }
            return PricePoint(start: start, end: start.addingTimeInterval(step), eurPerMWh: entry.price)
        }
    }
}

/// Viimati laetud hinnad, et rakendus näitaks midagi ka ilma võrguta ja taustatöö saaks neid jagada.
enum PriceCache {
    struct Payload: Codable {
        let region: Region
        let fetchedAt: Date
        let points: [PricePoint]
    }

    private static var url: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("hinnad.json")
    }

    static func save(_ points: [PricePoint], region: Region) {
        let payload = Payload(region: region, fetchedAt: .now, points: points)
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func load() -> Payload? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }
}
