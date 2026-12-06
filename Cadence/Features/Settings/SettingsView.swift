import SwiftUI
import SwiftData

struct SettingsView: View {
    @AppStorage("criticAttitude") private var attitudeRaw = CriticAttitude.honest.rawValue
    @AppStorage("strictMode") private var strictMode = false
    @AppStorage("defaultGenre") private var defaultGenre = Genre.pop.rawValue
    @AppStorage("defaultTuningID") private var defaultTuningID = Tuning.standard.id
    @AppStorage("reminderEnabled") private var reminderEnabled = false
    @AppStorage("reminderHour") private var reminderHour = 9
    @AppStorage("reminderMinute") private var reminderMinute = 0

    @Query private var songs: [Song]
    @Query private var takes: [Take]
    @State private var service = DailyPromptService.shared
    @State private var defaultTuning: Tuning = .standard
    @State private var notificationsDenied = false

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(from: DateComponents(hour: reminderHour, minute: reminderMinute)) ?? Date()
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            reminderHour = c.hour ?? 9
            reminderMinute = c.minute ?? 0
            if reminderEnabled { ReminderScheduler.schedule(hour: reminderHour, minute: reminderMinute) }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Attitude", selection: $attitudeRaw) {
                        ForEach(CriticAttitude.allCases) { Text($0.displayName).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    Text((CriticAttitude(rawValue: attitudeRaw) ?? .honest).blurb)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Toggle("Strict common practice", isOn: $strictMode)
                } header: {
                    Text("Theory critic")
                } footer: {
                    Text("Normally the critic relaxes for genres where breaking the rules is the style (power chords in rock, dominant 7ths in blues). Strict mode judges everything like a harmony exam.")
                }

                Section("Daily prompt") {
                    Toggle("Daily reminder", isOn: $reminderEnabled)
                        .onChange(of: reminderEnabled) { _, on in
                            if on {
                                Task {
                                    let granted = await ReminderScheduler.requestAuthorization()
                                    await MainActor.run {
                                        if granted {
                                            ReminderScheduler.schedule(hour: reminderHour, minute: reminderMinute)
                                        } else {
                                            reminderEnabled = false
                                            notificationsDenied = true
                                        }
                                    }
                                }
                            } else {
                                ReminderScheduler.cancelAll()
                            }
                        }
                    if reminderEnabled {
                        DatePicker("Time", selection: reminderTime, displayedComponents: .hourAndMinute)
                    }
                    if notificationsDenied {
                        Text("Notifications are turned off for Cadence in iOS Settings.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    LabeledContent("Current streak", value: "\(service.streak) day\(service.streak == 1 ? "" : "s")")
                    LabeledContent("Prompts answered", value: "\(service.totalCompleted)")
                }

                Section("New song defaults") {
                    Picker("Genre", selection: $defaultGenre) {
                        ForEach(Genre.allCases) { Text($0.displayName).tag($0.rawValue) }
                    }
                    NavigationLink {
                        TuningPickerView(selection: $defaultTuning)
                    } label: {
                        LabeledContent("Tuning", value: defaultTuning.name)
                    }
                }

                Section("Library") {
                    LabeledContent("Songs", value: "\(songs.count)")
                    LabeledContent("Takes", value: "\(takes.count)")
                    LabeledContent("Finished", value: "\(songs.filter { $0.status == .finished }.count)")
                    LabeledContent("Words written", value: "\(songs.reduce(0) { $0 + $1.wordCount })")
                }

                Section {
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                } footer: {
                    Text("Recordings live in the app's Documents folder and appear in the Files app under Cadence.")
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                defaultTuning = TuningStore.shared.tuning(id: defaultTuningID) ?? .standard
            }
            .onChange(of: defaultTuning) { _, t in defaultTuningID = t.id }
        }
    }
}
