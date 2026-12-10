import Foundation
import Observation

/// One swipe session: a deck of cards, an undo stack, a review step and the final deletion.
@Observable
@MainActor
final class SessionModel: Identifiable {
    enum Phase: Equatable {
        case swiping
        case reviewing
        case committing
        case finished
    }

    enum DeletionOutcome: Equatable {
        case nothingToDelete
        case deleted(count: Int, bytes: Int64)
        case cancelled
        case failed(String)
    }

    let id = UUID()
    let totalCards: Int

    private(set) var cards: [SwipeCard]
    private(set) var history: [SwipeDecision] = []
    var phase: Phase
    /// Set when a series of similar photos needs the "pick the best" screen.
    var groupToResolve: SwipeCard?

    /// Identifiers shown on the review screen (snapshot of the deletion queue).
    private(set) var reviewIDs: [String] = []
    /// Photos rescued on the review screen.
    private(set) var rescuedIDs: Set<String> = []

    private(set) var outcome: DeletionOutcome?
    private(set) var countedForStreak = false
    private(set) var streakExtended = false

    private let store: DecisionStore
    private let onFinish: () -> Void
    private var hasRecorded = false

    init(cards: [SwipeCard], store: DecisionStore, startInReview: Bool = false, onFinish: @escaping () -> Void) {
        self.cards = cards
        self.totalCards = cards.count
        self.store = store
        self.onFinish = onFinish
        self.phase = .swiping
        if startInReview { enterReview() }
    }

    // MARK: - Derived

    var decidedCount: Int { history.count }
    var isDeckEmpty: Bool { cards.isEmpty }
    var canUndo: Bool { phase == .swiping && !history.isEmpty }
    var keptCount: Int { history.reduce(0) { $0 + $1.kept.count } + rescuedIDs.count }
    var pendingCount: Int { store.pendingDeletion.count }
    var streak: Int { store.displayedStreak }

    // MARK: - Swiping

    func keep(_ card: SwipeCard) {
        record(SwipeDecision(card: card, kept: card.assetIDs, deleted: []))
    }

    func trash(_ card: SwipeCard) {
        record(SwipeDecision(card: card, kept: [], deleted: card.assetIDs))
    }

    /// For a series: keep the chosen ones, throw away the rest.
    func resolveGroup(_ card: SwipeCard, keeping: Set<String>) {
        let ids = card.assetIDs
        record(SwipeDecision(card: card,
                             kept: ids.filter { keeping.contains($0) },
                             deleted: ids.filter { !keeping.contains($0) }))
    }

    private func record(_ decision: SwipeDecision) {
        guard phase == .swiping,
              let index = cards.firstIndex(where: { $0.id == decision.card.id }) else { return }
        cards.remove(at: index)
        store.markKept(decision.kept)
        store.queueDeletion(decision.deleted)
        history.append(decision)
    }

    @discardableResult
    func undo() -> SwipeDecision? {
        guard canUndo, let last = history.popLast() else { return nil }
        store.unmarkKept(last.kept)
        store.unqueueDeletion(last.deleted)
        cards.insert(last.card, at: 0)
        return last
    }

    // MARK: - Review & commit

    /// Stop swiping (deck done or user stopped early) and show what will be deleted.
    func finishSwiping() {
        if store.pendingDeletion.isEmpty {
            finish(with: .nothingToDelete)
        } else {
            enterReview()
        }
    }

    private func enterReview() {
        reviewIDs = store.pendingDeletion
        rescuedIDs = []
        phase = .reviewing
    }

    func toggleRescue(_ id: String) {
        if rescuedIDs.contains(id) {
            rescuedIDs.remove(id)
            store.unmarkKept([id])
            store.queueDeletion([id])
        } else {
            rescuedIDs.insert(id)
            store.unqueueDeletion([id])
            store.markKept([id])
        }
    }

    /// Hands the deletion queue to iOS. iOS asks for one confirmation, then the photos go to Recently Deleted.
    func commitDeletions() async {
        let ids = store.pendingDeletion
        guard !ids.isEmpty else {
            finish(with: .nothingToDelete)
            return
        }

        phase = .committing
        do {
            let result = try await PhotoLibrary.deleteAssets(withIdentifiers: ids)
            store.confirmDeleted(ids, count: result.count, bytes: result.bytes)
            Haptics.success()
            finish(with: .deleted(count: result.count, bytes: result.bytes))
        } catch {
            if PhotoLibrary.isUserCancellation(error) {
                finish(with: .cancelled)
            } else {
                finish(with: .failed(error.localizedDescription))
            }
        }
    }

    private func finish(with outcome: DeletionOutcome) {
        self.outcome = outcome
        if !hasRecorded {
            hasRecorded = true
            // A session counts for the streak when the whole deck was swiped.
            countedForStreak = totalCards > 0 && cards.isEmpty
            streakExtended = store.recordSession(kept: keptCount, countsForStreak: countedForStreak)
        }
        phase = .finished
        onFinish()
    }
}
