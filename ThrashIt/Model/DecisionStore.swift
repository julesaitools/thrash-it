import Foundation
import Observation

struct UsageStats: Codable {
    var totalKept = 0
    var totalDeleted = 0
    var bytesFreed: Int64 = 0
    var sessionsCompleted = 0
    var currentStreak = 0
    var bestStreak = 0
    var lastStreakDay: Date?
    /// Days (yyyy-MM-dd) on which a full session was done. Used for the week view.
    var activeDays: [String] = []

    init() {}

    // Tolerant decoding: new fields added later must not wipe existing data.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        totalKept = try c.decodeIfPresent(Int.self, forKey: .totalKept) ?? 0
        totalDeleted = try c.decodeIfPresent(Int.self, forKey: .totalDeleted) ?? 0
        bytesFreed = try c.decodeIfPresent(Int64.self, forKey: .bytesFreed) ?? 0
        sessionsCompleted = try c.decodeIfPresent(Int.self, forKey: .sessionsCompleted) ?? 0
        currentStreak = try c.decodeIfPresent(Int.self, forKey: .currentStreak) ?? 0
        bestStreak = try c.decodeIfPresent(Int.self, forKey: .bestStreak) ?? 0
        lastStreakDay = try c.decodeIfPresent(Date.self, forKey: .lastStreakDay)
        activeDays = try c.decodeIfPresent([String].self, forKey: .activeDays) ?? []
    }
}

struct PersistedState: Codable {
    var version = 1
    /// Photos marked "keep": never shown again. Kept indefinitely (no expiry).
    var kept: [String: Date] = [:]
    /// Photos that were moved to Recently Deleted, with the moment of deletion.
    var deleted: [String: Date] = [:]
    /// Swiped left but not yet handed to iOS for deletion (e.g. the user cancelled the system prompt).
    var pendingDeletion: [String] = []
    var stats = UsageStats()

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        kept = try c.decodeIfPresent([String: Date].self, forKey: .kept) ?? [:]
        deleted = try c.decodeIfPresent([String: Date].self, forKey: .deleted) ?? [:]
        pendingDeletion = try c.decodeIfPresent([String].self, forKey: .pendingDeletion) ?? []
        stats = try c.decodeIfPresent(UsageStats.self, forKey: .stats) ?? UsageStats()
    }
}

enum DayKey {
    static func key(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// Remembers every decision on disk (Application Support, included in the iPhone backup).
@Observable
@MainActor
final class DecisionStore {
    private(set) var state: PersistedState

    private let fileURL: URL
    private let saveQueue = DispatchQueue(label: "app.thrashit.store", qos: .utility)

    init(fileName: String = "decisions.json") {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent(fileName)

        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(PersistedState.self, from: data) {
            state = decoded
        } else {
            state = PersistedState()
        }
    }

    // MARK: - Queries

    /// Everything that should not appear in the deck again.
    var reviewedIdentifiers: Set<String> {
        var set = Set(state.kept.keys)
        set.formUnion(state.deleted.keys)
        set.formUnion(state.pendingDeletion)
        return set
    }

    var pendingDeletion: [String] { state.pendingDeletion }
    var stats: UsageStats { state.stats }
    var keptCount: Int { state.kept.count }

    var displayedStreak: Int {
        guard let last = state.stats.lastStreakDay else { return 0 }
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day],
                                           from: calendar.startOfDay(for: last),
                                           to: calendar.startOfDay(for: Date())).day ?? 0
        return days <= 1 ? state.stats.currentStreak : 0
    }

    var didSessionToday: Bool { isActive(on: Date()) }

    func isActive(on day: Date) -> Bool {
        state.stats.activeDays.contains(DayKey.key(for: day))
    }

    // MARK: - Decisions

    func markKept(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        let now = Date()
        for id in ids { state.kept[id] = now }
        save()
    }

    func unmarkKept(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        for id in ids { state.kept.removeValue(forKey: id) }
        save()
    }

    func queueDeletion(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        var seen = Set(state.pendingDeletion)
        for id in ids where seen.insert(id).inserted {
            state.pendingDeletion.append(id)
        }
        save()
    }

    func unqueueDeletion(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        let remove = Set(ids)
        state.pendingDeletion.removeAll { remove.contains($0) }
        save()
    }

    /// Called after iOS confirmed the deletion (the photos are now in Recently Deleted).
    func confirmDeleted(_ ids: [String], count: Int, bytes: Int64) {
        let now = Date()
        let done = Set(ids)
        state.pendingDeletion.removeAll { done.contains($0) }
        for id in ids { state.deleted[id] = now }
        state.stats.totalDeleted += count
        state.stats.bytesFreed += bytes
        save()
    }

    /// Records a session. Returns true when this extended the streak (first full session today).
    @discardableResult
    func recordSession(kept: Int, countsForStreak: Bool, now: Date = Date()) -> Bool {
        state.stats.totalKept += kept
        var extended = false

        if countsForStreak {
            state.stats.sessionsCompleted += 1
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: now)
            let lastDay = state.stats.lastStreakDay.map { calendar.startOfDay(for: $0) }

            if lastDay != today {
                let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
                if let lastDay, lastDay == yesterday {
                    state.stats.currentStreak += 1
                } else {
                    state.stats.currentStreak = 1
                }
                state.stats.lastStreakDay = today
                state.stats.bestStreak = max(state.stats.bestStreak, state.stats.currentStreak)
                extended = true
            }

            let key = DayKey.key(for: now)
            if !state.stats.activeDays.contains(key) {
                state.stats.activeDays.append(key)
                if state.stats.activeDays.count > 400 {
                    state.stats.activeDays.removeFirst(state.stats.activeDays.count - 400)
                }
            }
        }

        save()
        return extended
    }

    /// Photos that were deleted more than 30 days ago are either gone for good,
    /// or the user restored them from Recently Deleted. Restored ones count as "keep".
    func resolveExpiredDeletions(_ ids: [String], restored: Set<String>) {
        guard !ids.isEmpty else { return }
        let now = Date()
        for id in ids {
            state.deleted.removeValue(forKey: id)
            if restored.contains(id) { state.kept[id] = now }
        }
        save()
    }

    func resetKept() {
        state.kept.removeAll()
        save()
    }

    // MARK: - Persistence

    private func save() {
        let snapshot = state
        let url = fileURL
        saveQueue.async {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: [.atomic])
        }
    }
}
