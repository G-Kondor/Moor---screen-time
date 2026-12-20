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
            subtitle = "\(Format.clock(waiting.opensAt))-kor nyílik. Hamarabb nem."
        } else {
            switch rule.flatMap({ state.reason(for: $0, at: now) }) {
            case .morning: subtitle = "Reggel zárva \(Format.clock(state.rules.morning.end))-ig."
            case .evening: subtitle = "Este zárva \(Format.clock(state.rules.evening.end))-ig."
            case .app: subtitle = "Ennek az appnak mára elfogyott az ideje."
            case .total, nil: subtitle = "Mára elfogyott a napi kereted."
            }
        }

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor.black.withAlphaComponent(0.72),
            icon: UIImage(systemName: "moon.fill")?.withTintColor(.white, renderingMode: .alwaysOriginal),
            title: .init(text: "Zárva", color: .white),
            subtitle: .init(text: subtitle, color: UIColor(white: 0.72, alpha: 1)),
            primaryButtonLabel: .init(text: "Rendben", color: .black),
            primaryButtonBackgroundColor: .white,
            secondaryButtonLabel: waiting == nil ? .init(text: "Feloldás 1 óra múlva", color: .white) : nil
        )
    }
}
