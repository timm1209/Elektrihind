import SwiftUI
import UIKit
import UserNotifications

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(AlertSettings.Key.threshold) private var threshold = AlertSettings.Default.threshold
    @AppStorage(AlertSettings.Key.includeVAT) private var includeVAT = AlertSettings.Default.includeVAT
    @AppStorage(AlertSettings.Key.margin) private var margin = AlertSettings.Default.margin
    @AppStorage(AlertSettings.Key.region) private var regionRaw = AlertSettings.Default.region
    @AppStorage(AlertSettings.Key.leadMinutes) private var leadMinutes = AlertSettings.Default.leadMinutes
    @AppStorage(AlertSettings.Key.alertsOn) private var alertsOn = AlertSettings.Default.alertsOn
    @AppStorage(AlertSettings.Key.dailySummary) private var dailySummary = AlertSettings.Default.dailySummary

    @State private var permissionDenied = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Hinnahoiatused", isOn: $alertsOn)
                        .onChange(of: alertsOn) { _, on in
                            if on { Task { await askPermission() } }
                        }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Hoiata, kui hind on üle")
                            Spacer()
                            Text("\(Format.price(threshold)) s/kWh")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $threshold, in: 1...60, step: 1)
                    }

                    Picker("Hoiata", selection: $leadMinutes) {
                        Text("Kallil hetkel").tag(0)
                        Text("15 min ette").tag(15)
                        Text("30 min ette").tag(30)
                        Text("1 h ette").tag(60)
                    }

                    Toggle("Homsete hindade kokkuvõte", isOn: $dailySummary)
                } header: {
                    Text("Hoiatus")
                } footer: {
                    if permissionDenied {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Teavitused on iPhone'i seadetes keelatud.")
                                .foregroundStyle(.red)
                            Button("Ava iPhone'i seaded") {
                                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                    openURL(url)
                                }
                            }
                        }
                    } else {
                        Text("Kokkuvõte tuleb pärastlõunal, kui homsed hinnad avaldatakse ja iOS lubab rakendusel taustal uueneda.")
                    }
                }

                Section {
                    Picker("Piirkond", selection: $regionRaw) {
                        ForEach(Region.allCases) { r in
                            Text(r.name).tag(r.rawValue)
                        }
                    }
                    Toggle("Lisa käibemaks (24%)", isOn: $includeVAT)
                    Stepper(value: $margin, in: 0...10, step: 0.1) {
                        HStack {
                            Text("Müüja marginaal")
                            Spacer()
                            Text("\(Format.price(margin)) s/kWh")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Hinna arvutus")
                } footer: {
                    Text("Börsipaketi hind = börsihind + müüja marginaal (+ käibemaks). Hoiatuse piir kehtib sellele hinnale. Võrgutasu ja aktsiisi rakendus ei arvesta.")
                }

                Section {
                    LabeledContent("Andmed", value: "Elering / Nord Pool")
                    LabeledContent("Versioon", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                }
            }
            .navigationTitle("Seaded")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Valmis") { dismiss() }
                }
            }
            .task { await checkPermission() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await checkPermission() } }
            }
        }
    }

    private func askPermission() async {
        let granted = await Notifier.requestPermission()
        permissionDenied = !granted
    }

    private func checkPermission() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        permissionDenied = alertsOn && status == .denied
    }
}
