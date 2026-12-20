import FamilyControls
import SwiftUI

struct RulesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @State private var draft = Rules()
    @State private var openApp: UUID?
    @State private var isPicking = false
    @State private var selection = FamilyActivitySelection()
    @State private var pickedCategory = false
    /// The listed app the open picker should find.
    @State private var wanted: SocialApp?

    /// What the person last asked for, whether it already applies or still waits.
    private var saved: Rules { model.state.pending?.rules ?? model.state.rules }
    private var isChanged: Bool { !draft.normalized().hasSameEffect(as: saved) }
    private var waits: Bool { model.state.rules.loosens(to: draft) }

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 48) {
                total
                apps
                windows
                about
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
        }
        .scrollIndicators(.hidden)
        .defaultScrollAnchor(model.startsAtHours ? .bottom : .top)
        .background(.black)
        .safeAreaInset(edge: .bottom) { saveBar }
        .animation(.snappy(duration: 0.28), value: isChanged)
        .onAppear { draft = saved }
        .onChange(of: saved) { draft = saved }
        .task(id: phase) { if phase == .active { await model.findApps() } }
        .sheet(isPresented: $model.isPlanning) { PlanSheet(rules: draft) }
        .familyActivityPicker(
            headerText: pickerHint,
            isPresented: $isPicking,
            selection: $selection
        )
        .onChange(of: isPicking) { if !isPicking { takeSelection() } }
        .alert("Choose apps, not categories", isPresented: $pickedCategory) {
            Button("OK") {}
        } message: {
            Text("A category can include Messages, so Moor only closes apps you tick one by one. Expand the category and tick the ones you want.")
        }
    }

    // MARK: Total

    private var total: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Daily total").font(.headline).foregroundStyle(Color.quiet)
            Text(Format.minutes(draft.total))
                .font(.system(size: 58, weight: .semibold))
                .tracking(-1.6)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(draft.total)))
            if let plan = draft.plan {
                planned(plan)
            } else {
                MinuteSlider(minutes: totalBinding, range: Rules.totalRange)
                    .padding(.top, 10)
                    .accessibilityLabel("Daily total limit")
                if draft.total > 2 * Rules.step {
                    Button { model.isPlanning = true } label: {
                        Label("A little less every day", systemImage: "chart.line.downtrend.xyaxis")
                            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func planned(_ plan: Plan) -> some View {
        let day = min(plan.day(on: .now), plan.days)
        return VStack(alignment: .leading, spacing: 14) {
            Text("Day \(String(day)) of \(String(plan.days)). The goal is \(Format.minutes(plan.to)).")
                .font(.subheadline).foregroundStyle(Color.quiet)
            PlanSteps(plan: plan, today: day).frame(height: 56)
            Button("End plan") { draft.plan = nil }
                .buttonStyle(.glass)
        }
    }

    /// Lowering the total pulls the app limits down with it.
    private var totalBinding: Binding<Int> {
        Binding { draft.total } set: { draft.total = $0; draft = draft.normalized() }
    }

    // MARK: Apps

    private var rows: [AppRow] {
        AppRow.list(installed: model.installed, draft: draft.apps, saved: saved.apps)
    }

    private var apps: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Apps").font(.title2.weight(.semibold))
            Text(draft.apps.isEmpty ? "Turn on the ones you want to limit." : "None can get more than the daily total.")
                .font(.subheadline).foregroundStyle(Color.quiet)
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    AppSwitchRow(
                        name: row.social?.name,
                        app: rule(of: row),
                        isOn: Binding { row.isOn } set: { set(row, on: $0) },
                        total: draft.total,
                        isOpen: row.isOn && openApp == row.rule.id
                    ) {
                        withAnimation(.snappy(duration: 0.28)) { openApp = openApp == row.rule.id ? nil : row.rule.id }
                    }
                    Divider().overlay(Color.line)
                }
                Button { pick(nil) } label: {
                    Label("Other apps", systemImage: "plus")
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func rule(of row: AppRow) -> Binding<AppRule> {
        Binding {
            draft.apps.first { $0.id == row.rule.id } ?? row.rule
        } set: { new in
            guard let i = draft.apps.firstIndex(where: { $0.id == row.rule.id }) else { return }
            draft.apps[i] = new
        }
    }

    private func set(_ row: AppRow, on: Bool) {
        if !on {
            draft.apps.removeAll { $0.id == row.rule.id }
        } else if row.needsPicking {
            pick(row.social)
        } else {
            draft.apps.append(row.rule)
            draft = draft.normalized()
        }
    }

    /// Apple's own list, for apps Moor cannot find by itself.
    private func pick(_ app: SocialApp?) {
        guard !model.isDemo else { return }
        wanted = app
        selection = FamilyActivitySelection()
        selection.applicationTokens = Set(draft.apps.compactMap(\.token))
        isPicking = true
    }

    private func takeSelection() {
        let picked = selection.applicationTokens
        draft.apps.removeAll { $0.token.map { !picked.contains($0) } ?? false }
        let known = Set(draft.apps.compactMap(\.token))
        let new = picked.subtracting(known)
        // Several at once cannot be told apart, so they are listed under their own names.
        draft.apps += new.map { AppRule(token: $0, social: new.count == 1 ? wanted?.id : nil) }
        wanted = nil
        pickedCategory = !selection.categoryTokens.isEmpty
    }

    private var pickerHint: String {
        if let wanted { return String(localized: "Search for \(wanted.name) and tick it. You only do this once.") }
        return String(localized: "Tick apps one by one. Messages always stays open.")
    }

    // MARK: Windows

    private var windows: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Closed hours").font(.title2.weight(.semibold))
                Text("The apps above will not open at all. iMessage will.")
                    .font(.subheadline).foregroundStyle(Color.quiet)
            }
            DayStrip(rules: draft)
            VStack(spacing: 0) {
                WindowRow(title: "Morning", window: $draft.morning)
                Divider().overlay(Color.line)
                WindowRow(title: "Evening", window: $draft.evening)
            }
        }
    }

    // MARK: About

    private var about: some View {
        HStack(spacing: 24) {
            Link("Privacy", destination: About.privacy)
            Link("Support", destination: About.support)
        }
        .font(.subheadline)
        .foregroundStyle(Color.quiet)
    }

    // MARK: Save

    @ViewBuilder
    private var saveBar: some View {
        if isChanged {
            HStack(spacing: 16) {
                Text(waits
                     ? String(localized: "Looser rules start at \(Format.clock(Date.now.addingTimeInterval(Strictness.wait))), stricter ones now.")
                     : String(localized: "Takes effect now."))
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { model.save(draft) } label: {
                    Text("Save").font(.headline).foregroundStyle(.black)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
            }
            .padding(.leading, 22)
            .padding(.trailing, 12)
            .padding(.vertical, 12)
            .glassEffect(.regular, in: .capsule)
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

struct MinuteSlider: View {
    @Binding var minutes: Int
    let range: ClosedRange<Int>

    var body: some View {
        Slider(
            value: Binding { Double(minutes) } set: { minutes = Int($0.rounded()) / Rules.step * Rules.step },
            in: Double(range.lowerBound)...Double(max(range.upperBound, range.lowerBound + Rules.step))
        )
        .sensoryFeedback(.selection, trigger: minutes)
        .accessibilityValue(Format.minutes(minutes))
    }
}

private struct AppSwitchRow: View {
    let name: String?
    @Binding var app: AppRule
    @Binding var isOn: Bool
    let total: Int
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 14) {
                AppLabel(app: app, name: name)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                if isOn {
                    Button(action: toggle) {
                        Text(app.limit.map(Format.minutes) ?? String(localized: "Shared"))
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(app.limit == nil ? Color.quiet : .white)
                            .underline(pattern: .dot)
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                    .accessibilityHint("Own daily limit")
                }
                Toggle(isOn: $isOn) { AppLabel(app: app, name: name) }
                    .toggleStyle(WhiteSwitch(showsLabel: false))
            }
            .frame(minHeight: 56)
            if isOpen {
                Toggle("Own limit", isOn: Binding {
                    app.limit != nil
                } set: {
                    app.limit = $0 ? min(30, total) : nil
                })
                .whiteSwitch()
                if let limit = app.limit, total > Rules.step {
                    MinuteSlider(minutes: Binding { limit } set: { app.limit = min($0, total) }, range: Rules.step...total)
                        .accessibilityLabel("Own daily limit")
                }
                Color.clear.frame(height: 8)
            }
        }
    }
}

private struct WindowRow: View {
    let title: LocalizedStringKey
    @Binding var window: Window

    var body: some View {
        VStack(spacing: 6) {
            Toggle(title, isOn: $window.isOn).whiteSwitch().frame(minHeight: 52)
            if window.isOn {
                HStack {
                    time("Start", $window.start)
                    Text("–").foregroundStyle(Color.quiet)
                    time("End", $window.end)
                    Spacer()
                    Text(Format.minutes(window.length)).monospacedDigit().foregroundStyle(Color.quiet)
                }
                .padding(.bottom, 14)
            }
        }
        // iOS cannot watch anything shorter than 15 minutes.
        .onChange(of: window) {
            if window.length < Window.minimumLength { window.end = (window.start + Window.minimumLength) % 1440 }
        }
    }

    private func time(_ label: LocalizedStringKey, _ minute: Binding<DayMinute>) -> some View {
        DatePicker(label, selection: Binding {
            Calendar.current.startOfDay(for: .now).addingTimeInterval(Double(minute.wrappedValue) * 60)
        } set: {
            minute.wrappedValue = Snapshot.minute(of: $0)
        }, displayedComponents: .hourAndMinute)
        .labelsHidden()
        .accessibilityLabel(label)
    }
}

/// A white track needs a dark thumb, which the system switch does not offer.
private struct WhiteSwitch: ToggleStyle {
    var showsLabel = true

    func makeBody(configuration: Configuration) -> some View {
        Button { withAnimation(.snappy(duration: 0.22)) { configuration.isOn.toggle() } } label: {
            HStack {
                if showsLabel {
                    configuration.label
                    Spacer()
                }
                Capsule()
                    .fill(configuration.isOn ? .white : Color(white: 0.2))
                    .frame(width: 58, height: 30)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Capsule()
                            .fill(configuration.isOn ? .black : Color(white: 0.62))
                            .frame(width: 34, height: 24)
                            .padding(3)
                    }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

private extension View {
    func whiteSwitch() -> some View { toggleStyle(WhiteSwitch()) }
}
