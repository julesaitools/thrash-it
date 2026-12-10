import Foundation
import Photos

/// Everything that talks to the photo library.
enum PhotoLibrary {
    /// Videos up to 5 seconds (with a little tolerance, a "5 sec" clip is often 5.2s).
    static let maxVideoDuration: TimeInterval = 5.49

    // MARK: - Building the deck

    /// All photos (incl. screenshots, Live Photos, bursts) and short videos that have not been reviewed yet.
    /// Bursts are represented by their key photo here; `expandBursts` fills in the members later.
    static func buildCards(excluding reviewed: Set<String>, groupGap: TimeInterval) -> [SwipeCard] {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(
            format: "mediaType == %@ OR (mediaType == %@ AND duration <= %@)",
            NSNumber(value: PHAssetMediaType.image.rawValue),
            NSNumber(value: PHAssetMediaType.video.rawValue),
            NSNumber(value: maxVideoDuration)
        )
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]

        let result = PHAsset.fetchAssets(with: options)
        var byID: [String: PHAsset] = [:]
        var items: [MediaItem] = []
        byID.reserveCapacity(result.count)
        items.reserveCapacity(result.count)

        result.enumerateObjects { asset, _, _ in
            let id = asset.localIdentifier
            guard !reviewed.contains(id) else { return }
            byID[id] = asset
            items.append(MediaItem(
                id: id,
                date: asset.creationDate,
                isScreenshot: asset.mediaSubtypes.contains(.photoScreenshot),
                isVideo: asset.mediaType == .video,
                burstID: asset.representsBurst ? asset.burstIdentifier : nil
            ))
        }

        var cards: [SwipeCard] = []
        for cluster in Grouping.clusters(items, maxGap: groupGap) {
            let assets = cluster.compactMap { byID[$0.id] }
            guard let first = assets.first else { continue }

            if assets.count > 1 {
                let preferred = assets.firstIndex(where: \.isFavorite) ?? 0
                cards.append(SwipeCard(assets: assets, kind: .similar, preferredIndex: preferred))
            } else if first.mediaType == .video {
                cards.append(SwipeCard(assets: [first], kind: .video))
            } else if first.representsBurst {
                cards.append(SwipeCard(assets: [first], kind: .burst))
            } else {
                cards.append(SwipeCard(assets: [first], kind: .photo))
            }
        }
        return cards
    }

    /// Replaces burst placeholders by a card holding every (unreviewed) photo of the burst.
    static func expandBursts(_ cards: [SwipeCard], excluding reviewed: Set<String>) -> [SwipeCard] {
        cards.map { card -> SwipeCard in
            guard card.kind == .burst, let burstID = card.primary.burstIdentifier else { return card }

            let options = PHFetchOptions()
            options.includeAllBurstAssets = true
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
            let result = PHAsset.fetchAssets(withBurstIdentifier: burstID, options: options)

            var members: [PHAsset] = []
            result.enumerateObjects { asset, _, _ in
                if !reviewed.contains(asset.localIdentifier) { members.append(asset) }
            }
            guard members.count > 1 else { return SwipeCard(assets: [card.primary], kind: .photo) }

            let preferred = members.firstIndex { $0.burstSelectionTypes.contains(.userPick) }
                ?? members.firstIndex { $0.burstSelectionTypes.contains(.autoPick) }
                ?? members.firstIndex { $0.localIdentifier == card.primary.localIdentifier }
                ?? 0
            return SwipeCard(assets: members, kind: .burst, preferredIndex: preferred)
        }
    }

    // MARK: - Lookups

    /// Assets for the given identifiers, in the same order as the identifiers.
    static func assets(withIdentifiers ids: [String]) -> [PHAsset] {
        guard !ids.isEmpty else { return [] }
        let options = PHFetchOptions()
        options.includeAllBurstAssets = true
        options.includeHiddenAssets = true
        let result = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: options)
        var byID: [String: PHAsset] = [:]
        result.enumerateObjects { asset, _, _ in byID[asset.localIdentifier] = asset }
        return ids.compactMap { byID[$0] }
    }

    static func existingIdentifiers(_ ids: [String]) -> Set<String> {
        Set(assets(withIdentifiers: ids).map(\.localIdentifier))
    }

    /// Best-effort size on disk of the original file(s).
    static func fileSize(of asset: PHAsset) -> Int64 {
        PHAssetResource.assetResources(for: asset).reduce(Int64(0)) { total, resource in
            // `fileSize` is not public API; check before asking to avoid an exception if it ever disappears.
            guard resource.responds(to: Selector(("fileSize"))),
                  let size = resource.value(forKey: "fileSize") as? NSNumber else { return total }
            return total + size.int64Value
        }
    }

    // MARK: - Deleting

    /// Moves the photos to "Recently Deleted" (the standard iOS deletion: restorable for 30 days).
    /// iOS shows one confirmation prompt for the whole batch.
    static func deleteAssets(withIdentifiers ids: [String]) async throws -> (count: Int, bytes: Int64) {
        let assets = assets(withIdentifiers: ids)
        guard !assets.isEmpty else { return (0, 0) }
        let bytes = assets.reduce(Int64(0)) { $0 + fileSize(of: $1) }

        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        }
        return (assets.count, bytes)
    }

    static func isUserCancellation(_ error: Error) -> Bool {
        if let photosError = error as? PHPhotosError, photosError.code == .userCancelled { return true }
        let nsError = error as NSError
        return nsError.code == 3072 || (nsError.domain == NSCocoaErrorDomain && nsError.code == -1)
    }
}
