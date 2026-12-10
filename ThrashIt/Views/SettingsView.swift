import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AppSettings.Key.sessionSize) private var sessionSize = AppSettings.Default.sessionSize
    @AppStorage(AppSettings.Key.order) private var order: SessionOrder = AppSettings.Default.order
    @AppStorage(AppSettings.Key.groupingEnabled) private var groupingEnabled = AppSettings.Default.groupingEnabled
    @AppStorage(AppSettings.Key.groupGap) private var groupGap = AppSettings.Default.groupGap
    @AppStorage(AppSettings.Key.reminderEnabled) private var reminderEnabled = AppSettings.Default.reminderEnabled
    @AppStorage(AppSettings.Key.reminderMinutes) private var reminderMinutes = AppSettings.Default.reminderMinutes

    @State private var confirmReset = false
    @State private var notificationsDenied = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Sessie") {
                    Picker("Foto's per sessie", selection: $sessionSize) {
                        ForEach(AppSettings.sessionSizeOptions, id: \.self) { Text("\($0)").tag($0) }
                    }
                    Picker("Volgorde", selection: $order) {
                        ForEach(SessionOrder.allCases) { Text($0.label).tag($0) }
                    }
                }

                Section {
                    Toggle("Bijna-dezelfde foto's samenvoegen", isOn: $groupingEnabled)
                    if groupingEnabled {
                        Stepper(value: $groupGap, in: 1...10, step: 1) {
                            Text("Binnen \(Int(groupGap)) \(Int(groupGap) == 1 ? "seconde" : "seconden") van elkaar")
                        }
                    }
                } header: {
                    Text("Series")
                } footer: {
                    Text("Foto's die vlak na elkaar zijn genomen komen als één kaart voorbij. Je kiest de beste, de rest gaat weg. Bursts werken net zo.")
                }

                Section {
                    Toggle("Dagelijkse herinnering", isOn: $reminderEnabled)
                    if reminderEnabled {
                        DatePicker("Tijdstip", selection: reminderTime, displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text("Herinnering")
                } footer: {
                    if notificationsDenied {
                        Text("Meldingen staan uit voor deze app. Zet ze aan in Instellingen › Thrash It › Meldingen.")
                    } else {
                        Text("Heb je je sessie al gedaan? Dan krijg je die dag geen melding.")
                    }
                }

                Section {
                    LabeledContent("Onthouden als ‘bewaren’", value: app.store.keptCount.formatted())
                    Button("Bewaarde foto's opnieuw laten zien", role: .destructive) {
                        confirmReset = true
                    }
                } header: {
                    Text("Geheugen")
                } footer: {
                    Text("Foto's die je bewaart komen nooit meer voorbij. Dit wordt onbeperkt onthouden, ook na updates, zolang de app op je telefoon staat.")
                }

                Section("Hoe werkt het?") {
                    Label("Swipe links om weg te gooien, rechts om te bewaren.", systemImage: "hand.draw.fill")
                    Label("Tik op een foto om hem groot te zien en in te zoomen.", systemImage: "magnifyingglass")
                    Label("Na elke sessie zie je wat er weggaat en kun je nog redden.", systemImage: "checklist")
                    Label("Verwijderde foto's staan 30 dagen in ‘Recent verwijderd’.", systemImage: "arrow.uturn.backward.circle")
                }
                .font(.rounded(.subheadline, weight: .medium))
            }
            .navigationTitle("Instellingen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klaar") { dismiss() }
                }
            }
            .confirmationDialog("Alle ‘bewaren’-keuzes vergeten?",
                                isPresented: $confirmReset,
                                titleVisibility: .visible) {
                Button("Vergeet \(app.store.keptCount) keuzes", role: .destructive) {
                    app.store.resetKept()
                    Task { await app.refreshRemaining() }
                }
            } message: {
                Text("Alle foto's die je eerder bewaarde komen dan opnieuw voorbij in je sessies.")
            }
            .onChange(of: reminderEnabled) { _, enabled in
                guard enabled else {
                    app.rescheduleReminders()
                    return
                }
                Task {
                    let granted = await ReminderScheduler.requestPermission()
                    notificationsDenied = !granted
                    if !granted { reminderEnabled = false }
                    app.rescheduleReminders()
                }
            }
            .onChange(of: reminderMinutes) { _, _ in app.rescheduleReminders() }
            .onChange(of: groupingEnabled) { _, _ in Task { await app.refreshRemaining() } }
            .onChange(of: groupGap) { _, _ in Task { await app.refreshRemaining() } }
        }
    }

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: Date()) ?? Date()
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            reminderMinutes = (components.hour ?? 20) * 60 + (components.minute ?? 0)
        }
    }
}
