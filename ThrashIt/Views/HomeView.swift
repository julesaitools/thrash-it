import Photos
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var app
    @State private var showSettings = false

    private var store: DecisionStore { app.store }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    streakCard
                    if !store.pendingDeletion.isEmpty {
                        pendingBanner
                    }
                    sessionCard
                    statsGrid
                    if app.authorization == .limited {
                        limitedAccessNote
                    }
                    Text("Weggegooide foto's gaan naar ‘Recent verwijderd’ in de Foto's-app en zijn daar 30 dagen lang terug te zetten.")
                        .font(.rounded(.footnote, weight: .medium))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Thrash It")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                    .accessibilityLabel("Instellingen")
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .refreshable { await app.refreshRemaining() }
        }
        .task { await app.refreshRemaining() }
    }

    // MARK: - Streak

    private var streakCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(store.displayedStreak > 0 ? Theme.flame : Color(.systemGray3))
                    .symbolEffect(.bounce, value: store.displayedStreak)
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(store.displayedStreak)")
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .contentTransition(.numericText())
                    Text(store.displayedStreak == 1 ? "dag op rij" : "dagen op rij")
                        .font(.rounded(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if store.stats.bestStreak > 0 {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Record")
                            .font(.rounded(.caption, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text("\(store.stats.bestStreak)")
                            .font(.rounded(.title3, weight: .heavy))
                    }
                }
            }
            WeekRow(store: store)
        }
        .padding(18)
        .background(cardBackground)
    }

    // MARK: - Session

    private var sessionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if store.didSessionToday {
                Label("Dagdoel gehaald!", systemImage: "checkmark.circle.fill")
                    .font(.rounded(.title3, weight: .heavy))
                    .foregroundStyle(Theme.keep)
                Text("Lekker bezig. Zin in meer? Nog een sessie kan altijd.")
                    .font(.rounded(.subheadline, weight: .medium))
                    .foregroundStyle(.secondary)
            } else {
                Text("Je sessie van vandaag")
                    .font(.rounded(.title3, weight: .heavy))
                Text("\(AppSettings.sessionSize) foto's · ongeveer 2 minuten · links weg, rechts bewaren")
                    .font(.rounded(.subheadline, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            if app.remainingCount == 0 {
                Label("Alles bekeken! Nieuwe foto's verschijnen hier vanzelf.", systemImage: "party.popper.fill")
                    .font(.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            } else {
                Button {
                    Task { await app.startSession() }
                } label: {
                    if app.isPreparingSession {
                        ProgressView().tint(.white)
                    } else {
                        Text(store.didSessionToday ? "Nog een sessie" : "Start sessie")
                    }
                }
                .buttonStyle(ChunkyButtonStyle(color: Theme.keep))
                .disabled(app.isPreparingSession)
            }

            if let remaining = app.remainingCount, remaining > 0 {
                Text("Nog \(remaining.formatted()) te bekijken")
                    .font(.rounded(.footnote, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private var pendingBanner: some View {
        Button {
            app.openPendingReview()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "trash.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Theme.trash, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(store.pendingDeletion.count) wachten op verwijderen")
                        .font(.rounded(.headline))
                    Text("Tik om ze te bekijken en af te ronden")
                        .font(.rounded(.footnote, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(14)
            .background(cardBackground)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Stats

    private var statsGrid: some View {
        let stats = store.stats
        return VStack(alignment: .leading, spacing: 10) {
            Text("Totaal")
                .font(.rounded(.headline))
                .padding(.leading, 4)
            HStack(spacing: 10) {
                StatTile(value: stats.totalKept.formatted(), label: "Bewaard", color: Theme.keep)
                StatTile(value: stats.totalDeleted.formatted(), label: "Weg", color: Theme.trash)
                StatTile(value: stats.bytesFreed > 0 ? stats.bytesFreed.formattedBytes : "–", label: "Opgeruimd", color: Theme.accent)
            }
        }
        .padding(18)
        .background(cardBackground)
    }

    private var limitedAccessNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Beperkte toegang", systemImage: "exclamationmark.triangle.fill")
                .font(.rounded(.headline))
                .foregroundStyle(Theme.flame)
            Text("Je hebt de app maar toegang tot een deel van je foto's gegeven. Kies ‘Volledige toegang’ in Instellingen om door alles te swipen.")
                .font(.rounded(.footnote, weight: .medium))
                .foregroundStyle(.secondary)
            Button("Open Instellingen") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.rounded(.subheadline))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(cardBackground)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground))
    }
}

/// Seven dots for the current week; a filled flame on days with a full session.
struct WeekRow: View {
    let store: DecisionStore

    private var days: [Date] {
        var calendar = Calendar.current
        calendar.firstWeekday = 2 // week starts on Monday
        let today = calendar.startOfDay(for: Date())
        guard let week = calendar.dateInterval(of: .weekOfYear, for: today) else { return [today] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: week.start) }
    }

    var body: some View {
        HStack {
            ForEach(days, id: \.self) { day in
                let active = store.isActive(on: day)
                let isToday = Calendar.current.isDateInToday(day)
                VStack(spacing: 6) {
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.rounded(.caption, weight: .bold))
                        .foregroundStyle(isToday ? Color.primary : Color.secondary)
                    ZStack {
                        Circle()
                            .fill(active ? Theme.flame : Color(.systemGray5))
                            .frame(width: 32, height: 32)
                        if active {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .overlay(
                        Circle().strokeBorder(isToday ? Theme.flame : .clear, lineWidth: 2).padding(-3)
                    )
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}
