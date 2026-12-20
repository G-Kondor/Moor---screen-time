import Foundation
import ManagedSettings

/// State shared between the app and its four extensions.
enum Store {
    static let group = "group.com.gergokondor.moor"
    private static let defaults = UserDefaults(suiteName: group) ?? .standard

    private enum Key: String { case rules, pending, unlock, reached, rearmed, neverBlocked }

    private static func read<T: Decodable>(_ key: Key) -> T? {
        defaults.data(forKey: key.rawValue).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private static func write<T: Encodable>(_ value: T?, _ key: Key) {
        guard let value, let data = try? JSONEncoder().encode(value) else {
            defaults.removeObject(forKey: key.rawValue)
            return
        }
        defaults.set(data, forKey: key.rawValue)
    }

    static func load() -> Snapshot {
        Snapshot(
            rules: read(.rules) ?? Rules(),
            pending: read(.pending),
            unlock: read(.unlock),
            reached: read(.reached) ?? Reached()
        )
    }

    static func save(_ s: Snapshot) {
        write(s.rules, .rules)
        write(s.pending, .pending)
        write(s.unlock, .unlock)
        write(s.reached, .reached)
    }

    /// Messages, once recognised. Only the shield extension can see bundle identifiers.
    static var neverBlocked: Set<ApplicationToken> {
        get { read(.neverBlocked) ?? [] }
        set { write(newValue, .neverBlocked) }
    }

    /// How often today's monitoring was restarted after an impossible early event.
    static func countRearm(on day: String) -> Int {
        var record: [String: Int] = read(.rearmed) ?? [:]
        let count = (record[day] ?? 0) + 1
        record = [day: count]
        write(record, .rearmed)
        return count
    }
}
