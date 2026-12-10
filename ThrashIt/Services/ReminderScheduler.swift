import Foundation
import UserNotifications

/// Daily nudge, the streak-app way: one notification per day at the chosen time,
/// skipped for today once today's session is done.
enum ReminderScheduler {
    private static let prefix = "app.thrashit.reminder."

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func reschedule(enabled: Bool, minutesAfterMidnight: Int, doneToday: Bool, streak: Int) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ours = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        guard enabled else { return }

        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)

        for offset in 0..<14 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: startOfToday),
                  let fireDate = calendar.date(bySettingHour: minutesAfterMidnight / 60,
                                               minute: minutesAfterMidnight % 60,
                                               second: 0,
                                               of: day),
                  fireDate > now else { continue }
            if offset == 0 && doneToday { continue }

            let content = UNMutableNotificationContent()
            if offset == 0 && streak > 0 {
                content.title = "Je reeks van \(streak) \(streak == 1 ? "dag" : "dagen") staat op het spel 🔥"
                content.body = "Even 2 minuutjes swipen en je reeks blijft staan."
            } else if offset == 1 && doneToday && streak > 0 {
                content.title = "Houd je reeks vast 🔥"
                content.body = "Dag \(streak + 1) wacht op je. 30 foto's, links weg, rechts bewaren."
            } else {
                content.title = "Tijd om op te ruimen 🧹"
                content.body = "Je dagelijkse sessie staat klaar. Links weg, rechts bewaren."
            }
            content.sound = .default

            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: prefix + "\(offset)", content: content, trigger: trigger)
            try? await center.add(request)
        }
    }
}
