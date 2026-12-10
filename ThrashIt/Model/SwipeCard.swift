import Foundation
import Photos

/// One card in the swipe deck. Usually a single photo or video, but it can also
/// be a series of near-identical photos (or a burst) from which you pick the best.
struct SwipeCard: Identifiable, Hashable {
    enum Kind: Hashable {
        case photo
        case video
        /// Several photos taken within a few seconds of each other.
        case similar
        /// An iPhone burst (hold-the-shutter series).
        case burst
    }

    let id: String
    let assets: [PHAsset]
    let kind: Kind
    /// The member that is pre-selected as "the best one".
    let preferredIndex: Int

    init(assets: [PHAsset], kind: Kind, preferredIndex: Int = 0) {
        precondition(!assets.isEmpty, "A card needs at least one asset")
        self.id = assets[0].localIdentifier
        self.assets = assets
        self.kind = kind
        self.preferredIndex = min(max(preferredIndex, 0), assets.count - 1)
    }

    var isGroup: Bool { assets.count > 1 }
    var primary: PHAsset { assets[preferredIndex] }
    var assetIDs: [String] { assets.map(\.localIdentifier) }

    static func == (lhs: SwipeCard, rhs: SwipeCard) -> Bool { lhs.id == rhs.id && lhs.assets.count == rhs.assets.count }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// What the user decided for one card. Kept in a stack so it can be undone.
struct SwipeDecision {
    let card: SwipeCard
    let kept: [String]
    let deleted: [String]
}

enum SessionOrder: String, CaseIterable, Identifiable {
    case newestFirst
    case oldestFirst
    case random

    var id: String { rawValue }

    var label: String {
        switch self {
        case .newestFirst: return "Nieuwste eerst"
        case .oldestFirst: return "Oudste eerst"
        case .random: return "Willekeurig"
        }
    }
}
