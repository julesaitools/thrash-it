import AVFoundation
import Photos
import SwiftUI

/// Large photo, fitted, on a blurred copy of itself (no ugly black bars).
struct AssetPhotoView: View {
    let asset: PHAsset
    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .blur(radius: 28)
                        .opacity(0.55)
                        .clipped()
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geo.size.width, height: geo.size.height)
                } else {
                    ProgressView().tint(.white)
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .task(id: asset.localIdentifier) {
                let side = max(geo.size.width, geo.size.height, 400) * displayScale
                for await loaded in MediaLoader.images(for: asset, targetSize: CGSize(width: side, height: side)) {
                    image = loaded
                }
            }
        }
        .background(Color.black)
    }
}

/// Square, cropped thumbnail for grids and strips.
struct AssetThumbnail: View {
    let asset: PHAsset
    var pixelSide: CGFloat = 300
    @State private var image: UIImage?

    var body: some View {
        Color.gray.opacity(0.2)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipped()
            .task(id: asset.localIdentifier) {
                for await loaded in MediaLoader.images(for: asset,
                                                       targetSize: CGSize(width: pixelSide, height: pixelSide),
                                                       contentMode: .aspectFill) {
                    image = loaded
                }
            }
    }
}

/// Fixed-size preview for long-press context menus.
struct AssetPreview: View {
    let asset: PHAsset
    @State private var image: UIImage?

    private var size: CGSize {
        let width: CGFloat = 340
        let ratio = asset.pixelWidth > 0 ? CGFloat(asset.pixelHeight) / CGFloat(asset.pixelWidth) : 1
        return CGSize(width: width, height: min(width * ratio, 520))
    }

    var body: some View {
        ZStack {
            Color.black
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                ProgressView().tint(.white)
            }
        }
        .frame(width: size.width, height: size.height)
        .task(id: asset.localIdentifier) {
            for await loaded in MediaLoader.images(for: asset, targetSize: CGSize(width: 1200, height: 1200)) {
                image = loaded
            }
        }
    }
}

/// Pinch / double-tap zoomable photo (for comparing near-identical shots).
struct ZoomableAssetView: View {
    let asset: PHAsset
    @State private var image: UIImage?

    var body: some View {
        ZoomableImage(image: image)
            .overlay {
                if image == nil { ProgressView().tint(.white) }
            }
            .background(Color.black)
            .task(id: asset.localIdentifier) {
                for await loaded in MediaLoader.images(for: asset, targetSize: CGSize(width: 2400, height: 2400)) {
                    image = loaded
                }
            }
    }
}

struct ZoomableImage: UIViewRepresentable {
    let image: UIImage?

    func makeUIView(context: Context) -> ZoomScrollView { ZoomScrollView() }

    func updateUIView(_ view: ZoomScrollView, context: Context) {
        view.setImage(image)
    }
}

final class ZoomScrollView: UIScrollView, UIScrollViewDelegate {
    private let imageView = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 6
        bouncesZoom = true
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        backgroundColor = .clear
        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func setImage(_ image: UIImage?) {
        guard imageView.image !== image else { return }
        imageView.image = image
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if zoomScale == minimumZoomScale {
            imageView.frame = bounds
            contentSize = bounds.size
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if zoomScale > minimumZoomScale {
            setZoomScale(minimumZoomScale, animated: true)
        } else {
            let point = gesture.location(in: imageView)
            let scale: CGFloat = 2.5
            let size = CGSize(width: bounds.width / scale, height: bounds.height / scale)
            zoom(to: CGRect(origin: CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2), size: size),
                 animated: true)
        }
    }
}

// MARK: - Video

/// Short video, looping. Muted by default; tap the speaker to hear it.
struct AssetVideoView: View {
    let asset: PHAsset
    let isActive: Bool
    @State private var item: AVPlayerItem?
    @State private var isMuted = true

    var body: some View {
        ZStack(alignment: .topLeading) {
            AssetPhotoView(asset: asset)
            if let item {
                LoopingPlayerView(item: item, isPlaying: isActive, isMuted: isMuted)
            }
            if isActive {
                Button {
                    isMuted.toggle()
                } label: {
                    Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                        .environment(\.colorScheme, .dark)
                }
                .padding(14)
            }
        }
        .task(id: asset.localIdentifier) {
            item = await MediaLoader.playerItem(for: asset)
        }
    }
}

struct LoopingPlayerView: UIViewRepresentable {
    let item: AVPlayerItem
    let isPlaying: Bool
    let isMuted: Bool

    func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.configure(with: item)
        return view
    }

    func updateUIView(_ view: PlayerContainerView, context: Context) {
        view.player.isMuted = isMuted
        if isPlaying {
            view.player.play()
        } else {
            view.player.pause()
        }
    }

    static func dismantleUIView(_ view: PlayerContainerView, coordinator: ()) {
        view.player.pause()
        view.looper = nil
    }
}

final class PlayerContainerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    let player = AVQueuePlayer()
    var looper: AVPlayerLooper?

    private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

    func configure(with item: AVPlayerItem) {
        backgroundColor = .clear
        player.isMuted = true
        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspect
        looper = AVPlayerLooper(player: player, templateItem: item)
    }
}
