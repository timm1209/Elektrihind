import SwiftUI

struct ContentView: View {
    @Environment(PriceStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(AlertSettings.Key.threshold) private var threshold = AlertSettings.Default.threshold
    @AppStorage(AlertSettings.Key.includeVAT) private var includeVAT = AlertSettings.Default.includeVAT
    @AppStorage(AlertSettings.Key.margin) private var margin = AlertSettings.Default.margin
    @AppStorage(AlertSettings.Key.region) private var regionRaw = AlertSettings.Default.region
    @AppStorage(AlertSettings.Key.leadMinutes) private var leadMinutes = AlertSettings.Default.leadMinutes
    @AppStorage(AlertSettings.Key.alertsOn) private var alertsOn = AlertSettings.Default.alertsOn
    @AppStorage(AlertSettings.Key.dailySummary) private var dailySummary = AlertSettings.Default.dailySummary
    @AppStorage(AlertSettings.Key.cheapHours) private var cheapHours = AlertSettings.Default.cheapHours

    @State private var showSettings = false

    private var settings: AlertSettings {
        AlertSettings(threshold: threshold, includeVAT: includeVAT, margin: margin,
                      region: Region(rawValue: regionRaw) ?? .ee, leadMinutes: leadMinutes,
                      alertsOn: alertsOn, dailySummary: dailySummary)
    }

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                ScrollView {
                    VStack(spacing: 16) {
                        if !alertsOn {
                            enableAlertsBanner
                        }
                        CurrentPriceCard(point: PriceAnalysis.current(store.points, at: context.date),
                                         settings: settings, isLoading: store.isLoading)
                        PriceChartCard(points: store.points, settings: settings, now: context.date)
                        ExpensiveBlocksCard(points: store.points, settings: settings, now: context.date)
                        CheapestWindowCard(points: store.points, settings: settings,
                                           now: context.date, hours: $cheapHours)
                        footer
                    }
                    .padding()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Elektrihind")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Seaded")
                }
            }
            .refreshable { await store.refresh(force: true) }
            .sheet(isPresented: $showSettings, onDismiss: {
                Task { await store.settingsChanged() }
            }) {
                SettingsView()
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active {
                Task { await store.refresh() }
            }
        }
    }

    private var enableAlertsBanner: some View {
        Button {
            showSettings = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bell.badge")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lülita hoiatused sisse")
                        .font(.headline)
                    Text("Saad teavituse enne, kui hind tõuseb üle \(Format.price(threshold)) s/kWh.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var priceNote: String {
        var note = "Börsihind (Nord Pool, \(settings.region.name))"
        note += includeVAT ? " koos käibemaksuga" : " ilma käibemaksuta"
        if margin > 0 { note += " ja marginaaliga" }
        return note + ". Võrgutasu ja aktsiis ei ole sees."
    }

    private var footer: some View {
        VStack(spacing: 4) {
            if let error = store.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
            if let updated = store.lastUpdated {
                Text("Uuendatud \(Format.day(updated)) \(Format.time(updated))")
            }
            Text(priceNote)
            Text("Andmed: Elering")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .padding(.top, 4)
    }
}

// MARK: - Kaardid

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            content
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

extension PriceLevel {
    var color: Color {
        switch self {
        case .low: return .green
        case .medium: return .orange
        case .high: return .red
        }
    }

    var label: String {
        switch self {
        case .low: return "Odav"
        case .medium: return "Keskmine"
        case .high: return "Kallis"
        }
    }

    var symbol: String {
        switch self {
        case .low: return "checkmark.circle.fill"
        case .medium: return "minus.circle.fill"
        case .high: return "exclamationmark.triangle.fill"
        }
    }
}

struct CurrentPriceCard: View {
    let point: PricePoint?
    let settings: AlertSettings
    let isLoading: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Praegu")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.85))
            if let point {
                let price = settings.centsPerKWh(point.eurPerMWh)
                let level = PriceLevel(price: price, threshold: settings.threshold)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Format.price(price))
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                    Text("s/kWh")
                        .font(.title3.weight(.semibold))
                }
                HStack {
                    Label(level.label, systemImage: level.symbol)
                    Spacer()
                    Text(Format.timeRange(point.start, point.end, withDay: false))
                }
                .font(.subheadline.weight(.medium))
            } else if isLoading {
                ProgressView()
                    .tint(.white)
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else {
                Text("Hinda pole saadaval")
                    .font(.title2.bold())
                    .frame(minHeight: 100)
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var background: Color {
        guard let point else { return .gray }
        return PriceLevel(price: settings.centsPerKWh(point.eurPerMWh), threshold: settings.threshold).color
    }
}

struct ExpensiveBlocksCard: View {
    let points: [PricePoint]
    let settings: AlertSettings
    let now: Date

    var body: some View {
        let blocks = PriceAnalysis.expensiveBlocks(points, settings: settings).filter { $0.end > now }
        Card(title: "Kallid ajad (üle \(Format.price(settings.threshold)) s/kWh)") {
            if blocks.isEmpty {
                Label(points.isEmpty ? "Hinnad puuduvad" : "Teadaolevate hindade järgi kallist aega ei tule.",
                      systemImage: points.isEmpty ? "questionmark.circle" : "checkmark.circle")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(blocks) { block in
                    HStack {
                        Image(systemName: block.start <= now ? "bolt.fill" : "clock")
                            .foregroundStyle(.red)
                            .frame(width: 24)
                        VStack(alignment: .leading) {
                            Text(Format.timeRange(block.start, block.end, now: now).capitalizedFirst)
                                .font(.body.weight(.medium))
                            Text("keskmiselt \(Format.price(block.averagePrice)) s/kWh")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("kuni \(Format.price(block.maxPrice))")
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.red)
                    }
                    if block != blocks.last {
                        Divider()
                    }
                }
            }
        }
    }
}

struct CheapestWindowCard: View {
    let points: [PricePoint]
    let settings: AlertSettings
    let now: Date
    @Binding var hours: Int

    var body: some View {
        Card(title: "Odavaim aeg") {
            Picker("Kestus", selection: $hours) {
                ForEach([1, 2, 3, 4], id: \.self) { h in
                    Text("\(h) h").tag(h)
                }
            }
            .pickerStyle(.segmented)

            if let window = PriceAnalysis.cheapestWindow(points, hours: hours, now: now, settings: settings) {
                HStack {
                    Image(systemName: "leaf.fill")
                        .foregroundStyle(.green)
                        .frame(width: 24)
                    VStack(alignment: .leading) {
                        Text(window.start <= now
                             ? "Praegu kuni \(Format.time(window.end))"
                             : Format.timeRange(window.start, window.end, now: now).capitalizedFirst)
                            .font(.body.weight(.medium))
                        Text("Hea aeg pesumasinale, saunale või auto laadimisele")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("⌀ \(Format.price(window.averagePrice))")
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.green)
                }
            } else {
                Text("Nii pikka akent teadaolevate hindade sees pole.")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

extension String {
    var capitalizedFirst: String {
        prefix(1).uppercased() + dropFirst()
    }
}

#Preview {
    ContentView()
        .environment(PriceStore())
}
