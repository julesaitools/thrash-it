import Photos
import SwiftUI

struct SwipeCardView: View {
    let card: SwipeCard
    let isTop: Bool
    /// Horizontal drag of the card; drives the BEWAREN / WEG stamps.
    let dragX: CGFloat
    let threshold: CGFloat

    var body: some View {
        ZStack(alignment: .bottom) {
            media
            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                .frame(height: card.isGroup ? 190 : 140)
                .allowsHitTesting(false)
            info
                .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(alignment: .topLeading) {
            stamp(card.isGroup ? "KIEZEN" : "BEWAREN", color: Theme.keep, angle: -14)
                .opacity(Double(max(0, min(1, dragX / threshold))))
                .padding(26)
        }
        .overlay(alignment: .topTrailing) {
            stamp(card.isGroup ? "ALLES WEG" : "WEG", color: Theme.trash, angle: 14)
                .opacity(Double(max(0, min(1, -dragX / threshold))))
                .padding(26)
        }
        .background {
            if card.isGroup {
                // Little "stack of photos" effect for series.
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .fill(Color.white.opacity(0.18))
                        .rotationEffect(.degrees(4))
                        .offset(x: 8, y: 6)
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .fill(Color.white.opacity(0.28))
                        .rotationEffect(.degrees(-3))
                        .offset(x: -6, y: 4)
                }
            }
        }
        .shadow(color: .black.opacity(isTop ? 0.35 : 0.15), radius: 14, y: 8)
    }

    @ViewBuilder
    private var media: some View {
        if card.primary.mediaType == .video {
            AssetVideoView(asset: card.primary, isActive: isTop)
        } else {
            AssetPhotoView(asset: card.primary)
        }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 10) {
            if card.isGroup {
                groupStrip
            }
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    if let date = card.primary.creationDate {
                        Text(date.formatted(.dateTime.day().month(.wide).year()))
                            .font(.rounded(.title3))
                        Text(date.formatted(.relative(presentation: .named)))
                            .font(.rounded(.subheadline, weight: .medium))
                            .opacity(0.8)
                    }
                }
                .foregroundStyle(.white)
                Spacer(minLength: 8)
                badges
            }
        }
    }

    private var groupStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(card.assets.prefix(6), id: \.localIdentifier) { asset in
                    AssetThumbnail(asset: asset, pixelSide: 120)
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white.opacity(0.7), lineWidth: 1))
                }
                if card.assets.count > 6 {
                    Text("+\(card.assets.count - 6)")
                        .font(.rounded(.footnote))
                        .foregroundStyle(.white)
                }
            }
            Label("Tik om de beste te kiezen", systemImage: "hand.tap.fill")
                .font(.rounded(.footnote, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
        }
    }

    @ViewBuilder
    private var badges: some View {
        let asset = card.primary
        VStack(alignment: .trailing, spacing: 6) {
            switch card.kind {
            case .burst:
                Badge(text: "Burst · \(card.assets.count)", systemImage: "square.stack.3d.down.right.fill")
            case .similar:
                Badge(text: "\(card.assets.count) bijna hetzelfde", systemImage: "square.on.square")
            case .video:
                Badge(text: "Video \(asset.duration.clockString)", systemImage: "video.fill")
            case .photo:
                EmptyView()
            }
            if asset.mediaSubtypes.contains(.photoScreenshot) {
                Badge(text: "Screenshot", systemImage: "camera.viewfinder")
            }
            if asset.mediaSubtypes.contains(.photoLive) {
                Badge(text: "Live", systemImage: "livephoto")
            }
            if asset.isFavorite {
                Badge(text: "Favoriet", systemImage: "heart.fill")
            }
        }
    }

    private func stamp(_ text: String, color: Color, angle: Double) -> some View {
        Text(text)
            .font(.system(size: 34, weight: .black, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(color, lineWidth: 4))
            .background(RoundedRectangle(cornerRadius: 10).fill(.black.opacity(0.25)))
            .rotationEffect(.degrees(angle))
    }
}
