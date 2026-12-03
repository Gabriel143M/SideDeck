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

    private var steps: [Step] {
        [
            Step(symbol: "shippingbox.fill",
                 title: "Where kSign comes from",
                 body: "kSign is the signer most people already use. Its builds are published by its developer at github.com/Nyasami/Ksign, and its source is already in Sources — open it there and tap Install to put kSign on this iPhone.",
                 note: "SideDeck installs by itself and never opens kSign on its own. To hand installs to kSign instead, pick it in Settings ▸ Install engine.",
                 link: kSignURL),
            Step(symbol: "checkmark.seal.fill",
                 title: "Most apps need no certificate",
                 body: "Listings usually ship a build Apple has already signed, and iOS installs those exactly as they are — SideDeck downloads it, serves it over the local address and iOS puts it on the Home Screen. Install any app first: if it works, you never need a certificate for it.",
                 note: "The one-time trust profile later in this guide is still required, because iOS only installs from an HTTPS address it trusts.",
                 link: nil),
            Step(symbol: "key.horizontal.fill",
                 title: "A certificate is only for the rest",
                 body: "A build that ships unsigned, or whose signing profile has expired, has to be re-signed before iOS accepts it. For those, import a .p12 plus its .mobileprovision — your certificate issuer sends both, and an Apple Developer account can download them from developer.apple.com.",
                 note: "A certificate imported inside kSign stays inside kSign's sandbox — SideDeck cannot read it. Ask your issuer for the original .p12 and .mobileprovision.",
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
                 body: "Tap Install on any app in Browse and SideDeck downloads it, signs it when it has to, serves it over the local server and hands it to iOS. SideDeck's own releases ship unsigned, so their in-place updates are the one thing that always needs a certificate.",
                 note: "kSign is only used if you pick it in Settings ▸ Install engine — the default stays SideDeck's own installer, for apps and for its own updates.",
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
                        Label("Open kSign's releases", systemImage: "arrow.up.right.square")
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
