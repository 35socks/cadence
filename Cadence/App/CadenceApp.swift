import SwiftUI
import SwiftData

@main
struct CadenceApp: App {
    @AppStorage("reminderEnabled") private var reminderEnabled = false
    @AppStorage("reminderHour") private var reminderHour = 9
    @AppStorage("reminderMinute") private var reminderMinute = 0

    var body: some Scene {
        WindowGroup {
            RootView()
                .onAppear {
                    AudioSession.configureForPlayback()
                    // Keep 30 days of prompt reminders queued.
                    if reminderEnabled { ReminderScheduler.schedule(hour: reminderHour, minute: reminderMinute) }
                }
        }
        .modelContainer(for: [Song.self, Take.self])
    }
}

enum AppTab: Hashable {
    case today, songs, capture, shapes, settings
}

@Observable
final class AppRouter {
    var tab: AppTab = .today
    var songPath: [Song] = []

    func open(_ song: Song) {
        tab = .songs
        songPath = [song]
    }
}

struct RootView: View {
    @State private var router = AppRouter()

    var body: some View {
        TabView(selection: $router.tab) {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max") }
                .tag(AppTab.today)
            SongsListView()
                .tabItem { Label("Songs", systemImage: "music.note.list") }
                .tag(AppTab.songs)
            CaptureView()
                .tabItem { Label("Capture", systemImage: "mic") }
                .tag(AppTab.capture)
            ShapesView()
                .tabItem { Label("Shapes", systemImage: "guitars") }
                .tag(AppTab.shapes)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(AppTab.settings)
        }
        .environment(router)
    }
}
