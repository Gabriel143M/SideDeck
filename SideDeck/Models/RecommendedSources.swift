import Foundation

/// Sources that were reachable and valid when this list was compiled.
///
/// Every entry hosts open-source or first-party builds — apps whose developers
/// publish their own IPAs. Catalogs that re-upload paid App Store apps are left
/// out on purpose: they are the ones that get taken down and revoked.
struct RecommendedSource: Identifiable, Hashable {
    let name: String
    let url: String
    let note: String
    let appCount: Int

    var id: String { url }

    /// When each URL below last answered with a valid AltSource document.
    static let verifiedOn = "2 December 2026"

    static let all: [RecommendedSource] = [
        RecommendedSource(
            name: "AltGallery",
            url: "https://raw.githubusercontent.com/bebound/AltGallery/refs/heads/master/all-apps.json",
            note: "Open-source iOS apps gathered from their own GitHub repos",
            appCount: 116
        ),
        RecommendedSource(
            name: "Kevin's Legit GitHub Sideload",
            url: "https://kb01111.github.io/Sideload-Sources/source.json",
            note: "First-party GitHub release IPAs, explicitly no re-uploads",
            appCount: 37
        ),
        RecommendedSource(
            name: "SideStore Team Picks",
            url: StoreModel.defaultSourceURL,
            note: "Emulators and utilities curated by the SideStore team",
            appCount: 23
        ),
        RecommendedSource(
            name: "AltStore",
            url: "https://apps.altstore.io",
            note: "Delta, Clip and the other apps Riley Testut publishes",
            appCount: 6
        ),
        RecommendedSource(
            name: "Provenance",
            url: "https://provenance-emu.com/apps.json",
            note: "Multi-system emulator, stable and beta channels",
            appCount: 4
        ),
        RecommendedSource(
            name: "UTM",
            url: "https://alt.getutm.app",
            note: "Virtual machines on iPhone and iPad",
            appCount: 2
        ),
        RecommendedSource(
            name: "OatmealDome",
            url: "https://altstore.oatmealdome.me",
            note: "DolphiniOS and its beta",
            appCount: 2
        ),
        RecommendedSource(
            name: "crystall1ne.dev",
            url: "https://alt.crystall1ne.dev",
            note: "PojavLauncher — Minecraft Java on iOS",
            appCount: 2
        ),
        RecommendedSource(
            name: "Geode",
            url: "https://ios-repo.geode-sdk.org/altsource/main.json",
            note: "Geometry Dash mod loader and its SDK",
            appCount: 1
        ),
        RecommendedSource(
            name: "Flyinghead",
            url: "https://flyinghead.github.io/flycast-builds/altstore.json",
            note: "Flycast Dreamcast emulator",
            appCount: 1
        ),
        RecommendedSource(
            name: "Manic EMU",
            url: "https://apps.manicemu.site/altstore",
            note: "Manic EMU builds",
            appCount: 1
        ),
        RecommendedSource(
            name: "UntitledCharts",
            url: "https://repo.untitledcharts.com",
            note: "RetroSekai and related rhythm-game tools",
            appCount: 1
        ),
        RecommendedSource(
            name: "StikDebug",
            url: "https://stikdebug.xyz/index.json",
            note: "On-device debugger used for sideloading",
            appCount: 1
        ),
        RecommendedSource(
            name: "iSH",
            url: "https://ish.app/altstore.json",
            note: "Linux shell for iOS",
            appCount: 1
        ),
        RecommendedSource(
            name: "PokeMMO",
            url: "https://pokemmo.eu/altstore/",
            note: "PokeMMO client, published by the developers",
            appCount: 1
        ),
        RecommendedSource(
            name: "Feather",
            url: "https://raw.githubusercontent.com/khcrysalis/Feather/main/app-repo.json",
            note: "Open-source on-device signer",
            appCount: 1
        ),
        RecommendedSource(
            name: "SideStore Official",
            url: "https://sidestore.io/apps.json",
            note: "SideStore itself",
            appCount: 1
        ),
        RecommendedSource(
            name: "Taurine",
            url: "https://taurine.app/altstore/taurinestore.json",
            note: "Taurine jailbreak for iOS 14",
            appCount: 1
        ),
        RecommendedSource(
            name: "kSign",
            url: "https://raw.githubusercontent.com/Nyasami/Ksign/refs/heads/main/repo.json",
            note: "The signer SideDeck recommends, straight from its developer",
            appCount: 1
        ),
        RecommendedSource(
            name: "RetroArch",
            url: "https://buildbot.libretro.com/stable/altstore.json",
            note: "Libretro's own stable builds of RetroArch",
            appCount: 1
        ),
        RecommendedSource(
            name: "Artemis",
            url: "https://raw.githubusercontent.com/Auties00/Artemis/refs/heads/main/source.json",
            note: "Open-source Reddit client from its own repository",
            appCount: 1
        ),
        RecommendedSource(
            name: "Framasoft",
            url: "https://altstore.framasoft.org/source.json",
            note: "PeerTube and the rest of Framasoft's federated apps",
            appCount: 2
        ),
        RecommendedSource(
            name: "Cizzuk",
            url: "https://i.cizzuk.net/altstore/source.pal.json",
            note: "CSE, Deflector and other utilities by the same developer",
            appCount: 6
        ),
        RecommendedSource(
            name: "iPhanpy",
            url: "https://raw.githubusercontent.com/matfantinel/iphanpy/refs/heads/main/altstore/source.json",
            note: "Open-source Mastodon client",
            appCount: 1
        ),
        RecommendedSource(
            name: "Pixelfed & Loops",
            url: "https://loopsusercontent.com/apps/ios/alt/repo-source.json",
            note: "Federated photo and video apps, published by the project",
            appCount: 1
        ),
        RecommendedSource(
            name: "Spicy Sparks",
            url: "https://esound.app/downloads/source.json",
            note: "ESound and the developer's other apps",
            appCount: 1
        )
    ]

    /// Listings across every recommendation, before de-duplication by bundle ID.
    static var totalListings: Int {
        all.reduce(0) { $0 + $1.appCount }
    }
}
