import Photos
import SwiftUI

/// Last check before deleting: every photo that's about to go, big enough to see.
/// One tap rescues a photo; a mis-tap only affects that one photo (no "everything deselected").
struct ReviewView: View {
    @Bindable var session: SessionModel
    @State private var assets: [PHAsset] = []
    @State private var isLoading = true

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

    private var deleteCount: Int { assets.count - session.rescuedIDs.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Tik op een foto om hem tóch te bewaren. Houd ingedrukt om hem groot te zien.")
                        .font(.rounded(.subheadline, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)

                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(assets, id: \.localIdentifier) { asset in
                            cell(for: asset)
                        }
                    }
                }
                .padding(.vertical)
            }
            .overlay {
                if isLoading { ProgressView() }
            }
            .safeAreaInset(edge: .bottom) { bottomBar }
            .navigationTitle("Deze gaan weg")
            .navigationBarTitleDisplayMode(.large)
        }
        .task {
            let ids = session.reviewIDs
            let loaded = await Task.detached(priority: .userInitiated) {
                PhotoLibrary.assets(withIdentifiers: ids)
            }.value
            assets = loaded
            isLoading = false
        }
    }

    private func cell(for asset: PHAsset) -> some View {
        let rescued = session.rescuedIDs.contains(asset.localIdentifier)
        return Button {
            Haptics.selection()
            withAnimation(.easeInOut(duration: 0.15)) {
                session.toggleRescue(asset.localIdentifier)
            }
        } label: {
            AssetThumbnail(asset: asset)
                .overlay {
                    if rescued {
                        ZStack {
                            Theme.keep.opacity(0.45)
                            VStack(spacing: 4) {
                                Image(systemName: "heart.fill").font(.title2)
                                Text("Bewaard").font(.rounded(.caption))
                            }
                            .foregroundStyle(.white)
                        }
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if !rescued {
                        Image(systemName: "trash.circle.fill")
                            .font(.system(size: 22))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Theme.trash)
                            .padding(5)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if asset.mediaType == .video {
                        Image(systemName: "video.fill")
                            .font(.caption)
                            .foregroundStyle(.white)
                            .padding(6)
                            .shadow(radius: 2)
                    }
                }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(rescued ? "Toch weggooien" : "Bewaren", systemImage: rescued ? "trash" : "heart") {
                session.toggleRescue(asset.localIdentifier)
            }
        } preview: {
            AssetPreview(asset: asset)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 6) {
            Button {
                Task { await session.commitDeletions() }
            } label: {
                Text(deleteCount > 0 ? "Verwijder \(deleteCount) \(deleteCount == 1 ? "item" : "items")" : "Klaar")
            }
            .buttonStyle(ChunkyButtonStyle(color: deleteCount > 0 ? Theme.trash : Theme.keep))
            .disabled(isLoading)

            Text("Ze gaan naar ‘Recent verwijderd’ in Foto's en zijn daar nog 30 dagen terug te zetten.")
                .font(.rounded(.caption, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
        .padding(.top, 10)
        .background(.bar)
    }
}
