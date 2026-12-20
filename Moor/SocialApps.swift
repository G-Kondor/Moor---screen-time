import FamilyControls
import Foundation
import ManagedSettings

/// The social apps Moor lists by itself. Anything else can be added through Apple's picker.
struct SocialApp: Equatable, Identifiable {
    let name: String
    /// The bundle identifier on the App Store.
    let id: String

    static let all = [
        SocialApp(name: "TikTok", id: "com.zhiliaoapp.musically"),
        SocialApp(name: "Instagram", id: "com.burbn.instagram"),
        SocialApp(name: "Facebook", id: "com.facebook.Facebook"),
        SocialApp(name: "X", id: "com.atebits.Tweetie2"),
        SocialApp(name: "Reddit", id: "com.reddit.Reddit"),
        SocialApp(name: "LinkedIn", id: "com.linkedin.LinkedIn"),
        SocialApp(name: "Snapchat", id: "com.toyopagroup.picaboo"),
        SocialApp(name: "Threads", id: "com.burbn.barcelona"),
        SocialApp(name: "YouTube", id: "com.google.ios.youtube"),
        SocialApp(name: "Pinterest", id: "pinterest"),
        SocialApp(name: "BeReal", id: "AlexisBarreyat.BeReal"),
        SocialApp(name: "Bluesky", id: "xyz.blueskyweb.app"),
        SocialApp(name: "Mastodon", id: "org.joinmastodon.app"),
        SocialApp(name: "Tumblr", id: "com.tumblr.tumblr"),
        SocialApp(name: "9GAG", id: "com.9gag.ios.mobile"),
    ]
    /// Listed when iOS does not tell what is installed.
    static let classics = Array(all.prefix(5))
}

struct InstalledApp: Equatable {
    let app: SocialApp
    /// Nil only for simulator demo rows.
    var token: ApplicationToken?
}

/// Reads which apps are on this iPhone. Apple allows it from iOS 26.4, in the EU, with the person's permission.
enum Installed {
    static let messages = "com.apple.MobileSMS"

    static var isAuthorized: Bool {
        let status = AuthorizationCenter.shared.authorizationStatus
        if #available(iOS 26.4, *), status == .approvedWithDataAccess { return true }
        return status == .approved
    }

    /// True when iOS lets Moor see installed apps and usage.
    static var sharesData: Bool {
        if #available(iOS 26.4, *) { return AuthorizationCenter.shared.authorizationStatus == .approvedWithDataAccess }
        return false
    }

    /// Bundle identifiers of the limited apps. Nil when even one of them is unknown.
    @MainActor @available(iOS 26.4, *)
    static func identifiers(of rules: [AppRule]) async -> [UUID: String]? {
        var found: [ApplicationToken: String] = [:]
        if rules.contains(where: { $0.social == nil }) {
            for app in (try? await FamilyActivityData.shared.installedApplications) ?? [] {
                if let token = app.token, let id = app.bundleIdentifier { found[token] = id }
            }
        }
        var ids: [UUID: String] = [:]
        for rule in rules {
            guard let id = rule.social ?? rule.token.flatMap({ found[$0] }) else { return nil }
            ids[rule.id] = id
        }
        return ids
    }

    /// Nil when iOS does not share the list.
    @MainActor
    static func social() async -> [InstalledApp]? {
        guard #available(iOS 26.4, *), sharesData,
              let found = try? await FamilyActivityData.shared.installedApplications, !found.isEmpty
        else { return nil }
        var tokens: [String: ApplicationToken] = [:]
        for app in found {
            if let id = app.bundleIdentifier, let token = app.token { tokens[id.lowercased()] = token }
        }
        if let token = tokens[messages.lowercased()], !Store.neverBlocked.contains(token) {
            Store.neverBlocked.insert(token)
        }
        return SocialApp.all.compactMap { app in
            tokens[app.id.lowercased()].map { InstalledApp(app: app, token: $0) }
        }
    }
}

/// One line of the app list: a switch, and the rule behind it while it is on.
struct AppRow: Identifiable {
    var social: SocialApp?
    /// What the switch adds: the rule this app had before, or a fresh one.
    var rule: AppRule
    var isOn: Bool
    var id: String { social?.id ?? rule.id.uuidString }

    /// A name without a token, so iOS has to be asked for the app first.
    var needsPicking: Bool { rule.token == nil && rule.demoName == nil }

    /// Known social apps first, in a fixed order, then whatever else has a rule.
    static func list(installed: [InstalledApp]?, draft: [AppRule], saved: [AppRule]) -> [AppRow] {
        var rest = draft + saved.filter { old in !draft.contains { $0.isSameApp(as: old) } }
        let known = installed ?? SocialApp.classics.map { InstalledApp(app: $0) }
        var rows = known.map { item in
            let index = rest.firstIndex {
                $0.social == item.app.id || ($0.token != nil && $0.token == item.token)
            }
            let rule = index.map { rest.remove(at: $0) }
                ?? AppRule(token: item.token, demoName: installed != nil && item.token == nil ? item.app.name : nil, social: item.app.id)
            return AppRow(social: item.app, rule: rule, isOn: draft.contains { $0.id == rule.id })
        }
        rows += rest.map { rule in AppRow(rule: rule, isOn: draft.contains { $0.id == rule.id }) }
        return rows
    }
}
