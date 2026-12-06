import SwiftUI

enum Theme {
    // Radii are concentric: inner radius = outer radius - padding.
    static let cardRadius: CGFloat = 22
    static let cardPadding: CGFloat = 16
    static let innerRadius: CGFloat = cardRadius - cardPadding + 4   // 10
    static let screenPadding: CGFloat = 20

    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.86)
    static let quick = Animation.spring(response: 0.28, dampingFraction: 0.9)

    static var background: Color { Color(.systemGroupedBackground) }
    static var surface: Color { Color(.secondarySystemGroupedBackground) }
    static var surfaceRaised: Color { Color(.tertiarySystemGroupedBackground) }
    static var hairline: Color { Color.primary.opacity(0.07) }
}

extension SongTint {
    /// Muted, low-saturation colours. Used as soft washes, never as big blocks of bright colour.
    var color: Color {
        switch self {
        case .slate: return Color(red: 0.45, green: 0.50, blue: 0.58)
        case .sage: return Color(red: 0.49, green: 0.60, blue: 0.51)
        case .sand: return Color(red: 0.72, green: 0.63, blue: 0.48)
        case .clay: return Color(red: 0.71, green: 0.47, blue: 0.40)
        case .dusk: return Color(red: 0.56, green: 0.48, blue: 0.66)
        case .ocean: return Color(red: 0.36, green: 0.54, blue: 0.64)
        case .plum: return Color(red: 0.58, green: 0.42, blue: 0.53)
        case .moss: return Color(red: 0.47, green: 0.53, blue: 0.38)
        }
    }
}

extension TheoryFinding.Severity {
    var color: Color {
        switch self {
        case .praise: return Color(red: 0.42, green: 0.62, blue: 0.48)
        case .info: return .secondary
        case .warning: return Color(red: 0.80, green: 0.62, blue: 0.30)
        case .error: return Color(red: 0.80, green: 0.38, blue: 0.34)
        }
    }
}
