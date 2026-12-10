import Foundation

/// Settings live in UserDefaults so SwiftUI's @AppStorage and the models read the same values.
enum AppSettings {
    enum Key {
        static let sessionSize = "sessionSize"
        static let order = "sessionOrder"
        static let groupingEnabled = "groupingEnabled"
        static let groupGap = "groupGapSeconds"
        static let reminderEnabled = "reminderEnabled"
        static let reminderMinutes = "reminderMinutes"
    }

    enum Default {
        static let sessionSize = 30
        static let order = SessionOrder.newestFirst
        static let groupingEnabled = true
        static let groupGap = 10.0
        static let reminderEnabled = false
        static let reminderMinutes = 20 * 60 // 20:00
    }

    static let sessionSizeOptions = [10, 20, 30, 50]

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            Key.sessionSize: Default.sessionSize,
            Key.order: Default.order.rawValue,
            Key.groupingEnabled: Default.groupingEnabled,
            Key.groupGap: Default.groupGap,
            Key.reminderEnabled: Default.reminderEnabled,
            Key.reminderMinutes: Default.reminderMinutes,
        ])
    }

    private static var defaults: UserDefaults { .standard }

    static var sessionSize: Int { max(1, defaults.integer(forKey: Key.sessionSize)) }
    static var order: SessionOrder { SessionOrder(rawValue: defaults.string(forKey: Key.order) ?? "") ?? Default.order }
    static var reminderEnabled: Bool { defaults.bool(forKey: Key.reminderEnabled) }
    static var reminderMinutes: Int { defaults.integer(forKey: Key.reminderMinutes) }

    /// The time window for "same moment" series; 0 means grouping is off.
    static var effectiveGroupGap: TimeInterval {
        defaults.bool(forKey: Key.groupingEnabled) ? defaults.double(forKey: Key.groupGap) : 0
    }
}
