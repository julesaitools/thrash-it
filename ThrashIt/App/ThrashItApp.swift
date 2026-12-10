import AVFoundation
import SwiftUI

@main
struct ThrashItApp: App {
    @State private var app: AppModel

    init() {
        AppSettings.registerDefaults()
        // Short videos play without interrupting music, and respect the silent switch.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        _app = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch app.authorization {
            case .authorized, .limited:
                HomeView()
            case .notDetermined:
                PermissionView(denied: false)
            default:
                PermissionView(denied: true)
            }
        }
        .fullScreenCover(isPresented: sessionPresented) {
            if let session = app.session {
                SessionView(session: session)
                    .id(session.id)
                    .environment(app)
            }
        }
        .task {
            app.rescheduleReminders()
            await app.performMaintenance()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            app.refreshAuthorization()
            app.rescheduleReminders()
            Task { await app.performMaintenance() }
        }
    }

    private var sessionPresented: Binding<Bool> {
        Binding {
            app.session != nil
        } set: { presented in
            if !presented { app.closeSession() }
        }
    }
}

struct SessionView: View {
    @Bindable var session: SessionModel

    var body: some View {
        switch session.phase {
        case .swiping:
            SwipeDeckView(session: session)
                .background(Color.black.ignoresSafeArea())
                .preferredColorScheme(.dark)
        case .reviewing:
            ReviewView(session: session)
        case .committing:
            VStack(spacing: 16) {
                ProgressView()
                Text("Bezig met opruimen…")
                    .font(.rounded(.headline))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .finished:
            SummaryView(session: session)
        }
    }
}
