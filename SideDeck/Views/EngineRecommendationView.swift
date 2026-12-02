import SwiftUI

/// Shown once, the first time SideDeck runs: what signing gets you, and the
/// walkthrough that puts the certificate in SideDeck.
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

                Text("Import the certificate you already sign with and SideDeck installs every app and update itself, straight to the Home Screen. kSign is never opened — you only need its builds if you want to check your certificate elsewhere.")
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
                    Haptics.tap()
                    showTutorial = true
                } label: {
                    Text("Show me the setup")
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
        .sheet(isPresented: $showTutorial) {
            SigningTutorialView()
        }
    }
}

#Preview {
    EngineRecommendationView(onFinish: {})
        .environmentObject(StoreModel())
}
