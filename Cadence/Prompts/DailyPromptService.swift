import Foundation
import Observation
import UserNotifications

/// Tracks which days the user answered the daily prompt, and the streak.
@Observable
final class DailyPromptService {
    static let shared = DailyPromptService()

    private let key = "promptCompletions.v1"
    private(set) var completedDays: Set<String> = []

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private init() {
        if let list = UserDefaults.standard.array(forKey: key) as? [String] {
            completedDays = Set(list)
        }
    }

    var today: SongPrompt { PromptLibrary.prompt(for: Date()) }

    func isCompleted(_ date: Date = Date()) -> Bool {
        completedDays.contains(Self.formatter.string(from: date))
    }

    func markCompleted(_ date: Date = Date()) {
        completedDays.insert(Self.formatter.string(from: date))
        UserDefaults.standard.set(Array(completedDays), forKey: key)
    }

    var streak: Int {
        let cal = Calendar.current
        var day = Date()
        if !isCompleted(day) { day = cal.date(byAdding: .day, value: -1, to: day) ?? day }
        var count = 0
        while isCompleted(day) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    var totalCompleted: Int { completedDays.count }

    /// Last 7 days, oldest first, for the streak dots.
    var lastWeek: [(date: Date, done: Bool)] {
        let cal = Calendar.current
        return (0..<7).reversed().compactMap { (offset: Int) -> (date: Date, done: Bool)? in
            guard let d = cal.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            return (date: d, done: isCompleted(d))
        }
    }
}

enum ReminderScheduler {
    static let idPrefix = "cadence.daily."

    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Schedules the next 30 days individually so each notification shows that day's actual prompt.
    static func schedule(hour: Int, minute: Int) {
        let center = UNUserNotificationCenter.current()
        cancelAll()
        let cal = Calendar.current
        for offset in 0..<30 {
            guard let day = cal.date(byAdding: .day, value: offset, to: Date()) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: day)
            comps.hour = hour
            comps.minute = minute
            guard let fire = cal.date(from: comps), fire > Date() else { continue }
            let prompt = PromptLibrary.prompt(for: day)
            let content = UNMutableNotificationContent()
            content.title = "Today's song prompt"
            content.body = prompt.text
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: idPrefix + "\(offset)", content: content, trigger: trigger))
        }
    }

    static func cancelAll() {
        let ids = (0..<30).map { idPrefix + "\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}
