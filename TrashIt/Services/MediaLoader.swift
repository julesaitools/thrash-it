import AVFoundation
import Photos
import UIKit

enum MediaLoader {
    static let imageManager = PHCachingImageManager()

    /// Streams a quick low-res image first and the sharp one after it (also downloads from iCloud if needed).
    static func images(for asset: PHAsset,
                       targetSize: CGSize,
                       contentMode: PHImageContentMode = .aspectFit) -> AsyncStream<UIImage> {
        AsyncStream { continuation in
            let options = PHImageRequestOptions()
            options.deliveryMode = .opportunistic
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = true

            let requestID = imageManager.requestImage(for: asset,
                                                      targetSize: targetSize,
                                                      contentMode: contentMode,
                                                      options: options) { image, info in
                if let image { continuation.yield(image) }
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                let isCancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
                let hasError = info?[PHImageErrorKey] != nil
                if !isDegraded || isCancelled || hasError {
                    continuation.finish()
                }
            }
            continuation.onTermination = { _ in
                imageManager.cancelImageRequest(requestID)
            }
        }
    }

    static func playerItem(for asset: PHAsset) async -> AVPlayerItem? {
        await withCheckedContinuation { continuation in
            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .automatic
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { item, _ in
                continuation.resume(returning: item)
            }
        }
    }
}
