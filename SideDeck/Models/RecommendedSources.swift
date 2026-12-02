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
            appCount: 38
        ),
        RecommendedSource(
            name: "SideStore Team Picks",
            url: StoreModel.defaultSourceURL,
            note: "Emulators and utilities curated by the SideStore team",
            appCount: 23
        ),
        RecommendedSource(
            name: "Bunduuk's AltStore",
            url: "https://bunduuk.github.io/altstore-source/apps.json",
            note: "Open-source utilities and games, published by their authors",
            appCount: 18
        ),
        RecommendedSource(
            name: "Burrito's AltStore",
            url: "https://website.burrito.software/altstore/channels/burritosource.json",
            note: "Developer's own apps across stable and beta channels",
            appCount: 7
        ),
        RecommendedSource(
            name: "azu0609's repo",
            url: "https://azu0609.github.io/repo/altstore_repo.json",
            note: "Small hand-picked catalog of open-source apps",
            appCount: 7
        ),
        RecommendedSource(
            name: "stux",
            url: "https://alt.stux.me/repo.json",
            note: "Community repo of developer-published builds",
            appCount: 7
        ),
        RecommendedSource(
            name: "AltStore",
            url: "https://apps.altstore.io",
            note: "Delta, Clip and the other apps Riley Testut publishes",
            appCount: 6
        ),
        RecommendedSource(
            name: "Cizzuk",
            url: "https://i.cizzuk.net/altstore/source.pal.json",
            note: "CSE, Deflector and other utilities by the same developer",
            appCount: 6
        ),
        RecommendedSource(
            name: "Zoe the Intern",
            url: "https://raw.githubusercontent.com/zobeez/zoes-source/refs/heads/main/pal_source.json",
            note: "Small first-party catalog",
            appCount: 5
        ),
        RecommendedSource(
            name: "Provenance",
            url: "https://provenance-emu.com/apps.json",
            note: "Multi-system emulator, stable and beta channels",
            appCount: 4
        ),
        RecommendedSource(
            name: "Odyssey",
            url: "https://theodyssey.dev/altstore/odysseysource.json",
            note: "Odyssey team's own builds",
            appCount: 2
        ),
        RecommendedSource(
            name: "TfourJ",
            url: "https://altstore.tfourj.com",
            note: "Developer's own apps",
            appCount: 2
        ),
        RecommendedSource(
            name: "OatmealDome",
            url: "https://altstore.oatmealdome.me",
            note: "DolphiniOS and its beta",
            appCount: 2
        ),
        RecommendedSource(
            name: "Framasoft",
            url: "https://altstore.framasoft.org/source.json",
            note: "PeerTube and the rest of Framasoft's federated apps",
            appCount: 2
        ),
        RecommendedSource(
            name: "UTM",
            url: "https://alt.getutm.app",
            note: "Virtual machines on iPhone and iPad",
            appCount: 2
        ),
        RecommendedSource(
            name: "crystall1ne.dev",
            url: "https://alt.crystall1ne.dev",
            note: "PojavLauncher — Minecraft Java on iOS — and the developer's apps",
            appCount: 2
        ),
        RecommendedSource(
            name: "Foxster",
            url: "https://therealfoxster.github.io/altsource/apps.json",
            note: "Open-source utilities",
            appCount: 2
        ),
        RecommendedSource(
            name: "SalupovTeam",
            url: "https://adp.salupovteam.com/altrepo.json",
            note: "Team's own builds",
            appCount: 2
        ),
        RecommendedSource(
            name: "Aidoku",
            url: "https://raw.githubusercontent.com/Aidoku/Aidoku/altstore/apps.json",
            note: "Open-source manga reader, straight from its repository",
            appCount: 1
        ),
        RecommendedSource(
            name: "Flycast-iOS",
            url: "https://github.com/chachillie/Flycast-iOS/raw/refs/heads/main/flycast-ios.json",
            note: "Dreamcast emulator builds for newer iOS",
            appCount: 1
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
            note: "kSign itself, from its developer — install it here if you want to check a certificate",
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
        ),
        RecommendedSource(
            name: "Stremio",
            url: "https://dl.strem.io/apple/altstore/source.json",
            note: "Stremio's own iOS build",
            appCount: 1
        ),
        RecommendedSource(
            name: "Spark Social",
            url: "https://distribution.sprk.systems/source.json",
            note: "First-party social app",
            appCount: 1
        ),
        RecommendedSource(
            name: "Holos Social",
            url: "https://files.fedilab.app/altstore/pal.json",
            note: "Federated social app published by its project",
            appCount: 1
        ),
        RecommendedSource(
            name: "Volksverpetzer",
            url: "https://vvpapps.b-cdn.net/source.json",
            note: "Publisher's own app",
            appCount: 1
        ),
        RecommendedSource(
            name: "HackerWeb",
            url: "https://alt.hackerwebapp.com/PALSource.json",
            note: "Hacker News reader from its developer",
            appCount: 1
        ),
        RecommendedSource(
            name: "Laoalts",
            url: "https://alts.lao.sb",
            note: "Developer's own builds",
            appCount: 1
        ),
        RecommendedSource(
            name: "Hot Tub",
            url: "https://hottubapp.io/altstore",
            note: "Developer's own app",
            appCount: 1
        ),
        RecommendedSource(
            name: "LiveContainer",
            url: "https://github.com/LiveContainer/LiveContainer/releases/download/1.0/apps.json",
            note: "Runs apps without signing them",
            appCount: 1
        ),
        RecommendedSource(
            name: "JSTorrent",
            url: "https://raw.githubusercontent.com/kzahel/JSTorrent/main/website/public/altstore-source.json",
            note: "BitTorrent client, published by its developer",
            appCount: 1
        ),
        RecommendedSource(
            name: "Mona",
            url: "https://raw.githubusercontent.com/delia-cheminot/mona-hrt/refs/heads/main/ios_source.json",
            note: "First-party health app",
            appCount: 1
        ),
        RecommendedSource(
            name: "SideStore Connect",
            url: "https://connect.sidestore.io/apps.json",
            note: "Apps built around SideStore's connect feature",
            appCount: 8
        ),
        RecommendedSource(
            name: "Winston",
            url: "https://raw.githubusercontent.com/lo-cafe/winston-altstore/main/apps.json",
            note: "Open-source Reddit client from its developer",
            appCount: 1
        ),
        RecommendedSource(
            name: "Moga",
            url: "https://raw.githubusercontent.com/inb4ohnoes/moga-releases/refs/heads/master/moga-pal-source.json",
            note: "Controller companion app, first-party releases",
            appCount: 1
        )
    ]

    /// Listings across every recommendation, before de-duplication by bundle ID.
    static var totalListings: Int {
        all.reduce(0) { $0 + $1.appCount }
    }
}
