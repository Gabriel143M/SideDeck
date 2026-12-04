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
            LinearGradient(colors: placeholderColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(initials)
                .font(.system(size: size * 0.34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .padding(size * 0.12)
        }
    }

    /// A tile with no artwork still has to look like a different app from the
    /// next one, so the colour comes from the name rather than one fixed ramp.
    private var placeholderColors: [Color] {
        let ramp: [(String, String)] = [
            ("#8B5CF6", "#22D3EE"), ("#F97316", "#DB2777"), ("#0EA5E9", "#22C55E"),
            ("#F43F5E", "#8B5CF6"), ("#14B8A6", "#0EA5E9"), ("#EAB308", "#F97316"),
            ("#6366F1", "#EC4899"), ("#22C55E", "#15803D"), ("#06B6D4", "#3B82F6")
        ]
        var hash = 5381
        for byte in (name + "·" + (url ?? "")).utf8 {
            hash = (hash &* 33) &+ Int(byte)
        }
        let index = (hash % ramp.count + ramp.count) % ramp.count
        return [Color(hex: ramp[index].0), Color(hex: ramp[index].1)]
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
    /// Apple's artwork for this app when its own source shipped none.
    var iconURL: String? = nil

    var body: some View {
        VStack(spacing: 7) {
            IconView(url: iconURL ?? hit.app.iconURL, name: hit.app.name, size: 66)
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
    var iconURL: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            IconView(url: iconURL ?? hit.app.iconURL, name: hit.app.name, size: 56)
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
