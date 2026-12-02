import SwiftUI

/// Shown once, the first time SideDeck runs. SideDeck's own signer installs
/// straight to the Home Screen with no other app and no free-certificate
/// three-app cap, so it is what the app points at first.
struct EngineRecommendationView: View {
    @EnvironmentObject private var store: StoreModel
    let onFinish: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 8)

            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Theme.gradient)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 108, height: 108)
            .shadow(color: Theme.accent.opacity(0.35), radius: 18, y: 8)

            VStack(spacing: 10) {
                Text("Install straight from SideDeck")
                    .font(.title2.weight(.bold))

                Text("Import the certificate and profile you already sign with in Settings ▸ Signing, and SideDeck signs every app and update itself and hands it to iOS — nothing lands on the Home Screen through another app. One trust profile for SideDeck's local certificate is all it needs, and you're set for good.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 10) {
                Button {
                    Haptics.tap()
                    store.setInstallTarget(.sideDeck)
                    store.markEngineRecommendationSeen()
                    onFinish()
                } label: {
                    Text("Got it")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Theme.gradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .foregroundStyle(.white)
                }

                Button {
                    store.setInstallTarget(.kSign)
                    store.markEngineRecommendationSeen()
                    onFinish()
                } label: {
                    Text("Use kSign instead")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .foregroundStyle(.secondary)

                Text("You can change this any time in Settings → Install engine.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)
        }
        .padding(24)
        .background(Color(.systemGroupedBackground))
    }
}

#Preview {
    EngineRecommendationView(onFinish: {})
        .environmentObject(StoreModel())
}
