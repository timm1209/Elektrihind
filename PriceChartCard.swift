import Charts
import SwiftUI

struct PriceChartCard: View {
    let points: [PricePoint]
    let settings: AlertSettings
    let now: Date

    @State private var dayOffset = 0

    var body: some View {
        let dayPoints = PriceAnalysis.points(points, dayOffset: dayOffset, now: now)

        Card(title: "Hinnagraafik") {
            Picker("Päev", selection: $dayOffset) {
                Text("Täna").tag(0)
                Text("Homme").tag(1)
            }
            .pickerStyle(.segmented)

            if dayPoints.isEmpty {
                ContentUnavailableView {
                    Label(dayOffset == 1 ? "Homseid hindu veel pole" : "Hinnad puuduvad",
                          systemImage: "clock")
                } description: {
                    Text(dayOffset == 1
                         ? "Need avaldatakse tavaliselt päeval umbes kell 14."
                         : "Tõmba alla, et uuesti laadida.")
                }
                .frame(height: 220)
            } else {
                chart(dayPoints)
                summary(dayPoints)
            }
        }
    }

    private func chart(_ dayPoints: [PricePoint]) -> some View {
        Chart {
            ForEach(dayPoints) { p in
                let price = settings.centsPerKWh(p.eurPerMWh)
                BarMark(
                    xStart: .value("Algus", p.start),
                    xEnd: .value("Lõpp", p.end),
                    y: .value("Hind", price)
                )
                .foregroundStyle(PriceLevel(price: price, threshold: settings.threshold).color
                    .opacity(dayOffset == 0 && p.end <= now ? 0.35 : 1))
            }

            RuleMark(y: .value("Piir", settings.threshold))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .foregroundStyle(.red)
                .annotation(position: .top, alignment: .leading) {
                    Text("piir \(Format.price(settings.threshold))")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.red)
                }

            if dayOffset == 0 {
                RuleMark(x: .value("Praegu", now))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 3)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour(.twoDigits(amPM: .omitted)))
            }
        }
        .chartYAxisLabel("s/kWh")
        .frame(height: 220)
    }

    private func summary(_ dayPoints: [PricePoint]) -> some View {
        let prices = dayPoints.map { settings.centsPerKWh($0.eurPerMWh) }
        let total = dayPoints.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) }
        let weighted = zip(dayPoints, prices).reduce(0.0) { $0 + $1.1 * $1.0.end.timeIntervalSince($1.0.start) }
        let avg = total > 0 ? weighted / total : 0

        return HStack {
            stat("Min", prices.min() ?? 0, .green)
            Spacer()
            stat("Keskmine", avg, .primary)
            Spacer()
            stat("Max", prices.max() ?? 0, .red)
        }
    }

    private func stat(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(Format.price(value))
                .font(.headline.monospacedDigit())
                .foregroundStyle(color)
        }
    }
}
