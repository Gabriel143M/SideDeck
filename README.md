# SideDeck

A custom App-Store-style front end **and** launcher for a sideloaded iPhone, built on
[SideStore](https://sidestore.io). It browses SideStore sources (emulators, games,
utilities, FOSS apps), opens the apps you already have, and hands any IPA to kSign,
SideStore, AltStore, ESign or LiveContainer with one tap. **kSign is the default** — it
signs with your own certificate, so the free-account three-app cap does not apply.

- **SwiftUI**, no third-party dependencies, deployment target **iOS 16.0** (runs on
  iPhone 14 / iOS 27 and anything newer).
- **Four sources are seeded on first launch** so Browse is populated immediately:
  AltGallery (116 open-source apps), Kevin's GitHub Sideload (37), SideStore's Team Picks
  (23) and AltStore itself (6) — roughly 180 listings, ~160 unique apps.
- **26 recommended sources** are one tap away in Sources, adding Provenance, UTM,
  DolphiniOS, PojavLauncher, Geode, Flycast, Manic EMU, StikDebug, RetroSekai, iSH,
  PokeMMO, Feather, SideStore, Taurine, kSign, RetroArch, Artemis, Framasoft, Cizzuk,
  iPhanpy, Pixelfed and Spicy Sparks. ~216 listings in total, every URL checked
  on 2 December 2026.
- Only catalogs whose apps are built and published by their own developers are listed.
  The large "complete" repositories (apptesters, CyPwn, Omni, QuantumSource) are signing-
  service mirrors of paid App Store apps, so they are deliberately excluded.
- Add unlimited sources of your own. Nothing is bundled that could point at a dead link.

## The one thing iOS will not let an app do

iOS gives apps no API to install another app. Every "iOS app store" outside the App Store
works this way, and so does SideDeck: it builds the SideStore deep link

```
sidestore://install?url=<direct .ipa link>
```

and SideStore does the download, signing (with *your* Apple ID) and installation.
SideDeck never touches your Apple ID or certificate. That is also why SideStore has to be
installed first — see [Install it on the iPhone](#install-it-on-the-iphone).

Engines that import a **file** instead of a link get the IPA a different way: SideDeck
downloads it to the temporary directory and opens the **share sheet**, so you pick the app
that should receive it.

- **kSign** — recommended and selected by default. SideDeck opens
  `ksign://install/<ipa>` so kSign downloads the build itself and signs it with the
  `.p12` + `.mobileprovision` you already have: no share sheet, no manual import, no
  three-app limit. Sources also go straight to kSign with `ksign://source/<url>`.
- **ESign** — signs the IPA with a `.p12` + `.mobileprovision` you already have and
  installs it. Share the file to ESign, then tap the IPA ▸ *Signature* ▸ *Install*.
- **LiveContainer** — runs the app inside itself with no separate signature at all.
  Share the file to LiveContainer (or save it to Files first) and import it there.

All three are chosen in **Settings ▸ Install engine** and drive every Install button in the
app. kSign is pre-selected on first launch, and an install that predates it is moved to
kSign once. The first launch also opens a one-screen note that recommends kSign and
explains why; it appears once and can be dismissed without changing anything.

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
| **Launcher** | Your own grid of shortcuts. Tap to open; long-press to edit. Apps that aren't installed fall back to their App Store listing. |
| **Sources** | Add any AltStore/SideStore source URL, or one tap from 13 verified recommendations (~197 listings), refresh, delete. |
| **Settings** | Pick the install engine (kSign / SideStore / AltStore / ESign / LiveContainer / Safari), install any IPA by pasting its link, restore built-in shortcuts, clear caches. |

Bundled shortcuts cover the system apps (App Store, Messages, Mail, Maps, Photos, Files,
Shortcuts) and everyday apps (Instagram, YouTube, Spotify, TikTok, Discord, Snapchat,
Reddit, X, Threads, WhatsApp, Telegram, Netflix, Twitch, Google Maps, Uber).

## Updates

SideDeck reads the newest GitHub Release on launch. With **kSign** selected and
*Update automatically with kSign* on (**Settings ▸ Updates**, on by default), a newer
release opens `ksign://install/<ipa>` by itself: kSign downloads the build, imports it and
opens the sign screen. Tap **Sign & Install** and iOS installs it over the copy you have.
There is no share sheet and no file import.

With SideStore, AltStore, ESign or LiveContainer selected, the same release shows a
**Get x.y.z** button that downloads the IPA and hands it to that engine instead. SideDeck
never signs or installs anything itself — iOS gives no app a way to press another app's
buttons, so the tap inside kSign is the last step.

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
SideDeck/
  App/SideDeckApp.swift     entry point
  Core/                     StoreModel (state + networking), Installer (engines + deep
                            links), InstallController (IPA download + handoff), Theme
  Models/                   AltSource v2 Codable models, LauncherEntry + built-in shortcuts
  Views/                    Browse, AppDetail, Launcher, Sources, Settings, components
  Resources/Assets.xcassets app icon + accent colour
.github/workflows/          builds the unsigned IPA on macOS
store/example-source.json   source-file template
```

Change `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` if you ever want a second copy
installed next to this one.

## Troubleshooting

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
environment, so the Swift was **not compiled here** and no `.ipa` exists in this folder —
the GitHub Actions workflow above produces it. JSON files were validated; the SwiftUI code
has not been run or unit-tested, and it has not been tested on a physical iOS 27 device.
