import Foundation

/// A lightweight, framework-free description of one library item, so the
/// grouping rules can be reasoned about (and tested) without PhotoKit.
struct MediaItem: Hashable {
    let id: String
    let date: Date?
    let isScreenshot: Bool
    let isVideo: Bool
    /// Set only for the representative photo of a burst.
    let burstID: String?
}

/// Finds "same moment" series: photos taken within a few seconds of each other.
///
/// Rules:
/// - Items must be sorted by date, oldest first.
/// - Two consecutive photos belong together when the gap between them is at most `maxGap`.
///   The chain can grow (A–B 2s, B–C 2s → A, B, C together).
/// - Screenshots, videos and bursts are never merged with neighbours
///   (bursts already are their own group; screenshots in a row are usually different content).
/// - A series is capped at `maxGroupSize` so a time-lapse-like run stays manageable.
enum Grouping {
    static func clusters(_ items: [MediaItem], maxGap: TimeInterval, maxGroupSize: Int = 25) -> [[MediaItem]] {
        var result: [[MediaItem]] = []
        var current: [MediaItem] = []

        for item in items {
            if maxGap > 0,
               let last = current.last,
               isGroupable(last), isGroupable(item),
               let previousDate = last.date, let date = item.date,
               date.timeIntervalSince(previousDate) >= 0,
               date.timeIntervalSince(previousDate) <= maxGap,
               current.count < maxGroupSize {
                current.append(item)
            } else {
                if !current.isEmpty { result.append(current) }
                current = [item]
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    static func isGroupable(_ item: MediaItem) -> Bool {
        !item.isScreenshot && !item.isVideo && item.burstID == nil
    }
}
