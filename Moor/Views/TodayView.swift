import DeviceActivity
import ManagedSettings
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @State private var isAsking = false
    @AppStorage("planOfferClosed") private var isOfferClosed = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            content(now: context.date)
                .onChange(of: context.date) { _, now in model.tick(now) }
        }
        .background(.black)
        .sheet(isPresented: $isAsking) { UnlockSheet() }
        .task(id: Reading(isActive: phase == .active, apps: model.state.rules.apps.compactMap(\.token))) {
            while phase == .active, !Task.isCancelled {
                await model.readUsage()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let state = model.state
        if state.rules.apps.isEmpty {
            EmptyToday()
        } else {
            ScrollView {
                VStack(spacing: 36) {
                    StatusHeader(status: Status(state, at: now))
                        .padding(.top, 20)
                    hero(state, now)
                        .frame(height: 330)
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
                 note: String(localized: "to go"))
        } else if let unlock = state.unlock, unlock.isOpen(at: now) {
            let left = unlock.closesAt.timeIntervalSince(now)
            Hero(lit: left / Strictness.openFor, title: Format.countdown(left),
                 note: String(localized: "left"))
        } else if state.globalReason(at: now) != nil, let opens = state.opens(after: now) {
            Hero(lit: 0, title: Format.clock(opens), note: Calendar.current.isDate(opens, inSameDayAs: now)
                 ? String(localized: "they open again today")
                 : String(localized: "they open again tomorrow"))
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

    @ViewBuilder
    private func usage(_ state: Snapshot, _ now: Date) -> some View {
        if let usage = model.usage {
            TodayHero(usedMinutes: usage.total, totalMinutes: state.rules.total)
        } else if model.isDemo {
            limitOnly(state)
        } else {
            // The report can take a while, or stay empty. The limit behind it is always true.
            UsageReport(tokens: Set(state.rules.apps.compactMap(\.token)), day: Calendar.current.startOfDay(for: now))
                .equatable()
                .background { limitOnly(state) }
        }
    }

    private func limitOnly(_ state: Snapshot) -> some View {
        Hero(lit: 1, title: Format.minutes(state.rules.total), note: String(localized: "is today’s shared limit"))
    }

    private func apps(_ state: Snapshot, _ now: Date) -> some View {
        VStack(spacing: 0) {
            ForEach(state.rules.apps) { app in
                let reason = state.reason(for: app, at: now)
                HStack(spacing: 12) {
                    AppLabel(app: app, caption: caption(app, reason, state, now))
                        .opacity(reason == nil ? 1 : 0.6)
                    Spacer(minLength: 0)
                    if reason != nil {
                        Image(systemName: "lock.fill")
                            .font(.subheadline)
                            .accessibilityLabel("Closed")
                    } else if let used = model.usage?.apps[app.id] {
                        Text(app.limit.map { String(localized: "\(Format.minutes(max(0, $0 - used))) left") }
                             ?? String(localized: "\(Format.minutes(used)) used"))
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(Color.quiet)
                    }
                }
                .padding(.vertical, 10)
                .frame(minHeight: 64)
                if app.id != state.rules.apps.last?.id { Divider().overlay(Color.line) }
            }
        }
    }

    private func caption(_ app: AppRule, _ reason: BlockReason?, _ state: Snapshot, _ now: Date) -> String {
        if reason == .app, let limit = app.limit {
            let used = String(localized: "\(Format.minutes(limit)) used up")
            guard let opens = state.opens(app, after: now) else { return used }
            return String(localized: "\(used), opens at \(Format.clock(opens))")
        }
        return app.limit.map { String(localized: "Own limit: \(Format.minutes($0)) a day") }
            ?? String(localized: "Counts toward the shared \(Format.minutes(state.rules.total))")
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

/// Restarts the usage reading when the app returns or the list changes.
private struct Reading: Equatable {
    let isActive: Bool
    let apps: [ApplicationToken]
}

private struct StatusHeader: View {
    let status: Status

    var body: some View {
        VStack(spacing: 6) {
            Text(status.title).font(.title2.weight(.semibold))
            if let detail = status.detail {
                Text(detail).font(.subheadline).foregroundStyle(Color.quiet)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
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
