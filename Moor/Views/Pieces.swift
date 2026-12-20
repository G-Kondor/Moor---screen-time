import FamilyControls
import ManagedSettings
import SwiftUI

extension Color {
    static let quiet = Color.white.opacity(0.62)
    static let line = Color.white.opacity(0.10)
}

/// The app's real name and icon, drawn by iOS from the opaque token, with the colour taken out.
struct AppLabel: View {
    let app: AppRule
    /// Shown until iOS hands over the app itself.
    var name: String?
    var caption: String?

    var body: some View {
        Group {
            if let token = app.token {
                Label(token).labelStyle(AppLabelStyle(caption: caption, isFromSystem: true)).grayscale(1)
            } else {
                Label {
                    Text(app.demoName ?? name ?? "App")
                } icon: {
                    AppLogo(name: app.demoName ?? name ?? "", size: 30)
                }
                .labelStyle(AppLabelStyle(caption: caption))
            }
        }
        .font(.body)
        .lineLimit(1)
    }
}

/// A bundled brand mark, black on white. Chosen apps show their own icon through `AppLabel`.
struct AppLogo: View {
    static let social = ["Instagram", "TikTok", "Facebook", "LinkedIn", "X", "Reddit"]
    let name: String
    let size: CGFloat

    var body: some View {
        Image("Logos/\(name)")
            .resizable()
            .scaledToFit()
            .padding(size * 0.2)
            .frame(width: size, height: size)
            .foregroundStyle(.black)
            .background(.white, in: .rect(cornerRadius: size * 0.26))
    }
}

private struct AppLabelStyle: LabelStyle {
    var caption: String?
    /// iOS draws its icons smaller than asked and its names with room around them.
    var isFromSystem = false
    @ScaledMetric(relativeTo: .body) private var line = 22.0

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 14) {
            configuration.icon
                .scaleEffect(isFromSystem ? 1.4 : 1)
                .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                configuration.title.frame(height: isFromSystem ? line : nil)
                if let caption {
                    Text(caption).font(.footnote).foregroundStyle(Color.quiet).lineLimit(2)
                }
            }
        }
    }
}

/// The day from midnight to midnight, with the closed hours filled in.
struct DayStrip: View {
    let rules: Rules

    private var spans: [(Int, Int)] {
        [rules.morning, rules.evening].filter(\.isOn).flatMap { w in
            w.end > w.start ? [(w.start, w.end)] : [(w.start, 1440), (0, w.end)]
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            TimelineView(.everyMinute) { context in
                GeometryReader { geo in
                    let scale = geo.size.width / 1440
                    ZStack(alignment: .leading) {
                        Rectangle().fill(.white)
                        ForEach(spans.indices, id: \.self) { i in
                            Rectangle()
                                .fill(Color(white: 0.17))
                                .frame(width: CGFloat(spans[i].1 - spans[i].0) * scale)
                                .offset(x: CGFloat(spans[i].0) * scale)
                        }
                    }
                    .clipShape(.capsule)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(.white)
                            .stroke(.black, lineWidth: 3)
                            .frame(width: 6, height: 26)
                            .offset(x: CGFloat(Snapshot.minute(of: context.date)) * scale - 3)
                    }
                }
            }
            .frame(height: 12)
            HStack {
                ForEach([0, 6, 12, 18, 24], id: \.self) { hour in
                    Text("\(hour)")
                    if hour < 24 { Spacer() }
                }
            }
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(Color.quiet)
            .padding(.top, 4)
        }
        .accessibilityElement()
        .accessibilityLabel("Closed hours of the day")
    }
}
