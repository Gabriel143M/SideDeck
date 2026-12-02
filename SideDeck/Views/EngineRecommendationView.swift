import SwiftUI

/// Shown once, the first time SideDeck runs: what signing gets you, and the
/// choice between kSign for other apps and SideDeck's own installer.
struct EngineRecommendationView: View {
    @EnvironmentObject private var store: StoreModel
    let onFinish: () -> Void
    @State private var showTutorial = false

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
                Text("Set signing up once")
                    .font(.title2.weight(.bold))

                Text("Import the certificate you already sign with in Settings ▸ Signing and every SideDeck update installs itself — no trip through kSign. Other apps keep opening in kSign by default; switch them to SideDeck whenever you want.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 10) {
                Button {
                    Haptics.tap()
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
                    store.setInstallTarget(.sideDeck)
                    store.markEngineRecommendationSeen()
                    onFinish()
                } label: {
                    Text("Install other apps with SideDeck too")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .foregroundStyle(.secondary)

                Button {
                    Haptics.tap()
                    showTutorial = true
                } label: {
                    Label("Show me the signing setup", systemImage: "list.number")
                        .font(.footnote.weight(.medium))
                }

                Text("You can change this any time in Settings → Install engine.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)
        }
        .padding(24)
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $showTutorial) {
            SigningTutorialView()
        }
    }
}

#Preview {
    EngineRecommendationView(onFinish: {})
        .environmentObject(StoreModel())
}
