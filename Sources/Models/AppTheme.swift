import SwiftUI

/// Colour themes for the liquid background and the app's brand accent.
public enum AppTheme: String, CaseIterable, Identifiable, Sendable {
    case liquid
    case ocean
    case aurora
    case sunset
    case graphite

    public static let storageKey = "appTheme"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .liquid: return "Liquid"
        case .ocean: return "Ocean"
        case .aurora: return "Aurora"
        case .sunset: return "Sunset"
        case .graphite: return "Graphite"
        }
    }

    /// Base gradient behind the blobs.
    public var baseColors: [Color] {
        switch self {
        case .liquid:
            return [Color(red: 0.05, green: 0.04, blue: 0.09), Color(red: 0.08, green: 0.07, blue: 0.14), Color(red: 0.03, green: 0.03, blue: 0.07)]
        case .ocean:
            return [Color(red: 0.02, green: 0.05, blue: 0.10), Color(red: 0.04, green: 0.09, blue: 0.16), Color(red: 0.01, green: 0.03, blue: 0.07)]
        case .aurora:
            return [Color(red: 0.02, green: 0.07, blue: 0.07), Color(red: 0.04, green: 0.10, blue: 0.10), Color(red: 0.02, green: 0.04, blue: 0.06)]
        case .sunset:
            return [Color(red: 0.09, green: 0.04, blue: 0.05), Color(red: 0.13, green: 0.06, blue: 0.08), Color(red: 0.06, green: 0.03, blue: 0.05)]
        case .graphite:
            return [Color(red: 0.07, green: 0.07, blue: 0.08), Color(red: 0.11, green: 0.11, blue: 0.12), Color(red: 0.05, green: 0.05, blue: 0.06)]
        }
    }

    /// The four animated blobs, from largest to smallest.
    public var blobColors: [Color] {
        switch self {
        case .liquid:
            return [Color(red: 0.98, green: 0.16, blue: 0.58), Color(red: 0.45, green: 0.20, blue: 0.95), Color(red: 0.0, green: 0.85, blue: 0.90), Color(red: 1.0, green: 0.45, blue: 0.25)]
        case .ocean:
            return [Color(red: 0.10, green: 0.45, blue: 0.98), Color(red: 0.0, green: 0.75, blue: 0.95), Color(red: 0.30, green: 0.25, blue: 0.90), Color(red: 0.10, green: 0.90, blue: 0.75)]
        case .aurora:
            return [Color(red: 0.10, green: 0.90, blue: 0.55), Color(red: 0.0, green: 0.70, blue: 0.80), Color(red: 0.55, green: 0.30, blue: 0.95), Color(red: 0.70, green: 0.95, blue: 0.30)]
        case .sunset:
            return [Color(red: 1.0, green: 0.45, blue: 0.20), Color(red: 0.95, green: 0.20, blue: 0.40), Color(red: 1.0, green: 0.75, blue: 0.25), Color(red: 0.65, green: 0.20, blue: 0.70)]
        case .graphite:
            return [Color(white: 0.55), Color(red: 0.40, green: 0.45, blue: 0.55), Color(white: 0.75), Color(red: 0.50, green: 0.50, blue: 0.60)]
        }
    }

    /// Brand accent gradient (logo, primary buttons, selection).
    public var accentColors: [Color] {
        switch self {
        case .liquid: return [Color(red: 0.98, green: 0.25, blue: 0.65), Color(red: 0.55, green: 0.15, blue: 0.95)]
        case .ocean: return [Color(red: 0.15, green: 0.55, blue: 1.0), Color(red: 0.0, green: 0.80, blue: 0.95)]
        case .aurora: return [Color(red: 0.10, green: 0.85, blue: 0.55), Color(red: 0.0, green: 0.65, blue: 0.80)]
        case .sunset: return [Color(red: 1.0, green: 0.50, blue: 0.20), Color(red: 0.95, green: 0.25, blue: 0.45)]
        case .graphite: return [Color(white: 0.70), Color(red: 0.42, green: 0.46, blue: 0.56)]
        }
    }

    public var accent: Color { accentColors.first ?? .pink }

    /// Intensity of the blobs; graphite is deliberately quieter.
    public var blobOpacity: Double {
        self == .graphite ? 0.55 : 1.0
    }
}

public extension AppTheme {
    static var current: AppTheme {
        AppTheme(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .liquid
    }
}
