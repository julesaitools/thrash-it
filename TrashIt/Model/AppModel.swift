import Foundation
import Observation
import Photos

@Observable
@MainActor
final class AppModel {
    var authorization: PHAuthorizationStatus
    let store: DecisionStore

    var session: SessionModel?
    var isPreparingSession = false
    /// Number of cards still to review in the whole library (nil while counting).
    var remainingCount: Int?

    init() {
        authorization = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        store = DecisionStore()
    }

    var canReadLibrary: Bool { authorization == .authorized || authorization == .limited }

    // MARK: - Permissions

    func refreshAuthorization() {
        authorization = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    func requestAccess() async {
        authorization = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if canReadLibrary { await refreshRemaining() }
    }

    // MARK: - Sessions

    func refreshRemaining() async {
        guard canReadLibrary else { return }
        let reviewed = store.reviewedIdentifiers
        let gap = AppSettings.effectiveGroupGap
        let count = await Task.detached(priority: .utility) {
            PhotoLibrary.buildCards(excluding: reviewed, groupGap: gap).count
        }.value
        remainingCount = count
    }

    func startSession() async {
        guard canReadLibrary, !isPreparingSession else { return }
        isPreparingSession = true
        defer { isPreparingSession = false }

        let reviewed = store.reviewedIdentifiers
        let gap = AppSettings.effectiveGroupGap
        let order = AppSettings.order
        let size = AppSettings.sessionSize

        let cards = await Task.detached(priority: .userInitiated) { () -> (deck: [SwipeCard], remaining: Int) in
            var all = PhotoLibrary.buildCards(excluding: reviewed, groupGap: gap)
            switch order {
            case .newestFirst: all.reverse()
            case .oldestFirst: break
            case .random: all.shuffle()
            }
            let deck = PhotoLibrary.expandBursts(Array(all.prefix(size)), excluding: reviewed)
            return (deck, all.count)
        }.value

        remainingCount = cards.remaining

        if cards.deck.isEmpty {
            // Nothing new to swipe; still let the user finish a pending deletion.
            if !store.pendingDeletion.isEmpty { openPendingReview() }
            return
        }
        session = makeSession(cards: cards.deck, startInReview: false)
    }

    /// Opens the review screen for photos that were swiped away but not deleted yet.
    func openPendingReview() {
        session = makeSession(cards: [], startInReview: true)
    }

    func closeSession() {
        session = nil
    }

    private func makeSession(cards: [SwipeCard], startInReview: Bool) -> SessionModel {
        SessionModel(cards: cards, store: store, startInReview: startInReview) { [weak self] in
            guard let self else { return }
            self.rescheduleReminders()
            Task { await self.refreshRemaining() }
        }
    }

    // MARK: - Housekeeping

    func rescheduleReminders() {
        let enabled = AppSettings.reminderEnabled
        let minutes = AppSettings.reminderMinutes
        let doneToday = store.didSessionToday
        let streak = store.displayedStreak
        Task {
            await ReminderScheduler.reschedule(enabled: enabled,
                                               minutesAfterMidnight: minutes,
                                               doneToday: doneToday,
                                               streak: streak)
        }
    }

    /// After 30 days Recently Deleted is emptied. Photos that are still in the library by then
    /// were restored by the user, so we remember them as "keep" and never show them again.
    func performMaintenance() async {
        guard canReadLibrary else { return }
        let cutoff = Date().addingTimeInterval(-31 * 24 * 60 * 60)
        let expired = store.state.deleted.filter { $0.value < cutoff }.map(\.key)
        guard !expired.isEmpty else { return }
        let restored = await Task.detached(priority: .utility) {
            PhotoLibrary.existingIdentifiers(expired)
        }.value
        store.resolveExpiredDeletions(expired, restored: restored)
    }
}
