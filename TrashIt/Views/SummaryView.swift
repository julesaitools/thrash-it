import SwiftUI

struct SummaryView: View {
    @Bindable var session: SessionModel
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer()

            Image(systemName: session.countedForStreak ? "flame.fill" : "hand.thumbsup.fill")
                .font(.system(size: 96))
                .foregroundStyle(session.countedForStreak ? Theme.flame : Theme.accent)
                .symbolEffect(.bounce, value: appeared)
                .scaleEffect(appeared ? 1 : 0.4)
                .opacity(appeared ? 1 : 0)

            VStack(spacing: 6) {
                Text(title)
                    .font(.rounded(.largeTitle, weight: .heavy))
                if session.streak > 0 {
                    Text(session.streakExtended
                         ? "🔥 \(session.streak) \(session.streak == 1 ? "dag" : "dagen") op rij!"
                         : "Reeks: \(session.streak) \(session.streak == 1 ? "dag" : "dagen")")
                        .font(.rounded(.title3, weight: .semibold))
                        .foregroundStyle(Theme.flame)
                }
            }
            .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                StatTile(value: "\(session.keptCount)", label: "Bewaard", color: Theme.keep)
                StatTile(value: "\(deletedCount)", label: "Weg", color: Theme.trash)
                StatTile(value: freedBytes, label: "Opgeruimd", color: Theme.accent)
            }
            .padding(.horizontal)

            outcomeMessage
                .padding(.horizontal)

            Spacer()

            VStack(spacing: 10) {
                if app.remainingCount != 0 {
                    Button {
                        Task { await app.startSession() }
                    } label: {
                        if app.isPreparingSession {
                            ProgressView().tint(.white)
                        } else {
                            Text("Nog een sessie")
                        }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: Theme.keep))
                }

                Button("Klaar") { app.closeSession() }
                    .buttonStyle(ChunkyButtonStyle(color: Color(.systemGray5), foreground: .primary))
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.1)) { appeared = true }
        }
    }

    private var title: String {
        switch session.outcome ?? .nothingToDelete {
        case .cancelled: return "Bijna klaar"
        case .failed: return "Oeps"
        default: return session.countedForStreak ? "Sessie voltooid!" : "Goed bezig!"
        }
    }

    private var deletedCount: Int {
        if case .deleted(let count, _)? = session.outcome { return count }
        return 0
    }

    private var freedBytes: String {
        if case .deleted(_, let bytes)? = session.outcome, bytes > 0 { return bytes.formattedBytes }
        return "–"
    }

    @ViewBuilder
    private var outcomeMessage: some View {
        switch session.outcome ?? .nothingToDelete {
        case .deleted:
            VStack(spacing: 8) {
                Text("Vergissing gemaakt? Alles staat nog 30 dagen in ‘Recent verwijderd’ in de Foto's-app.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button("Open Foto's") {
                    if let url = URL(string: "photos-redirect://") { openURL(url) }
                }
                .font(.rounded(.subheadline))
            }
            .font(.rounded(.subheadline, weight: .medium))
        case .cancelled:
            VStack(spacing: 10) {
                Text("Het verwijderen is geannuleerd. Je keuzes zijn bewaard en de foto's staan klaar voor later.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button("Toch verwijderen") {
                    Task { await session.commitDeletions() }
                }
                .font(.rounded(.headline))
                .foregroundStyle(Theme.trash)
            }
            .font(.rounded(.subheadline, weight: .medium))
        case .failed(let message):
            VStack(spacing: 10) {
                Text("Verwijderen lukte niet: \(message)")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button("Opnieuw proberen") {
                    Task { await session.commitDeletions() }
                }
                .font(.rounded(.headline))
            }
            .font(.rounded(.subheadline, weight: .medium))
        case .nothingToDelete:
            EmptyView()
        }
    }
}

struct StatTile: View {
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.rounded(.title2, weight: .heavy))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.rounded(.caption, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color(.systemGray4), lineWidth: 2)
        )
    }
}
