import Photos
import SwiftUI

/// "Kies de beste": compare near-identical photos at full size, mark the keeper(s), the rest goes.
struct GroupPickerView: View {
    let card: SwipeCard
    let onDecision: (Set<String>) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var index: Int
    @State private var keeping: Set<String>

    init(card: SwipeCard, onDecision: @escaping (Set<String>) -> Void) {
        self.card = card
        self.onDecision = onDecision
        _index = State(initialValue: card.preferredIndex)
        _keeping = State(initialValue: [card.primary.localIdentifier])
    }

    private var currentAsset: PHAsset { card.assets[index] }
    private var isCurrentKept: Bool { keeping.contains(currentAsset.localIdentifier) }
    private var deleteCount: Int { card.assets.count - keeping.count }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                pager
                thumbnailStrip
                footer
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle(card.kind == .burst ? "Burst: kies de beste" : "Kies de beste")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color.black, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Alles bewaren", systemImage: "heart.fill") {
                            keeping = Set(card.assetIDs)
                        }
                        Button("Niets bewaren", systemImage: "trash", role: .destructive) {
                            keeping = []
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var pager: some View {
        TabView(selection: $index) {
            ForEach(Array(card.assets.enumerated()), id: \.element.localIdentifier) { offset, asset in
                ZoomableAssetView(asset: asset)
                    .tag(offset)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .overlay(alignment: .topLeading) {
            Text("\(index + 1) van \(card.assets.count)")
                .font(.rounded(.footnote))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(12)
        }
        .overlay(alignment: .bottomTrailing) {
            Button {
                toggle(currentAsset)
            } label: {
                Label(isCurrentKept ? "Bewaren" : "Weg", systemImage: isCurrentKept ? "heart.fill" : "xmark")
                    .font(.rounded(.headline))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(isCurrentKept ? Theme.keep : Theme.trash, in: Capsule())
                    .shadow(radius: 6)
            }
            .padding(14)
            .animation(.spring(response: 0.25), value: isCurrentKept)
        }
    }

    private var thumbnailStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(card.assets.enumerated()), id: \.element.localIdentifier) { offset, asset in
                        let kept = keeping.contains(asset.localIdentifier)
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { index = offset }
                        } label: {
                            AssetThumbnail(asset: asset, pixelSide: 180)
                                .frame(width: 64, height: 64)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .opacity(kept ? 1 : 0.45)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(offset == index ? Color.white : .clear, lineWidth: 3)
                                )
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: kept ? "heart.circle.fill" : "xmark.circle.fill")
                                        .font(.system(size: 20))
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, kept ? Theme.keep : Theme.trash)
                                        .offset(x: 6, y: -6)
                                }
                        }
                        .id(offset)
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal)
            }
            .onChange(of: index) { _, newValue in
                withAnimation { proxy.scrollTo(newValue, anchor: .center) }
            }
            .onAppear { proxy.scrollTo(index, anchor: .center) }
        }
        .frame(height: 80)
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Text("Swipe om te vergelijken, knijp of dubbeltik om in te zoomen.\nTik op de knop om een foto te bewaren of weg te doen.")
                .font(.rounded(.footnote, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.6))

            Button {
                onDecision(keeping)
                dismiss()
            } label: {
                Text(primaryTitle)
            }
            .buttonStyle(ChunkyButtonStyle(color: keeping.isEmpty ? Theme.trash : Theme.keep))
            .padding(.horizontal)
        }
        .padding(.bottom, 8)
    }

    private var primaryTitle: String {
        if keeping.isEmpty { return "Gooi alle \(card.assets.count) weg" }
        if deleteCount == 0 { return "Bewaar alle \(card.assets.count)" }
        return "Bewaar \(keeping.count), gooi \(deleteCount) weg"
    }

    private func toggle(_ asset: PHAsset) {
        Haptics.selection()
        let id = asset.localIdentifier
        if keeping.contains(id) {
            keeping.remove(id)
        } else {
            keeping.insert(id)
        }
    }
}
