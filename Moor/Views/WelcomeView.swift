import SwiftUI

struct WelcomeView: View {
    @Environment(AppModel.self) private var model
    @State private var isAsking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            Moon(lit: 0.34)
                .frame(width: 208, height: 208)
                .frame(maxWidth: .infinity)
            Spacer()
            Text("Moor")
                .font(.system(size: 64, weight: .semibold))
                .tracking(-2)
            Text("One hour between you and the scroll.")
                .font(.title2.weight(.medium))
                .padding(.top, 4)
            Text("You set the limits for social apps. Want more time? Ask, and wait an hour.")
                .foregroundStyle(Color.quiet)
                .padding(.top, 8)
            if let problem = model.problem {
                Text(problem).font(.footnote).padding(.top, 16)
            }
            Button {
                isAsking = true
                Task {
                    await model.authorize()
                    isAsking = false
                }
            } label: {
                Text("Allow Screen Time")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.glassProminent)
            .disabled(isAsking)
            .padding(.top, 32)
            HStack(spacing: 6) {
                Text("No account. No data collected.")
                Link("Privacy", destination: About.privacy).underline()
            }
            .font(.footnote)
            .foregroundStyle(Color.quiet)
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .background(.black)
    }
}
