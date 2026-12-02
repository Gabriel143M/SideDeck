import SwiftUI

/// The signing walkthrough shown while setting up: what files you need, where
/// they go, the one-time trust profile, and the check that it all works.
struct SigningTutorialView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0

    private struct Step {
        let symbol: String
        let title: String
        let body: String
        let note: String?
    }

    private let steps: [Step] = [
        Step(symbol: "key.horizontal.fill",
             title: "Get your two signing files",
             body: "You need the certificate you already sign with: a .p12 file plus its password, and a .mobileprovision profile. Your certificate issuer sends both, and an Apple Developer account can download them from developer.apple.com.",
             note: "Already signing with kSign? Use that same .p12 — kSign's own copy stays inside kSign, so keep the original files."),
        Step(symbol: "square.and.arrow.down.fill",
             title: "Import the .p12",
             body: "Open Settings ▸ Signing, type the certificate password in the password field, then tap Import .p12 certificate and pick the file.",
             note: "The files stay on this iPhone. SideDeck signs locally and never uploads them."),
        Step(symbol: "doc.badge.gearshape.fill",
             title: "Import the .mobileprovision",
             body: "On the same screen tap Import .mobileprovision. A wildcard App ID (TEAMID.*) signs any app; a locked App ID can only sign its own bundle, and SideDeck renames an app to match when it has to.",
             note: "A free Apple ID profile expires after 7 days — import the new one when it does."),
        Step(symbol: "checkmark.shield.fill",
             title: "Trust SideDeck's installer",
             body: "iOS only installs from an HTTPS address it trusts, so SideDeck runs a tiny server on this iPhone. Tap Install trust profile, install it, then enable it in Settings ▸ General ▸ About ▸ Certificate Trust Settings.",
             note: "One-time step. Until it is on, installs stop with “iOS doesn't trust SideDeck's local certificate yet”."),
        Step(symbol: "bolt.horizontal.circle.fill",
             title: "Check it, then choose your engine",
             body: "Back on the Signing screen tap Test local install. “Ready” means SideDeck can install straight to the Home Screen. Settings ▸ Install engine decides what happens with other apps: kSign by default, or SideDeck itself.",
             note: "SideDeck's own updates always install in-app once a certificate is imported, whichever engine you pick.")
    ]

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
            .navigationTitle("Signing setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func page(_ step: Step, number: Int) -> some View {
        ScrollView {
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

                Text("Step \(number) of \(steps.count)")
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
