import FamilyControls
import SwiftUI

struct RulesView: View {
    @Environment(AppModel.self) private var model
    @State private var draft = Rules()
    @State private var openApp: UUID?
    @State private var isPicking = false
    @State private var selection = FamilyActivitySelection()
    @State private var pickedCategory = false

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
        .sheet(isPresented: $model.isPlanning) { PlanSheet(rules: draft) }
        .familyActivityPicker(
            headerText: String(localized: "Tick apps one by one. Messages always stays open."),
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

    private var apps: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Apps").font(.title2.weight(.semibold))
            if !draft.apps.isEmpty {
                Text("None can get more than the daily total.")
                    .font(.subheadline).foregroundStyle(Color.quiet)
            }
            VStack(spacing: 0) {
                ForEach($draft.apps) { $app in
                    AppLimitRow(app: $app, total: draft.total, isOpen: openApp == app.id) {
                        withAnimation(.snappy(duration: 0.28)) { openApp = openApp == app.id ? nil : app.id }
                    }
                    Divider().overlay(Color.line)
                }
                Button { pick() } label: {
                    Label("Choose apps", systemImage: "plus")
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func pick() {
        guard !model.isDemo else { return }
        selection = FamilyActivitySelection()
        selection.applicationTokens = Set(draft.apps.compactMap(\.token))
        isPicking = true
    }

    private func takeSelection() {
        let picked = selection.applicationTokens
        draft.apps.removeAll { $0.token.map { !picked.contains($0) } ?? false }
        let known = Set(draft.apps.compactMap(\.token))
        draft.apps += picked.subtracting(known).map { AppRule(token: $0) }
        pickedCategory = !selection.categoryTokens.isEmpty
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

private struct AppLimitRow: View {
    @Binding var app: AppRule
    let total: Int
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            Button(action: toggle) {
                HStack {
                    AppLabel(app: app)
                    Spacer()
                    Text(app.limit.map(Format.minutes) ?? String(localized: "Shared"))
                        .monospacedDigit()
                        .foregroundStyle(app.limit == nil ? Color.quiet : .white)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.quiet)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .frame(minHeight: 56)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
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
    func makeBody(configuration: Configuration) -> some View {
        Button { withAnimation(.snappy(duration: 0.22)) { configuration.isOn.toggle() } } label: {
            HStack {
                configuration.label
                Spacer()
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
