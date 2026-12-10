import SwiftUI

struct PermissionView: View {
    @Environment(AppModel.self) private var app
    let denied: Bool

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.trash)
                    .frame(width: 120, height: 150)
                    .rotationEffect(.degrees(-12))
                    .offset(x: -30)
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.keep)
                    .frame(width: 120, height: 150)
                    .rotationEffect(.degrees(10))
                    .offset(x: 30)
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 54, weight: .bold))
                    .foregroundStyle(.white)
            }
            .padding(.bottom, 12)

            Text("Ruim je foto's op,\nelke dag een beetje")
                .font(.rounded(.largeTitle, weight: .heavy))
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 12) {
                Label("Swipe links: weg. Swipe rechts: bewaren.", systemImage: "hand.draw.fill")
                Label("Sessies van 30 foto's, zo gedaan.", systemImage: "flame.fill")
                Label("Weg = ‘Recent verwijderd’. 30 dagen terug te halen.", systemImage: "arrow.uturn.backward.circle.fill")
            }
            .font(.rounded(.body, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal)

            Spacer()

            if denied {
                Text("De app heeft geen toegang tot je foto's. Zet het aan bij Instellingen › Thrash It › Foto's › Volledige toegang.")
                    .font(.rounded(.footnote, weight: .medium))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button("Open Instellingen") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(ChunkyButtonStyle(color: Theme.accent))
            } else {
                Button("Geef toegang tot foto's") {
                    Task { await app.requestAccess() }
                }
                .buttonStyle(ChunkyButtonStyle(color: Theme.keep))
                Text("Kies ‘Volledige toegang’ zodat je door alles kunt swipen.")
                    .font(.rounded(.footnote, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
    }
}
