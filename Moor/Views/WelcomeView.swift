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
            Text("Megszabod, mennyi időt kapnak a közösségi appok. A Moor betartatja, akkor is, amikor te már nem akarnád.")
                .font(.title3)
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
                Text("Képernyőidő engedélyezése")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.glassProminent)
            .disabled(isAsking)
            .padding(.top, 32)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .background(.black)
    }
}
