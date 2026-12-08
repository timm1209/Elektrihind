import Foundation

/// Nord Pooli hinnapiirkond, mille hindu Eleringi API tagastab.
enum Region: String, CaseIterable, Identifiable, Codable {
    case ee, lv, lt, fi

    var id: String { rawValue }

    var name: String {
        switch self {
        case .ee: return "Eesti"
        case .lv: return "Läti"
        case .lt: return "Leedu"
        case .fi: return "Soome"
        }
    }
}

/// Üks börsihinna periood (15 min või 1 h).
struct PricePoint: Identifiable, Codable, Hashable {
    let start: Date
    let end: Date
    /// Börsihind EUR/MWh, ilma käibemaksuta.
    let eurPerMWh: Double

    var id: Date { start }

    func contains(_ date: Date) -> Bool {
        start <= date && date < end
    }
}

/// Järjestikused perioodid, mil hind on üle piiri.
struct PriceBlock: Identifiable, Hashable {
    let start: Date
    let end: Date
    /// Kõrgeim hind plokis, s/kWh.
    let maxPrice: Double
    /// Ajaga kaalutud keskmine hind plokis, s/kWh.
    let averagePrice: Double

    var id: Date { start }
}

/// Odavaim ajaaken (nt pesumasina jaoks).
struct PriceWindow: Hashable {
    let start: Date
    let end: Date
    let averagePrice: Double
}

/// Kasutaja seaded. Hoitakse UserDefaultsis, et neid saaks lugeda ka taustal.
struct AlertSettings {
    enum Key {
        static let threshold = "threshold"
        static let includeVAT = "includeVAT"
        static let margin = "margin"
        static let region = "region"
        static let leadMinutes = "leadMinutes"
        static let alertsOn = "alertsOn"
        static let dailySummary = "dailySummary"
        static let cheapHours = "cheapHours"
    }

    enum Default {
        static let threshold = 15.0
        static let includeVAT = true
        static let margin = 0.0
        static let region = Region.ee.rawValue
        static let leadMinutes = 15
        static let alertsOn = false
        static let dailySummary = true
        static let cheapHours = 2
    }

    /// Eesti käibemaks alates 01.07.2025.
    static let vatRate = 0.24

    /// Hoiatuse piir s/kWh, samades ühikutes nagu rakenduses näidatud hind.
    var threshold: Double
    var includeVAT: Bool
    /// Müüja marginaal s/kWh ilma käibemaksuta.
    var margin: Double
    var region: Region
    var leadMinutes: Int
    var alertsOn: Bool
    var dailySummary: Bool

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            Key.threshold: Default.threshold,
            Key.includeVAT: Default.includeVAT,
            Key.margin: Default.margin,
            Key.region: Default.region,
            Key.leadMinutes: Default.leadMinutes,
            Key.alertsOn: Default.alertsOn,
            Key.dailySummary: Default.dailySummary,
            Key.cheapHours: Default.cheapHours,
        ])
    }

    static func load() -> AlertSettings {
        registerDefaults()
        let d = UserDefaults.standard
        return AlertSettings(
            threshold: d.double(forKey: Key.threshold),
            includeVAT: d.bool(forKey: Key.includeVAT),
            margin: d.double(forKey: Key.margin),
            region: Region(rawValue: d.string(forKey: Key.region) ?? "") ?? .ee,
            leadMinutes: d.integer(forKey: Key.leadMinutes),
            alertsOn: d.bool(forKey: Key.alertsOn),
            dailySummary: d.bool(forKey: Key.dailySummary)
        )
    }

    /// Teisendab börsihinna (EUR/MWh) kasutaja valitud kujul hinnaks s/kWh.
    func centsPerKWh(_ eurPerMWh: Double) -> Double {
        let base = eurPerMWh / 10 + margin
        return includeVAT ? base * (1 + Self.vatRate) : base
    }
}
