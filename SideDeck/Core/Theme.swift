import SwiftUI
import UIKit

enum Theme {
    static let accent = Color(hex: "#7C5CFF")
    static let accentAlt = Color(hex: "#22D3EE")
    static let cardCorner: CGFloat = 22

    static let gradient = LinearGradient(
        colors: [Color(hex: "#8B5CF6"), Color(hex: "#22D3EE")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

extension Color {
    /// Accepts "#RRGGBB" or "#RRGGBBAA" (leading "#" optional).
    /// Unparseable input falls back to `fallback`, or the accent tint.
    ///
    /// The fallback must stay a literal: defaulting it to `Theme.accent` would
    /// re-enter this initialiser while `Theme.accent` is still being built.
    init(hex: String, fallback: Color? = nil) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }

        guard (text.count == 6 || text.count == 8), text.allSatisfy({ $0.isHexDigit }) else {
            self = fallback ?? Color(.sRGB, red: 0.486, green: 0.361, blue: 1, opacity: 1)
            return
        }

        var value: UInt64 = 0
        Scanner(string: text).scanHexInt64(&value)

        let red: Double
        let green: Double
        let blue: Double
        let alpha: Double

        if text.count == 6 {
            red = Double((value & 0xFF0000) >> 16) / 255
            green = Double((value & 0x00FF00) >> 8) / 255
            blue = Double(value & 0x0000FF) / 255
            alpha = 1
        } else {
            red = Double((value & 0xFF000000) >> 24) / 255
            green = Double((value & 0x00FF0000) >> 16) / 255
            blue = Double((value & 0x0000FF00) >> 8) / 255
            alpha = Double(value & 0x000000FF) / 255
        }

        self = Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
