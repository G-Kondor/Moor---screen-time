import SwiftUI

/// Every day of the plan as a bar. Days behind you are lit.
struct PlanSteps: View {
    let plan: Plan
    /// Bars up to this day are white. Nil lights them all.
    var today: Int?

    var body: some View {
        HStack(alignment: .bottom, spacing: plan.days > 30 ? 2 : 4) {
            ForEach(1...plan.days, id: \.self) { day in
                Capsule()
                    .fill(.white.opacity(day <= today ?? plan.days ? 1 : 0.22))
                    .frame(maxWidth: .infinity)
                    .scaleEffect(y: Double(plan.total(onDay: day)) / Double(plan.from), anchor: .bottom)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The plan on the Today screen.
struct PlanNote: View {
    let plan: Plan
    let now: Date
    let slipped: Bool

    var body: some View {
        let day = min(plan.day(on: now), plan.days)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Day \(String(day)) of \(String(plan.days))").font(.headline)
                Spacer()
                if day < plan.days {
                    Text("Tomorrow \(Format.minutes(plan.total(onDay: day + 1)))")
                        .font(.subheadline).monospacedDigit().foregroundStyle(Color.quiet)
                }
            }
            PlanSteps(plan: plan, today: day).frame(height: 36)
            Text(Coach.line(for: plan, on: day, slipped: slipped))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }
}

/// Offered once on the Today screen, until it is taken or closed.
struct PlanOffer: View {
    let from: Int
    let open: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("A little less every day").font(.headline)
                    Text("From \(Format.minutes(from)) to \(Format.minutes(Plan.suggestedGoal(from: from))) in 30 days. See the plan.")
                        .font(.subheadline).foregroundStyle(Color.quiet)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.quiet)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Not now")
        }
        .buttonStyle(.plain)
        .padding(.leading, 18)
        .padding(.trailing, 6)
        .padding(.vertical, 14)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

/// Where the plan is put together. Moor suggests, the person decides.
struct PlanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let rules: Rules
    @State private var from: Int
    @State private var to: Int
    @State private var days = 30

    init(rules: Rules) {
        self.rules = rules
        let from = max(rules.total, 2 * Rules.step)
        _from = State(initialValue: from)
        _to = State(initialValue: Plan.suggestedGoal(from: from))
    }

    private var plan: Plan { Plan(from: from, to: to, days: days, start: Calendar.current.startOfDay(for: .now)) }

    private var draft: Rules {
        var draft = rules
        draft.total = from
        draft.plan = plan
        return draft.normalized()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("A little less every day").font(.title.weight(.semibold))
                    Text("About \(Format.minutes(max(1, (from - to) / (days - 1)))) less each day. You reach \(Format.minutes(to)) on \(Format.day(plan.date(ofDay: days))).")
                        .foregroundStyle(Color.quiet)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PlanSteps(plan: plan).frame(height: 112)
                amount("First day", $from, 2 * Rules.step...Rules.totalRange.upperBound)
                amount("Goal", $to, Rules.step...max(from - Rules.step, Rules.step))
                Picker("Length", selection: $days) {
                    ForEach(Plan.lengths, id: \.self) { Text("\(String($0)) days").tag($0) }
                }
                .pickerStyle(.segmented)
                Text("Not sure where to start? Settings shows your own average under Screen Time.")
                    .font(.footnote).foregroundStyle(Color.quiet)
                if model.state.rules.loosens(to: draft) {
                    Text("Looser rules start at \(Format.clock(Date.now.addingTimeInterval(Strictness.wait))), stricter ones now.")
                        .font(.footnote).foregroundStyle(Color.quiet)
                }
            }
            .padding(24)
            .padding(.top, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button {
                withAnimation { model.save(draft) }
                dismiss()
            } label: {
                Text("Start plan").font(.headline).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .onChange(of: from) { to = min(to, from - Rules.step) }
        .presentationDragIndicator(.visible)
    }

    private func amount(_ title: LocalizedStringKey, _ minutes: Binding<Int>, _ range: ClosedRange<Int>) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(Format.minutes(minutes.wrappedValue)).monospacedDigit().fontWeight(.semibold)
            }
            MinuteSlider(minutes: Binding { minutes.wrappedValue } set: {
                minutes.wrappedValue = min(max($0, range.lowerBound), range.upperBound)
            }, range: range)
            .accessibilityLabel(title)
        }
    }
}
