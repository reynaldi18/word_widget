import SwiftUI

/// Plain sRGB color that can be stored in the shared JSON file.
struct RGBColor: Codable, Hashable {
    var r: Double
    var g: Double
    var b: Double

    static let defaultCustom = RGBColor(r: 0.16, g: 0.42, b: 0.80)

    var color: Color { Color(.sRGB, red: r, green: g, blue: b) }

    /// Rough perceived brightness, used to pick dark or light text.
    var isLight: Bool { 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.6 }
}

/// Background color choice, shared by the native widget and the floating window.
enum WidgetTheme: String, CaseIterable, Identifiable, Codable {
    case system, light, dark, paper, sunset, ocean, forest, grape, custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "Sistem"
        case .light: return "Putih"
        case .dark: return "Gelap"
        case .paper: return "Kertas"
        case .sunset: return "Senja"
        case .ocean: return "Laut"
        case .forest: return "Hutan"
        case .grape: return "Anggur"
        case .custom: return "Kustom"
        }
    }
}

struct WidgetStyle: Codable, Hashable {
    var theme: WidgetTheme = .system
    var custom: RGBColor = .defaultCustom

    /// Text color scheme that reads well on this background (nil = follow the system).
    var scheme: ColorScheme? {
        switch theme {
        case .system: return nil
        case .light, .paper: return .light
        case .dark, .sunset, .ocean, .forest, .grape: return .dark
        case .custom: return custom.isLight ? .light : .dark
        }
    }

    /// Color of the Indonesian meaning line.
    var accent: Color {
        switch theme {
        case .system: return .orange
        case .light: return Color(red: 0.86, green: 0.36, blue: 0.10)
        case .dark: return Color(red: 1.0, green: 0.72, blue: 0.32)
        case .paper: return Color(red: 0.62, green: 0.24, blue: 0.14)
        case .sunset: return Color(red: 1.0, green: 0.93, blue: 0.62)
        case .ocean: return Color(red: 0.62, green: 1.0, blue: 0.90)
        case .forest: return Color(red: 0.80, green: 1.0, blue: 0.62)
        case .grape: return Color(red: 1.0, green: 0.82, blue: 0.96)
        case .custom:
            return custom.isLight ? Color(red: 0.62, green: 0.22, blue: 0.05)
                                  : Color(red: 1.0, green: 0.90, blue: 0.58)
        }
    }

    /// Background for every theme except `.system`; each target draws its own system look.
    @ViewBuilder
    var fill: some View {
        switch theme {
        case .system:
            Color.clear
        case .light:
            Color(white: 0.985)
        case .dark:
            Color(red: 0.11, green: 0.11, blue: 0.13)
        case .paper:
            Color(red: 0.98, green: 0.95, blue: 0.88)
        case .sunset:
            gradient([Color(red: 1.0, green: 0.55, blue: 0.30),
                      Color(red: 0.90, green: 0.28, blue: 0.47),
                      Color(red: 0.45, green: 0.25, blue: 0.75)])
        case .ocean:
            gradient([Color(red: 0.05, green: 0.55, blue: 0.65),
                      Color(red: 0.10, green: 0.30, blue: 0.65),
                      Color(red: 0.12, green: 0.15, blue: 0.40)])
        case .forest:
            gradient([Color(red: 0.22, green: 0.56, blue: 0.36),
                      Color(red: 0.07, green: 0.33, blue: 0.24)])
        case .grape:
            gradient([Color(red: 0.58, green: 0.32, blue: 0.78),
                      Color(red: 0.26, green: 0.13, blue: 0.46)])
        case .custom:
            ZStack {
                custom.color
                LinearGradient(colors: [Color.white.opacity(0.12), Color.black.opacity(0.10)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }

    private func gradient(_ colors: [Color]) -> LinearGradient {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Applies a forced color scheme, or leaves the system one alone.
struct SchemeModifier: ViewModifier {
    let scheme: ColorScheme?

    func body(content: Content) -> some View {
        if let scheme {
            content.environment(\.colorScheme, scheme)
        } else {
            content
        }
    }
}
