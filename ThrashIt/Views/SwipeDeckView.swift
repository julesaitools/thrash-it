import Photos
import SwiftUI

struct SwipeDeckView: View {
    @Bindable var session: SessionModel

    @State private var offset: CGSize = .zero
    @State private var isFlying = false
    @State private var pastThreshold = false
    @State private var showStopConfirm = false
    @State private var zoomTarget: ZoomTarget?

    private let threshold: CGFloat = 110

    private enum Direction { case keep, trash }

    var body: some View {
        VStack(spacing: 18) {
            topBar
            deck
            actionButtons
        }
        .padding(.bottom, 8)
        .sheet(item: $session.groupToResolve) { card in
            GroupPickerView(card: card) { keeping in
                session.resolveGroup(card, keeping: keeping)
                Haptics.swipe(keep: !keeping.isEmpty)
            }
        }
        .fullScreenCover(item: $zoomTarget) { target in
            ZoomViewer(asset: target.asset)
        }
        .confirmationDialog("Sessie stoppen?", isPresented: $showStopConfirm, titleVisibility: .visible) {
            Button("Stoppen en afronden") { session.finishSwiping() }
            Button("Doorgaan", role: .cancel) {}
        } message: {
            Text("Alles wat je al geswiped hebt blijft bewaard. Alleen een volledige sessie telt mee voor je reeks.")
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 14) {
            Button {
                if session.decidedCount == 0 {
                    session.finishSwiping()
                } else {
                    showStopConfirm = true
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: 36, height: 36)
            }

            ProgressBar(progress: session.totalCards == 0 ? 0 : Double(session.decidedCount) / Double(session.totalCards))

            Text("\(session.decidedCount)/\(session.totalCards)")
                .font(.rounded(.subheadline))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.8))
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    // MARK: - Deck

    private var deck: some View {
        ZStack {
            if session.isDeckEmpty {
                deckDone
            }
            let visible = Array(session.cards.prefix(2))
            ForEach(visible) { card in
                let isTop = card.id == visible.first?.id
                SwipeCardView(card: card,
                              isTop: isTop,
                              dragX: isTop ? offset.width : 0,
                              threshold: threshold)
                    .scaleEffect(isTop ? 1 : 0.93 + 0.07 * min(abs(offset.width) / threshold, 1))
                    .offset(isTop ? offset : .zero)
                    .rotationEffect(.degrees(isTop ? Double(offset.width / 18) : 0), anchor: .bottom)
                    .zIndex(isTop ? 1 : 0)
                    .allowsHitTesting(isTop)
                    .onTapGesture { tapped(card) }
                    .gesture(drag(for: card), including: isTop ? .all : .none)
            }
        }
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity)
    }

    private var deckDone: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 72))
                .foregroundStyle(Theme.keep)
                .symbolEffect(.bounce, value: session.isDeckEmpty)
            Text("Dat waren ze!")
                .font(.rounded(.largeTitle, weight: .heavy))
                .foregroundStyle(.white)
            Text("Laatste keuze verkeerd? Gebruik ↩︎ hieronder.\nAnders: bekijk nog even wat er weggaat.")
                .font(.rounded(.body, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.75))
            Button("Verder") { session.finishSwiping() }
                .buttonStyle(ChunkyButtonStyle(color: Theme.keep))
                .padding(.horizontal, 40)
                .padding(.top, 8)
        }
        .padding()
    }

    // MARK: - Buttons

    private var actionButtons: some View {
        HStack(spacing: 28) {
            Button {
                if let card = session.cards.first { decide(.trash, card) }
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(CircleIconButtonStyle(color: Theme.trash))
            .accessibilityLabel("Weggooien")

            Button {
                undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(CircleIconButtonStyle(color: Theme.flame, size: 50))
            .opacity(session.canUndo ? 1 : 0.35)
            .disabled(!session.canUndo)
            .accessibilityLabel("Ongedaan maken")

            Button {
                if let card = session.cards.first { decide(.keep, card) }
            } label: {
                Image(systemName: session.cards.first?.isGroup == true ? "rectangle.stack.fill" : "heart.fill")
            }
            .buttonStyle(CircleIconButtonStyle(color: Theme.keep))
            .accessibilityLabel(session.cards.first?.isGroup == true ? "Kies de beste" : "Bewaren")
        }
        .disabled(isFlying)
        .opacity(session.isDeckEmpty ? 0.6 : 1)
    }

    // MARK: - Gestures

    private func drag(for card: SwipeCard) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard !isFlying else { return }
                offset = value.translation
                let beyond = abs(value.translation.width) > threshold
                if beyond != pastThreshold {
                    pastThreshold = beyond
                    if beyond { Haptics.threshold() }
                }
            }
            .onEnded { value in
                guard !isFlying else { return }
                pastThreshold = false
                let flung = value.predictedEndTranslation.width
                if value.translation.width > threshold || (flung > threshold * 3 && value.translation.width > 30) {
                    decide(.keep, card)
                } else if value.translation.width < -threshold || (flung < -threshold * 3 && value.translation.width < -30) {
                    decide(.trash, card)
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { offset = .zero }
                }
            }
    }

    private func tapped(_ card: SwipeCard) {
        guard !isFlying else { return }
        if card.isGroup {
            Haptics.selection()
            session.groupToResolve = card
        } else if card.primary.mediaType == .image {
            zoomTarget = ZoomTarget(asset: card.primary)
        }
    }

    private func decide(_ direction: Direction, _ card: SwipeCard) {
        guard !isFlying else { return }

        // Swiping a series to the right opens the "pick the best one" screen.
        if direction == .keep && card.isGroup {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { offset = .zero }
            Haptics.selection()
            session.groupToResolve = card
            return
        }

        isFlying = true
        Haptics.swipe(keep: direction == .keep)
        withAnimation(.easeIn(duration: 0.22)) {
            offset = CGSize(width: direction == .keep ? 650 : -650, height: offset.height + 40)
        } completion: {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                if direction == .keep {
                    session.keep(card)
                } else {
                    session.trash(card)
                }
                offset = .zero
            }
            isFlying = false
        }
    }

    private func undo() {
        guard !isFlying, let decision = session.history.last else { return }
        Haptics.selection()
        let fromRight = decision.deleted.isEmpty
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            session.undo()
            offset = CGSize(width: fromRight ? 650 : -650, height: 0)
        }
        DispatchQueue.main.async {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { offset = .zero }
        }
    }
}

struct ProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.15))
                Capsule()
                    .fill(Theme.keep)
                    .frame(width: max(14, geo.size.width * progress))
                    .overlay(alignment: .top) {
                        Capsule().fill(.white.opacity(0.35)).frame(height: 4).padding(.horizontal, 6).padding(.top, 3)
                    }
            }
        }
        .frame(height: 16)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: progress)
    }
}

/// Fullscreen, zoomable view of one photo (tap a card to see it big).
struct ZoomViewer: View {
    let asset: PHAsset
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            ZoomableAssetView(asset: asset)
                .ignoresSafeArea()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
                    .environment(\.colorScheme, .dark)
            }
            .padding()
        }
    }
}

struct ZoomTarget: Identifiable {
    let asset: PHAsset
    var id: String { asset.localIdentifier }
}
