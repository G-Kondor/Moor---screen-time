import DeviceActivity
import ManagedSettings
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var isAsking = false
    @AppStorage("planOfferClosed") private var isOfferClosed = false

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
                    plan(state, now)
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
                 note: String(localized: "Opens at \(Format.clock(unlock.opensAt)), not sooner"))
        } else if let unlock = state.unlock, unlock.isOpen(at: now) {
            let left = unlock.closesAt.timeIntervalSince(now)
            Hero(lit: left / Strictness.openFor, title: Format.countdown(left),
                 note: String(localized: "Open. It closes again by itself."))
        } else if let reason = state.globalReason(at: now) {
            Hero(lit: 0, title: String(localized: "Closed"), note: note(reason, state.rules))
        } else {
            usage(state, now)
        }
    }

    @ViewBuilder
    private func plan(_ state: Snapshot, _ now: Date) -> some View {
        if let plan = state.rules.plan {
            PlanNote(plan: plan, now: now, slipped: state.unlock != nil)
        } else if !isOfferClosed, state.pending == nil, state.unlock == nil, state.globalReason(at: now) == nil,
                  state.rules.total >= 45 {
            PlanOffer(from: state.rules.total) {
                model.tab = .rules
                model.isPlanning = true
            } close: {
                withAnimation { isOfferClosed = true }
            }
        }
    }

    private func note(_ reason: BlockReason, _ rules: Rules) -> String {
        switch reason {
        case .morning: String(localized: "This morning until \(Format.clock(rules.morning.end))")
        case .evening: String(localized: "For the night, until \(Format.clock(rules.evening.end))")
        case .total, .app: String(localized: "Today’s \(Format.minutes(rules.total)) is used up. Resets at midnight.")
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
                            .accessibilityLabel("Closed")
                    } else {
                        Text(app.limit.map(Format.minutes) ?? String(localized: "Shared"))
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
            Button("Never mind") { withAnimation { model.cancelUnlock() } }
                .barStyle()
        } else if state.unlock == nil, !state.blockedApps(at: now).isEmpty {
            Button("Request unlock") { isAsking = true }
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
            Text("Looser rules start at \(Format.clock(pending.appliesAt)).")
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
            HStack(spacing: 12) {
                ForEach(AppLogo.social, id: \.self) { AppLogo(name: $0, size: 40) }
            }
            .accessibilityHidden(true)
            VStack(spacing: 8) {
                Text("Everything is open").font(.title.weight(.semibold))
                Text("Choose the apps you want to limit.")
                    .foregroundStyle(Color.quiet)
                    .multilineTextAlignment(.center)
            }
            Button("Choose apps") { model.tab = .rules }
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
            Text("Opens in one hour")
                .font(.title2.weight(.semibold))
            Text("Ask now and your apps open at \(Format.clock(Date.now.addingTimeInterval(Strictness.wait))) for 30 minutes. You will get a notification. Nothing makes it faster.")
                .foregroundStyle(Color.quiet)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            Button {
                withAnimation { model.requestUnlock() }
                dismiss()
            } label: {
                Text("Ask and wait")
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            Button { dismiss() } label: {
                Text("Not now").frame(maxWidth: .infinity).padding(.vertical, 6)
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
