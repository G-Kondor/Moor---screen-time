import Foundation
import ManagedSettings

/// The two buttons on the shield. Neither of them opens anything.
final class ShieldActionHandler: ShieldActionDelegate {
    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        guard action == .secondaryButtonPressed else { return completionHandler(.close) }
        var state = Store.load()
        let now = Date.now
        state.advance(to: now)
        let previous = state.unlock
        state.requestUnlock(at: now)
        if let unlock = state.unlock, unlock != previous {
            Store.save(state)
            try? Enforcer.schedule(unlock)
            Notifier.announce(unlock)
        }
        // .defer redraws the shield, which now shows when it opens.
        completionHandler(.defer)
    }
}
