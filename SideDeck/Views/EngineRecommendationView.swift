import SwiftUI

/// Shown once, the first time SideDeck runs. Signing with your own certificate
/// in kSign has no free-certificate three-app cap, and it is the only engine
/// SideDeck can hand a download to without a share sheet, so it is recommended.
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
                Text("We recommend kSign")
                    .font(.title2.weight(.bold))

                Text("kSign signs with your own certificate, so the free-certificate three-app limit doesn't apply. It's also the one engine SideDeck can send a build straight to, so downloads open in kSign with no importing.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 10) {
                Button {
                    Haptics.tap()
                    store.setInstallTarget(.kSign)
                    store.markEngineRecommendationSeen()
                    onFinish()
                } label: {
                    Text("Use kSign (Recommended)")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Theme.gradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .foregroundStyle(.white)
                }

                if store.installTarget == .kSign {
                    Text("kSign is already selected.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Button {
                        store.markEngineRecommendationSeen()
                        onFinish()
                    } label: {
                        Text("Keep \(store.installTarget.title)")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .foregroundStyle(.secondary)
                }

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
