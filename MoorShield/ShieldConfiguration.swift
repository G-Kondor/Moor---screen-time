import ManagedSettings
import ManagedSettingsUI
import UIKit

/// What you see instead of the app.
final class ShieldConfigurationProvider: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        // Messages is never blocked. If it was picked anyway, let it go on sight.
        if application.bundleIdentifier == "com.apple.MobileSMS", let token = application.token {
            Store.neverBlocked.insert(token)
            ManagedSettingsStore().shield.applications?.remove(token)
        }
        return make(for: application)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        make(for: application)
    }

    private func make(for application: Application) -> ShieldConfiguration {
        let state = Store.load()
        let now = Date.now
        let waiting = state.unlock.flatMap { $0.isWaiting(at: now) ? $0 : nil }
        let rule = state.rules.apps.first { $0.token == application.token }

        let subtitle: String
        if let waiting {
            subtitle = String(localized: "Opens at \(Format.clock(waiting.opensAt)). Not sooner.")
        } else {
            switch rule.flatMap({ state.reason(for: $0, at: now) }) {
            case .morning: subtitle = String(localized: "Closed this morning until \(Format.clock(state.rules.morning.end)).")
            case .evening: subtitle = String(localized: "Closed for the night until \(Format.clock(state.rules.evening.end)).")
            case .app: subtitle = String(localized: "This app has used up its time for today.")
            case .total, nil: subtitle = String(localized: "You have used up today’s time.")
            }
        }

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor.black.withAlphaComponent(0.72),
            icon: UIImage(systemName: "moon.fill")?.withTintColor(.white, renderingMode: .alwaysOriginal),
            title: .init(text: String(localized: "Closed"), color: .white),
            subtitle: .init(text: subtitle, color: UIColor(white: 0.72, alpha: 1)),
            primaryButtonLabel: .init(text: String(localized: "OK"), color: .black),
            primaryButtonBackgroundColor: .white,
            secondaryButtonLabel: waiting == nil ? .init(text: String(localized: "Unlock in 1 hour"), color: .white) : nil
        )
    }
}
