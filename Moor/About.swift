import Foundation

/// The pages the App Store listing and the app both point to.
enum About {
    private static let pages = "https://github.com/G-Kondor/Moor---screen-time/blob/main/docs/"
    static let privacy = URL(string: pages + "privacy.md")!
    static let support = URL(string: pages + "support.md")!
}
