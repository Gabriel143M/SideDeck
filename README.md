# SideDeck

A custom App-Store-style front end **and** launcher for a sideloaded iPhone, built on
[SideStore](https://sidestore.io). It browses SideStore sources (emulators, games,
utilities, FOSS apps), opens the apps you already have, and installs any IPA with your own
certificate — either itself, straight to the Home Screen, or through kSign, SideStore,
AltStore, ESign or LiveContainer with one tap.

- **SwiftUI**, deployment target **iOS 16.0** (runs on iPhone 14 / iOS 27 and anything
  newer). The only dependencies are [zsign](https://github.com/khcrysalis/Zsign-Package)
  (on-device code signing) and [ZIPFoundation](https://github.com/weichsel/ZIPFoundation)
  (unpacking and repacking IPAs).
- **51 sources are seeded on first launch**: every GitHub project that publishes its own
  `.ipa`, plus 50 first-party source documents (AltGallery, Kevin's GitHub Sideload,
  SideStore Team Picks, Provenance, UTM, DolphiniOS, PojavLauncher, Flycast, Manic EMU,
  StikDebug, iSH, PokeMMO, Feather, kSign, RetroArch, Artemis, Framasoft and more).
  Every URL was checked on 4 December 2026.
- **The App Store tab is a shop of `.ipa` files**, not a window on Apple's store. Every
  listing in it can be downloaded, signed with your certificate and installed; there are
  no App Store links and nothing that cannot be installed from a file. It also keeps the
  apps SideDeck installed and shows an **Updates** section when a source has a newer
  build, which installs in the app just like a first install.
- Only catalogs whose apps are built and published by their own developers are listed.
  The large "complete" repositories (apptesters, CyPwn, Omni, QuantumSource) are signing-
  service mirrors of paid App Store apps, so they are deliberately excluded.
- **Patched App Store copies are filtered out on the way in.** A listing filed under an
  App Store bundle id (a tweaked Instagram, Discord mods, a YouTube with the ads removed)
  is somebody else's binary, not an app its developer publishes, and SideDeck signs
  whatever it installs — so those never reach the shop.
- Add unlimited sources of your own. Nothing is bundled that could point at a dead link.

## How installing works

iOS has no API that lets one app install another — but it does have its own installer.
Hand `itms-services` an HTTPS manifest and a signed IPA and iOS puts the app on the Home
Screen itself. SideDeck does that in-app, so no other app is needed.

### Straight to the Home Screen (built in)

SideDeck signs with **your** certificate and serves the result to iOS from a tiny HTTPS
server inside the app.

1. **Settings ▸ Direct installs ▸ Signing** — type the `.p12` password, import the `.p12`,
   then import the matching `.mobileprovision`.
2. Tap **Install trust profile**. iOS downloads the profile: install it under
   **Settings ▸ Profile Downloaded**, then switch it on in
   **Settings ▸ General ▸ About ▸ Certificate Trust Settings**.
3. Back in **Settings ▸ Signing**, tap **Test local install**. It must say **Ready**.
4. Install anything from Browse. iOS shows its normal confirmation — tap **Install** and
   keep SideDeck open while it finishes.

Why the profile is needed: Apple only installs from an HTTPS address the phone already
trusts, and a plain HTTP URL or an untrusted certificate is rejected before anything
appears. The profile adds SideDeck's own certificate authority, name-constrained to
`sidedeck.backloop.dev` — a name that resolves to `127.0.0.1`. It can only ever vouch for
that one loopback address, it cannot sign apps, and it has nothing to do with your Apple
certificate. The CA's private key is **not** in this repository — run
`sh Scripts/make-local-pki.sh` to mint your own. The 800-day leaf certificate and its key
do ship inside the app so the server starts with no setup.

What remains, and no app can remove it: the IPA has to be signed with a certificate whose
profile covers the device (a free Apple ID profile expires after 7 days), iOS always shows
its own install confirmation, and SideDeck has to stay in the foreground while the
install runs.

### Other engines

Pick one in **Settings ▸ Install engine** if you would rather hand the IPA over:

- **kSign** — opens `ksign://install/<ipa>` so kSign downloads the build itself and signs
  it with the `.p12` + `.mobileprovision` you already have: no share sheet, no manual
  import, no three-app limit. Sources also go straight to kSign with
  `ksign://source/<url>`. Selected by default until you import a certificate.
- **SideStore / AltStore** — SideDeck builds `sidestore://install?url=<direct .ipa link>`
  (or the AltStore equivalent) and that app does the download, signing and installation.
  SideStore has to be installed first — see [Install it on the iPhone](#install-it-on-the-iphone).
- **ESign** — signs the IPA with a `.p12` + `.mobileprovision` you already have. SideDeck
downloads the file and opens the share sheet; pick ESign, then tap the IPA ▸
  *Signature* ▸ *Install*.
- **LiveContainer** — runs the app inside itself with no separate signature at all.
  Share the file to LiveContainer (or save it to Files first) and import it there.
- **Safari** — only opens the link; you install it by hand.

Engines that import a **file** instead of a link get the IPA a different way: SideDeck
downloads it to the temporary directory and opens the **share sheet**, so you pick the app
that should receive it. Every Install button in the app follows whichever engine is
selected. The first launch also opens a one-screen note that recommends kSign and explains
why; it appears once and can be dismissed without changing anything.

## Get the .ipa (no Mac needed)

The `.ipa` is built on GitHub's macOS runners, because building an iOS app needs Xcode.

1. Create an empty repo on GitHub, then from this folder:

   ```bash
   git init
   git add .
   git commit -m "SideDeck"
   git branch -M main
   git remote add origin https://github.com/<you>/<repo>.git
   git push -u origin main
   ```

2. On GitHub: **Actions → Build IPA → Run workflow** (it also runs on every push).
3. Wait ~3–5 minutes for the green tick.
4. Open the run → **Artifacts** → **SideDeck-unsigned-ipa** → download the zip.
5. Unzip it on the iPhone (Files app) to get **`SideDeck.ipa`**.

The IPA is **unsigned on purpose** — SideStore re-signs it with your own certificate.

### If you do have a Mac

```bash
brew install xcodegen
xcodegen generate
open SideDeck.xcodeproj
```

Pick your team under *Signing & Capabilities*, then **Product ▸ Archive ▸ Distribute App**.
(SideDeck is also perfectly runnable straight from Xcode onto the device.)

## Install it on the iPhone

1. Install **SideStore** by following <https://docs.sidestore.io> — this needs a computer
   once for pairing.
2. Open SideStore → **My Apps** → **+** → choose `SideDeck.ipa` → sign in with your
   Apple ID.
3. Approve the developer profile in **Settings ▸ General ▸ VPN & Device Management**.
4. Keep the **LocalDevVPN** profile connected so SideStore can refresh apps in the
   background (free Apple IDs expire after 7 days).

A free Apple ID can have **3 sideloaded apps** at a time. SideDeck itself takes one slot,
so plan for two more — or use a paid developer account for more.

## Using it

| Tab | What it does |
| --- | --- |
| **Browse** | Every app from every source, searchable. Tap for details, screenshots, version, size and **Install**. |
| **App Store** | The whole catalog as installable `.ipa` files: all 51 sources merged, de-duplicated into one listing per app, and filed by category. A **Popular apps** rail opens the tab with the names people know (Telegram, Spotube, Moonlight, Delta, PPSSPP, UTM, iSH, Jellyfin, Aidoku, Audion, Plasma and the rest), then every app follows by category. Every row shows the version and the size of the file you would download, and an **Updates** section lists newer builds of the apps you installed — one tap replaces them in place. |
| **Sources** | Add any AltStore/SideStore source URL, or one tap from 50 verified recommendations, refresh, delete. |
| **Settings** | Pick the install engine (SideDeck / kSign / SideStore / AltStore / ESign / LiveContainer / Safari), import your signing certificate, install any IPA by pasting its link, restore built-in shortcuts, clear caches. |

Bundled shortcuts cover the system apps (App Store, Messages, Mail, Maps, Photos, Files,
Shortcuts) and everyday apps (Instagram, YouTube, Spotify, TikTok, Discord, Snapchat,
Reddit, X, Threads, WhatsApp, Telegram, Netflix, Twitch, Google Maps, Uber).

## Updates

SideDeck reads the newest GitHub Release on launch. With **kSign** selected and
*Update automatically with kSign* on (**Settings ▸ Updates**, on by default), a newer
release opens `ksign://install/<ipa>` by itself: kSign downloads the build, imports it and
opens the sign screen. Tap **Sign & Install** and iOS installs it over the copy you have.
There is no share sheet and no file import.

With **SideDeck** or one of the other engines selected, the same release shows a
**Get x.y.z** button that downloads the IPA, signs it with your certificate and hands it
to the installer (or to the engine you picked). Updating SideDeck with SideDeck works like
any other app: iOS installs the new build over the running one.

To publish a version, tag it — the workflow takes the version from the tag:

```bash
git tag v1.1.0
git push origin v1.1.0
```

`.github/workflows/release.yml` builds the unsigned IPA on macOS and attaches
`SideDeck.ipa` to the Release. The updater compares `CFBundleShortVersionString` against
the tag, so there is no version to bump by hand.

## Make your own store

`store/example-source.json` is a ready AltStore/SideStore source file (schema v2). Edit it,
host it anywhere as raw JSON, then add it in **Sources → Add source by URL**, or share it
with a one-tap link:

```
sidestore://source?url=https://your.host/source.json
```

Rules that matter when you edit it:

- `bundleIdentifier` must match the IPA's `CFBundleIdentifier` exactly.
- `version` / `buildVersion` must match `CFBundleShortVersionString` / `CFBundleVersion`.
- `downloadURL` must be a **direct** `.ipa` link, and `size` is in bytes.
- Newest version first in the `versions` array.
- An entry carrying `marketplaceID` is treated as an AltStore PAL source and SideStore
  will refuse the whole source — leave it out.

## Project layout

```
project.yml                 XcodeGen spec (target, bundle id, Info.plist keys, URL schemes)
Supporting/Info.plist       generated by `xcodegen generate`
Scripts/make-local-pki.sh   creates the loopback install CA and leaf certificate
Resources/LocalInstall/     leaf .p12, CA .cer, CA .mobileconfig (bundled into the app)
SideDeck/
  App/SideDeckApp.swift     entry point
  Core/                     StoreModel (state + networking), IPAStore (the App Store tab's
                            .ipa catalog), Installer (engines + deep links),
                            InstallController (download + routing), Theme
  Core/Signing/             SigningStore (certificate + Keychain), ProvisioningProfile,
                            IPASigner (unzip ▸ zsign ▸ repack)
  Core/Install/             LocalHTTPServer, LocalTLSIdentity, LocalInstallService
                            (loopback HTTPS + itms-services hand-off)
  Models/                   AltSource v2 Codable models, LauncherEntry + built-in shortcuts
  Views/                    Browse, App Store, AppDetail, Sources, Settings, Signing,
                            UpdateSheet, DocumentPicker, components
  Resources/Assets.xcassets app icon + accent colour
.github/workflows/          builds the unsigned IPA on macOS
store/example-source.json   source-file template
```

Change `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` if you ever want a second copy
installed next to this one.

## Troubleshooting

- **Install with SideDeck does nothing** — the trust profile isn't enabled. Settings ▸
  General ▸ About ▸ Certificate Trust Settings must show *SideDeck Local Installer CA*
  switched on, and **Settings ▸ Signing ▸ Test local install** must say *Ready*.
- **"Signing failed"** — the `.p12` and the `.mobileprovision` are not a pair, or the
  profile was revoked. Export both again from the same signing service.
- **"Your certificate is locked to …"** — that profile has a fixed App ID. Use one with a
  wildcard App ID (`TEAMID.*`), which is what lets a signer install apps by other
  developers.
- **The install stops when I leave SideDeck** — iOS suspends the app and its local server.
  Keep SideDeck open until the Home Screen shows the new icon.
- **"SideStore isn't installed" alert** — SideDeck copies the IPA link for you. Install
  SideStore, then paste that link into **Settings → Install any IPA**.
- **A source won't load** — it must be reachable raw JSON. Check with
  `curl -sI https://host/source.json | head -5`.
- **Install does nothing** — make sure LocalDevVPN is connected, then try again from
  SideStore itself (My Apps → +).
- **ESign or LiveContainer never appears in the share sheet** — SideDeck only opens the
  sheet once the IPA has finished downloading; a slow or huge build shows the progress
  pill first. The sheet also only lists apps that accept `.ipa` files.
- **The app won't open inside LiveContainer** — that is app-specific; check
  LiveContainer's compatibility issues. A build that runs from SideStore is not
  guaranteed to run there.
- **App stops opening after a week** — that's iOS expiring a free-account signature; open
  SideStore and let it refresh.

## What was and wasn't verified

Written and structured on Windows. There is no Xcode, Swift toolchain or Mac in this
environment, so the Swift was **not compiled here**; the GitHub Actions workflow above
builds the IPA. JSON files were validated.

What the built-in installer relies on, and where each part comes from:

- Apple's rule that an install manifest must be served over HTTPS with a certificate the
  device trusts, and that a TLS server certificate may be valid for at most 825 days
  ([Apple: certificate requirements](https://support.apple.com/en-us/103769)) — hence the
  800-day leaf and the one-time CA profile.
- The `itms-services` manifest format (`software-package`, `display-image`,
  `full-size-image` plus bundle metadata) that iOS's installer is documented to accept.
- The loopback-host certificate pattern: a name-constrained CA for a hostname that
  resolves to `127.0.0.1`, which is the same approach the maintained kSign fork uses.

Not verified: the app has not been compiled or run on a physical device in this
environment, so the signing step, the trust profile and the hand-off are untested here.
Everything after the tap is iOS's own installer, which either accepts the signature and
installs or shows its reason for refusing.
