import AppKit
import SwiftUI

/// Colour themes. They tint the glass and accents; how strongly is set by the
/// system Liquid Glass level (see `GlassLevel`).
enum GlassTheme: String, CaseIterable, Sendable {
    case system, aurora, ocean, sunset, forest, graphite

    var title: String {
        switch self {
        case .system: "System (no tint)"
        case .aurora: "Aurora"
        case .ocean: "Ocean"
        case .sunset: "Sunset"
        case .forest: "Forest"
        case .graphite: "Graphite"
        }
    }

    /// Two soft glows drawn inside the glass. Empty means none.
    var glows: [Color] {
        switch self {
        case .system: []
        case .aurora: [Color(red: 0.45, green: 0.35, blue: 1.0), Color(red: 0.2, green: 0.8, blue: 0.95)]
        case .ocean: [Color(red: 0.1, green: 0.45, blue: 1.0), Color(red: 0.0, green: 0.85, blue: 0.75)]
        case .sunset: [Color(red: 1.0, green: 0.45, blue: 0.3), Color(red: 1.0, green: 0.3, blue: 0.6)]
        case .forest: [Color(red: 0.2, green: 0.75, blue: 0.4), Color(red: 0.6, green: 0.9, blue: 0.3)]
        case .graphite: [Color(white: 0.55), Color(white: 0.35)]
        }
    }

    /// Selection, chips and focus colour.
    var accent: Color {
        switch self {
        case .system: Color(nsColor: .controlAccentColor)
        case .graphite: Color(white: 0.7)
        default: glows[0]
        }
    }

    /// Tint handed to the native glass view; nil keeps the system's own look.
    var glassTint: NSColor? {
        switch self {
        case .system: nil
        default: NSColor(glows[0])
        }
    }
}

enum PanelAppearance: String, CaseIterable, Sendable {
    case system, light, dark

    var title: String {
        switch self {
        case .system: "Match System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

/// The Liquid Glass level from System Settings (global `NSGlassTintAmount`, 0 = clear … 1 = tinted).
/// Native glass applies it itself; Mémoir also uses it to scale its own tints so they match.
enum GlassLevel {
    static func current() -> Double {
        guard UserDefaults.standard.object(forKey: "NSGlassTintAmount") != nil else { return 0.5 }
        return min(max(UserDefaults.standard.double(forKey: "NSGlassTintAmount"), 0), 1)
    }
}
