import SwiftUI
import UIKit

// MARK: - App icon

struct IconView: View {
    let url: String?
    let name: String
    var size: CGFloat = 68

    var body: some View {
        ZStack {
            if let resolved = displayURL {
                AsyncImage(url: resolved) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.235, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    /// Developer avatars are photographs of people, not app icons, so those
    /// URLs are dropped and the tile below is drawn instead.
    private var displayURL: URL? {
        guard let url, !AppIconPolicy.isPersonalPhoto(url) else { return nil }
        return webURL(url)
    }

    private var placeholder: some View {
        ZStack {
            Theme.gradient
            Text(initials)
                .font(.system(size: size * 0.34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .padding(size * 0.12)
        }
    }

    private var initials: String {
        let letters = name
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map(String.init)
            .joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }
}

// MARK: - Store tile

struct AppTile: View {
    let hit: AppHit

    var body: some View {
        VStack(spacing: 7) {
            IconView(url: hit.app.iconURL, name: hit.app.name, size: 66)
            Text(hit.app.name)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
            Text(hit.app.developerName ?? hit.sourceName)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Featured card

struct FeatureCard: View {
    let hit: AppHit

    var body: some View {
        HStack(spacing: 12) {
            IconView(url: hit.app.iconURL, name: hit.app.name, size: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(hit.app.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(hit.app.subtitle ?? hit.app.developerName ?? hit.sourceName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
        }
        .frame(width: 236, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}

// MARK: - Launcher tile

struct LauncherTile: View {
    let entry: LauncherEntry

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: entry.colorHex), Color(hex: entry.colorHex).opacity(0.72)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                Image(systemName: entry.symbol)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 62, height: 62)
            .shadow(color: Color(hex: entry.colorHex).opacity(0.35), radius: 6, y: 3)

            Text(entry.name)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
        }
    }
}

// MARK: - Bits

struct SectionHeader: View {
    let title: String
    var subtitle: String?
    var symbol: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
                Text(title)
                    .font(.title3.weight(.bold))
            }
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .padding(.vertical, 11)
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCorner, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}
