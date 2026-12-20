import DeviceActivity
import ManagedSettings
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var isAsking = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            content(now: context.date)
                .onChange(of: context.date) { _, now in model.tick(now) }
        }
        .background(.black)
        .sheet(isPresented: $isAsking) { UnlockSheet() }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let state = model.state
        if state.rules.apps.isEmpty {
            EmptyToday()
        } else {
            ScrollView {
                VStack(spacing: 44) {
                    hero(state, now)
                        .frame(height: 330)
                        .padding(.top, 36)
                    if let pending = state.pending { PendingNote(pending: pending) }
                    apps(state, now)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) { unlockBar(state, now) }
        }
    }

    @ViewBuilder
    private func hero(_ state: Snapshot, _ now: Date) -> some View {
        if let unlock = state.unlock, unlock.isWaiting(at: now) {
            let left = unlock.opensAt.timeIntervalSince(now)
            // The moon comes back while you wait.
            Hero(lit: 1 - left / Strictness.wait, title: Format.countdown(left),
                 note: "\(Format.clock(unlock.opensAt))-kor nyílik, hamarabb nem")
        } else if let unlock = state.unlock, unlock.isOpen(at: now) {
            let left = unlock.closesAt.timeIntervalSince(now)
            Hero(lit: left / Strictness.openFor, title: Format.countdown(left),
                 note: "Nyitva. Utána magától visszazár.")
        } else if let reason = state.globalReason(at: now) {
            Hero(lit: 0, title: "Zárva", note: note(reason, state.rules))
        } else {
            usage(state, now)
        }
    }

    private func note(_ reason: BlockReason, _ rules: Rules) -> String {
        switch reason {
        case .morning: "Reggel \(Format.clock(rules.morning.end))-ig"
        case .evening: "Este, \(Format.clock(rules.evening.end))-ig"
        case .total, .app: "Elfogyott a mai \(Format.minutes(rules.total)). Éjfélkor újraindul."
        }
    }

    @ViewBuilder
    private func usage(_ state: Snapshot, _ now: Date) -> some View {
        #if DEBUG && targetEnvironment(simulator)
        if model.isDemo { TodayHero(usedMinutes: Demo.usedMinutes, totalMinutes: state.rules.total) }
        #endif
        if !model.isDemo {
            UsageReport(tokens: Set(state.rules.apps.compactMap(\.token)), day: Calendar.current.startOfDay(for: now))
                .equatable()
        }
    }

    private func apps(_ state: Snapshot, _ now: Date) -> some View {
        VStack(spacing: 0) {
            ForEach(state.rules.apps) { app in
                let closed = state.reason(for: app, at: now) != nil
                HStack {
                    AppLabel(app: app).opacity(closed ? 0.45 : 1)
                    Spacer()
                    if closed {
                        Image(systemName: "lock.fill")
                            .font(.subheadline)
                            .accessibilityLabel("Zárva")
                    } else {
                        Text(app.limit.map(Format.minutes) ?? "Közös keret")
                            .monospacedDigit()
                            .foregroundStyle(Color.quiet)
                    }
                }
                .frame(minHeight: 56)
                if app.id != state.rules.apps.last?.id { Divider().overlay(Color.line) }
            }
        }
    }

    @ViewBuilder
    private func unlockBar(_ state: Snapshot, _ now: Date) -> some View {
        if state.unlock?.isWaiting(at: now) == true {
            Button("Mégsem kell") { withAnimation { model.cancelUnlock() } }
                .barStyle()
        } else if state.unlock == nil, !state.blockedApps(at: now).isEmpty {
            Button("Feloldás kérése") { isAsking = true }
                .barStyle()
        }
    }
}

private extension View {
    func barStyle() -> some View {
        font(.headline)
            .buttonStyle(.glass)
            .controlSize(.large)
            .padding(.bottom, 12)
    }
}

private struct Hero: View {
    let lit: Double
    let title: String
    let note: String

    var body: some View {
        VStack(spacing: 30) {
            Moon(lit: lit).frame(width: 208, height: 208)
            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 58, weight: .semibold))
                    .tracking(-1.6)
                    .monospacedDigit()
                Text(note).font(.subheadline).foregroundStyle(Color.quiet)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Equatable, so the one-second clock does not reload the report.
private struct UsageReport: View, @MainActor Equatable {
    let tokens: Set<ApplicationToken>
    let day: Date

    var body: some View {
        DeviceActivityReport(
            .init("today"),
            filter: DeviceActivityFilter(
                segment: .daily(during: DateInterval(start: day, duration: 86_400)),
                applications: tokens
            )
        )
    }
}

private struct PendingNote: View {
    let pending: PendingRules

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "hourglass")
            Text("A lazább szabályok \(Format.clock(pending.appliesAt))-kor lépnek életbe.")
                .font(.subheadline)
            Spacer(minLength: 0)
        }
        .padding(18)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct EmptyToday: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 28) {
            Moon(lit: 1).frame(width: 208, height: 208)
            VStack(spacing: 8) {
                Text("Még minden nyitva").font(.title.weight(.semibold))
                Text("Válaszd ki az appokat, amelyekre határt szabnál.")
                    .foregroundStyle(Color.quiet)
                    .multilineTextAlignment(.center)
            }
            Button("Appok kiválasztása") { model.tab = .rules }
                .font(.headline)
                .buttonStyle(.glass)
                .controlSize(.large)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The one way around a closed app, and it takes an hour.
private struct UnlockSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Egy óra múlva nyílhat")
                .font(.title2.weight(.semibold))
            Text("Ha most kéred, \(Format.clock(Date.now.addingTimeInterval(Strictness.wait)))-kor 30 percre kinyílnak az appok. Értesítést kapsz róla. Ezt nem lehet gyorsítani.")
                .foregroundStyle(Color.quiet)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            Button {
                withAnimation { model.requestUnlock() }
                dismiss()
            } label: {
                Text("Kérem, megvárom")
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            Button { dismiss() } label: {
                Text("Inkább mégsem").frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.glass)
        }
        .font(.body)
        .padding(24)
        .padding(.top, 12)
        .presentationDetents([.height(330)])
        .presentationDragIndicator(.visible)
    }
}
