import Foundation

/// One tile on the Launcher tab. Tapping it opens `schemeURL`, or falls back to
/// `fallbackURL` (usually an App Store search) when the app is not installed.
struct LauncherEntry: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var subtitle: String?
    var symbol: String
    var colorHex: String
    var schemeURL: String
    var fallbackURL: String?
    var isBuiltIn: Bool = false

    /// App Store search that lands on the right app when it isn't installed.
    static func appStoreSearch(_ term: String) -> String {
        let encoded = term.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? term
        return "itms-apps://search.itunes.apple.com/WebObjects/MZSearch.woa/wa/search?media=software&term=\(encoded)"
    }

    static let palette: [String] = [
        "#7C5CFF", "#22D3EE", "#FF375F", "#FF9F0A", "#30D158",
        "#0A84FF", "#BF5AF2", "#FF6482", "#5E5CE6", "#64D2FF"
    ]

    static var defaults: [LauncherEntry] {
        [
            // System
            LauncherEntry(name: "App Store", symbol: "arrow.down.app.fill", colorHex: "#0A84FF",
                          schemeURL: "itms-apps://itunes.apple.com/", isBuiltIn: true),
            LauncherEntry(name: "SideStore", symbol: "shippingbox.fill", colorHex: "#7C5CFF",
                          schemeURL: "sidestore://", isBuiltIn: true),
            LauncherEntry(name: "Safari", symbol: "safari.fill", colorHex: "#0A84FF",
                          schemeURL: "https://apple.com", isBuiltIn: true),
            LauncherEntry(name: "Messages", symbol: "message.fill", colorHex: "#30D158",
                          schemeURL: "sms://", isBuiltIn: true),
            LauncherEntry(name: "Mail", symbol: "envelope.fill", colorHex: "#64D2FF",
                          schemeURL: "mailto:", isBuiltIn: true),
            LauncherEntry(name: "Music", symbol: "music.note", colorHex: "#FF375F",
                          schemeURL: "music://", isBuiltIn: true),
            LauncherEntry(name: "Maps", symbol: "map.fill", colorHex: "#30D158",
                          schemeURL: "maps://", isBuiltIn: true),
            LauncherEntry(name: "Photos", symbol: "photo.fill", colorHex: "#FF9F0A",
                          schemeURL: "photos-redirect://", isBuiltIn: true),
            LauncherEntry(name: "Files", symbol: "folder.fill", colorHex: "#5E5CE6",
                          schemeURL: "shareddocuments://", isBuiltIn: true),
            LauncherEntry(name: "Shortcuts", symbol: "square.stack.3d.up.fill", colorHex: "#BF5AF2",
                          schemeURL: "shortcuts://", isBuiltIn: true),

            // Everyday apps (fallback opens the App Store listing)
            LauncherEntry(name: "Instagram", subtitle: "Social", symbol: "camera.fill", colorHex: "#FF375F",
                          schemeURL: "instagram://app", fallbackURL: appStoreSearch("Instagram"), isBuiltIn: true),
            LauncherEntry(name: "YouTube", subtitle: "Video", symbol: "play.rectangle.fill", colorHex: "#FF375F",
                          schemeURL: "youtube://", fallbackURL: appStoreSearch("YouTube"), isBuiltIn: true),
            LauncherEntry(name: "Spotify", subtitle: "Music", symbol: "dot.radiowaves.left.and.right", colorHex: "#30D158",
                          schemeURL: "spotify://", fallbackURL: appStoreSearch("Spotify"), isBuiltIn: true),
            LauncherEntry(name: "TikTok", subtitle: "Video", symbol: "music.note.tv", colorHex: "#22D3EE",
                          schemeURL: "snssdk1128://", fallbackURL: appStoreSearch("TikTok"), isBuiltIn: true),
            LauncherEntry(name: "Discord", subtitle: "Chat", symbol: "bubble.left.and.bubble.right.fill", colorHex: "#5E5CE6",
                          schemeURL: "discord://", fallbackURL: appStoreSearch("Discord"), isBuiltIn: true),
            LauncherEntry(name: "Snapchat", subtitle: "Social", symbol: "face.smiling.fill", colorHex: "#FFD60A",
                          schemeURL: "snapchat://", fallbackURL: appStoreSearch("Snapchat"), isBuiltIn: true),
            LauncherEntry(name: "Reddit", subtitle: "Social", symbol: "bubble.left.fill", colorHex: "#FF6482",
                          schemeURL: "reddit://", fallbackURL: appStoreSearch("Reddit"), isBuiltIn: true),
            LauncherEntry(name: "X", subtitle: "Social", symbol: "bird.fill", colorHex: "#0A84FF",
                          schemeURL: "twitter://", fallbackURL: appStoreSearch("X"), isBuiltIn: true),
            LauncherEntry(name: "Threads", subtitle: "Social", symbol: "at", colorHex: "#FF9F0A",
                          schemeURL: "barcelona://", fallbackURL: appStoreSearch("Threads"), isBuiltIn: true),
            LauncherEntry(name: "WhatsApp", subtitle: "Chat", symbol: "phone.bubble.fill", colorHex: "#30D158",
                          schemeURL: "whatsapp://", fallbackURL: appStoreSearch("WhatsApp"), isBuiltIn: true),
            LauncherEntry(name: "Telegram", subtitle: "Chat", symbol: "paperplane.fill", colorHex: "#64D2FF",
                          schemeURL: "tg://", fallbackURL: appStoreSearch("Telegram"), isBuiltIn: true),
            LauncherEntry(name: "Netflix", subtitle: "Video", symbol: "play.tv.fill", colorHex: "#FF375F",
                          schemeURL: "nflx://", fallbackURL: appStoreSearch("Netflix"), isBuiltIn: true),
            LauncherEntry(name: "Twitch", subtitle: "Video", symbol: "tv.fill", colorHex: "#BF5AF2",
                          schemeURL: "twitch://", fallbackURL: appStoreSearch("Twitch"), isBuiltIn: true),
            LauncherEntry(name: "Google Maps", subtitle: "Travel", symbol: "location.fill", colorHex: "#30D158",
                          schemeURL: "comgooglemaps://", fallbackURL: appStoreSearch("Google Maps"), isBuiltIn: true),
            LauncherEntry(name: "Uber", subtitle: "Travel", symbol: "car.fill", colorHex: "#0A84FF",
                          schemeURL: "uber://", fallbackURL: appStoreSearch("Uber"), isBuiltIn: true)
        ]
    }
}
