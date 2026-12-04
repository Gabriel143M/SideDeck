import SwiftUI

/// The walkthrough shown while setting up: where kSign comes from, what files
/// your certificate is made of, where they go, the one-time trust profile, and
/// the check that SideDeck can install without any other app.
struct SigningTutorialView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0

    private struct Step {
        let symbol: String
        let title: String
        let body: String
        let note: String?
        let link: URL?
    }

    private let kSignURL = URL(string: "https://github.com/Nyasami/Ksign")!
    private let appleURL = URL(string: "https://developer.apple.com/account/resources/certificates/list")!

    private var steps: [Step] {
        [
            Step(symbol: "shippingbox.fill",
                 title: "Where kSign comes from",
                 body: "kSign is the signer most people already use. Its builds are published by its developer at github.com/Nyasami/Ksign, and its source is already in Sources — open it there and tap Install to put kSign on this iPhone.",
                 note: "SideDeck installs by itself and never opens kSign on its own. To hand installs to kSign instead, pick it in Settings ▸ Install engine.",
                 link: kSignURL),
            Step(symbol: "square.and.arrow.up.fill",
                 title: "What kSign can and can't give you",
                 body: "kSign signs with a certificate it keeps in its own storage. Newer kSign builds show it on a Certificates screen, and if yours has a Share button next to it, sharing that to SideDeck is the shortest route: SideDeck opens on its import screen with the file already there. Many builds have no such button, and then kSign genuinely cannot hand the file out — iOS keeps that key inside kSign and no other app can read it.",
                 note: "That part is not something SideDeck can code around. If kSign won't share it, the same certificate has to come from whoever issued it: a signing service's dashboard, or your Apple Developer account. The next two steps cover both, and you never need kSign's exact file — any certificate that can sign apps will do.",
                 link: nil),
            Step(symbol: "folder.badge.gearshape",
                 title: "It may already be in Files",
                 body: "A certificate usually arrives as a download, not inside an app. Open the Files app and look in Downloads, On My iPhone, iCloud Drive and your Mail attachments for a file ending in .p12 (or .pfx) and one ending in .mobileprovision. Long-press the .p12 ▸ Share ▸ SideDeck and it opens on the import screen — kSign is never involved.",
                 note: "Signing services hand these out on their dashboard, and Apple hands out the profile. If a pair is sitting in Downloads, that is all you need: no kSign, no export.",
                 link: nil),
            Step(symbol: "person.badge.key.fill",
                 title: "Or get them from Apple",
                 body: "On developer.apple.com open Certificates, Identifiers & Profiles. In Certificates tap + and choose Apple Distribution: it wants a certificate signing request, made in Keychain Access on a Mac (Certificate Assistant ▸ Request a Certificate…) or with OpenSSL. Download the .cer, open it to add it to Keychain, then right-click the certificate ▸ Export ▸ .p12 and pick a password. In Profiles tap + to get the matching .mobileprovision for that certificate and your device.",
                 note: "A free Apple ID gives 7-day profiles, a paid developer account gives a year, enterprise certificates come from an organisation. Apple decides that, not SideDeck.",
                 link: appleURL),
            Step(symbol: "key.fill",
                 title: "What the password is",
                 body: "The password belongs to the .p12, not to Apple or to SideDeck: it is the one chosen when the file was exported, or the one written next to the download on a signing service's dashboard. It is used on this iPhone only and is kept in the Keychain. If the file was exported with no password, leave the field empty.",
                 note: "Wrong password reads as “that password doesn't open this certificate” — nothing is lost, just try again.",
                 link: nil),
            Step(symbol: "checkmark.seal.fill",
                 title: "Most apps need no certificate",
                 body: "Listings usually ship a build Apple has already signed, and iOS installs those exactly as they are — SideDeck downloads it, serves it over the local address and iOS puts it on the Home Screen. Install any app first: if it works, you never need a certificate for it.",
                 note: "The one-time trust profile later in this guide is still required, because iOS only installs from an HTTPS address it trusts.",
                 link: nil),
            Step(symbol: "key.horizontal.fill",
                 title: "A certificate is only for the rest",
                 body: "A build that ships unsigned, or whose signing profile has expired, has to be re-signed before iOS accepts it. For those, import a .p12 plus its .mobileprovision — your certificate issuer sends both, and an Apple Developer account can download them from developer.apple.com.",
                 note: "A certificate imported inside kSign stays inside kSign's sandbox, so SideDeck can't read it on its own — share the file across, as the previous steps show. Builds that need no signing at all never ask for it.",
                 link: nil),
            Step(symbol: "square.and.arrow.down.fill",
                 title: "Import the .p12 (only if you need it)",
                 body: "Open Settings ▸ Signing, type the certificate password in the password field, then tap Import .p12 certificate and pick the file.",
                 note: "The files stay on this iPhone. SideDeck signs locally and never uploads them.",
                 link: nil),
            Step(symbol: "doc.badge.gearshape.fill",
                 title: "Import the .mobileprovision",
                 body: "On the same screen tap Import .mobileprovision. A wildcard App ID (TEAMID.*) signs any app; a locked App ID can only sign its own bundle, and SideDeck renames an app to match when it has to.",
                 note: "A free Apple ID profile expires after 7 days — import the new one when it does.",
                 link: nil),
            Step(symbol: "checkmark.shield.fill",
                 title: "Trust SideDeck's installer",
                 body: "iOS only installs from an HTTPS address it trusts, so SideDeck runs a tiny server on this iPhone. Tap Install trust profile, install it, then enable it in Settings ▸ General ▸ About ▸ Certificate Trust Settings.",
                 note: "One-time step. Until it is on, installs stop with “iOS doesn't trust SideDeck's local certificate yet”.",
                 link: nil),
            Step(symbol: "bolt.horizontal.circle.fill",
                 title: "Check it works",
                 body: "Back on the Signing screen tap Test local install. “Ready” means SideDeck can sign and install straight to the Home Screen.",
                 note: nil,
                 link: nil),
            Step(symbol: "checkmark.seal.fill",
                 title: "From here, everything is in-app",
                 body: "Tap Install on any app in Browse and SideDeck downloads it, signs it when it has to, serves it over the local server and hands it to iOS. When a build has to be signed and no certificate is imported here, SideDeck doesn't stop you: it opens the share sheet so kSign can sign and install it. That includes SideDeck's own GitHub updates, which always ship unsigned.",
                 note: "So a certificate is never required: without one, kSign does the signing from the share sheet; import the .p12 once and SideDeck signs by itself — updates included, in place, with kSign never opened again.",
                 link: nil)
        ]
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TabView(selection: $step) {
                    ForEach(steps.indices, id: \.self) { index in
                        page(steps[index], number: index + 1)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                footer
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Setup guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func page(_ step: Step, number: Int) -> some View {
        let total = steps.count
        return ScrollView {
            VStack(spacing: 18) {
                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Theme.gradient)
                    Image(systemName: step.symbol)
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 96, height: 96)
                .shadow(color: Theme.accent.opacity(0.3), radius: 14, y: 6)
                .padding(.top, 24)

                Text("Step \(number) of \(total)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)

                Text(step.title)
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)

                Text(step.body)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if let link = step.link {
                    Link(destination: link) {
                        Label(link == kSignURL ? "Open kSign's releases" : "Open developer.apple.com",
                              systemImage: "arrow.up.right.square")
                            .font(.footnote.weight(.semibold))
                    }
                }

                if let note = step.note {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .background(Color(.secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            HStack(spacing: 7) {
                ForEach(steps.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == step ? Theme.accent : Color.primary.opacity(0.15))
                        .frame(width: index == step ? 20 : 7, height: 7)
                        .animation(.easeInOut(duration: 0.2), value: step)
                }
            }

            HStack(spacing: 12) {
                if step > 0 {
                    Button("Back") {
                        withAnimation { step -= 1 }
                    }
                    .buttonStyle(.bordered)
                }

                Button(step == steps.count - 1 ? "Done" : "Next") {
                    Haptics.tap()
                    if step == steps.count - 1 {
                        dismiss()
                    } else {
                        withAnimation { step += 1 }
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(20)
        .background(.regularMaterial)
    }
}

#Preview {
    SigningTutorialView()
}
