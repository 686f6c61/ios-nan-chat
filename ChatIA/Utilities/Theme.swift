import SwiftUI
import UIKit

enum AppAppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case light = "light"
    case dark = "dark"
    case oled = "oled"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "Sistema"
        case .light: return "Claro"
        case .dark: return "Oscuro"
        case .oled: return "OLED negro puro"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark, .oled: return .dark
        }
    }

    var isOLED: Bool {
        self == .oled
    }
}

enum ChatFontScale: String, Codable, CaseIterable, Identifiable, Sendable {
    case small = "small"
    case medium = "medium"
    case large = "large"
    case extraLarge = "extraLarge"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .small: return "Pequeño"
        case .medium: return "Normal"
        case .large: return "Grande"
        case .extraLarge: return "Muy grande"
        }
    }

    var bodySize: CGFloat {
        switch self {
        case .small: return 15
        case .medium: return 17
        case .large: return 19
        case .extraLarge: return 22
        }
    }

    var codeSize: CGFloat {
        max(12, bodySize - 2)
    }

    var reasoningSize: CGFloat {
        max(12, bodySize - 3)
    }

    var bodyFont: Font {
        .system(size: bodySize)
    }

    func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: return .system(size: bodySize + 5, weight: .semibold)
        case 2: return .system(size: bodySize + 3, weight: .semibold)
        case 3: return .system(size: bodySize + 1, weight: .semibold)
        default: return .system(size: bodySize, weight: .semibold)
        }
    }
}

private struct AppAppearanceModeKey: EnvironmentKey {
    static let defaultValue: AppAppearanceMode = .system
}

private struct ChatFontScaleKey: EnvironmentKey {
    static let defaultValue: ChatFontScale = .medium
}

extension EnvironmentValues {
    var appAppearanceMode: AppAppearanceMode {
        get { self[AppAppearanceModeKey.self] }
        set { self[AppAppearanceModeKey.self] = newValue }
    }

    var chatFontScale: ChatFontScale {
        get { self[ChatFontScaleKey.self] }
        set { self[ChatFontScaleKey.self] = newValue }
    }
}

/// Official Helmcode brand palette and surface tokens.
enum BrandTheme {
    static let indigoHex: UInt32 = 0x4934E1
    static let indigoDarkTextHex: UInt32 = 0x818CF8
    static let darkBackgroundHex: UInt32 = 0x0A0A0A
    static let darkSurfaceHex: UInt32 = 0x111111
    static let darkSurfaceRaisedHex: UInt32 = 0x161616

    /// Primary Helmcode indigo (#4934E1) for solid fills and primary brand marks.
    static let accent = Color(rgb: indigoHex)
    /// WCAG-accessible indigo (#4934E1 on light, #818CF8 on dark) for text, icons, and links.
    static let accentText = Color(light: indigoHex, dark: indigoDarkTextHex)
    /// Subtle 10% indigo fill for highlighted badges and rows.
    static let accentDim = Color(rgb: indigoHex).opacity(0.10)
    /// Subtle 35% indigo border for focused or active surfaces.
    static let accentBorder = Color(rgb: indigoHex).opacity(0.35)

    static let darkBackground = Color(rgb: darkBackgroundHex)
    static let darkSurface = Color(rgb: darkSurfaceHex)
    static let darkSurfaceRaised = Color(rgb: darkSurfaceRaisedHex)
    static let darkHairline = Color.white.opacity(0.09)
    static let darkHairlineSubtle = Color.white.opacity(0.04)
}

enum AppTheme {
    nonisolated(unsafe) static var isOLEDMode: Bool = false

    static var background: Color {
        Color(
            UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return isOLEDMode ? UIColor.black : UIColor(rgb: BrandTheme.darkBackgroundHex)
                }
                return UIColor(rgb: 0xFFFFFF)
            }
        )
    }

    static var surface: Color {
        Color(
            UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return isOLEDMode ? UIColor(rgb: 0x0D0D0D) : UIColor(rgb: BrandTheme.darkSurfaceHex)
                }
                return UIColor(rgb: 0xF4F4F6)
            }
        )
    }

    static var surfaceRaised: Color {
        Color(
            UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return isOLEDMode ? UIColor(rgb: 0x141414) : UIColor(rgb: BrandTheme.darkSurfaceRaisedHex)
                }
                return UIColor(rgb: 0xECECEF)
            }
        )
    }

    static var hairline: Color {
        Color(
            UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return isOLEDMode
                        ? UIColor.white.withAlphaComponent(0.12)
                        : UIColor.white.withAlphaComponent(0.09)
                }
                return UIColor(rgb: 0xE2E2E8)
            }
        )
    }

    static let primaryText = Color(light: 0x111113, dark: 0xF5F5F7)
    static let secondaryText = Color(light: 0x64646C, dark: 0x9898A0)
    static let accent = BrandTheme.accentText
    static let accentSolid = BrandTheme.accent
    static let accentDim = BrandTheme.accentDim
    static let accentBorder = BrandTheme.accentBorder

    static var codeBackground: Color {
        Color(
            UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return isOLEDMode ? UIColor(rgb: 0x0A0A0A) : UIColor(rgb: BrandTheme.darkSurfaceRaisedHex)
                }
                return UIColor(rgb: 0xF4F4F6)
            }
        )
    }

    static var splashSurface: Color { surface }
    static var splashBorder: Color { hairline }

    static let bubbleRadius: CGFloat = 18
    static let bubbleTailRadius: CGFloat = 4
    static let splashCornerRadius: CGFloat = 24
}

extension Color {
    init(rgb: UInt32) {
        self.init(UIColor(rgb: rgb))
    }

    init(light: UInt32, dark: UInt32) {
        self.init(
            UIColor { traits in
                let hex = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(rgb: hex)
            }
        )
    }
}

private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}

struct ChatBubbleShape: Shape {
    var isUser: Bool

    func path(in rect: CGRect) -> Path {
        let radius = AppTheme.bubbleRadius
        let tail = AppTheme.bubbleTailRadius
        let topLeading = radius
        let topTrailing = radius
        let bottomLeading = isUser ? radius : tail
        let bottomTrailing = isUser ? tail : radius

        var path = Path()
        path.move(to: CGPoint(x: rect.minX + topLeading, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - topTrailing, y: rect.minY))
        path.addArc(
            center: CGPoint(x: rect.maxX - topTrailing, y: rect.minY + topTrailing),
            radius: topTrailing,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottomTrailing))
        path.addArc(
            center: CGPoint(x: rect.maxX - bottomTrailing, y: rect.maxY - bottomTrailing),
            radius: bottomTrailing,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX + bottomLeading, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + bottomLeading, y: rect.maxY - bottomLeading),
            radius: bottomLeading,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + topLeading))
        path.addArc(
            center: CGPoint(x: rect.minX + topLeading, y: rect.minY + topLeading),
            radius: topLeading,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

enum TokenFormatter {
    static func compact(_ count: Int) -> String {
        if count >= 1_000_000 {
            return String(format: "%.1fM tok", Double(count) / 1_000_000.0)
        }
        if count >= 1_000 {
            return String(format: "%.1fk tok", Double(count) / 1_000.0)
        }
        return "\(count) tok"
    }

    static func number(_ count: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        formatter.decimalSeparator = ","
        formatter.usesGroupingSeparator = true
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.groupingSize = 3
        return formatter.string(from: NSNumber(value: count)) ?? count.formatted(.number)
    }
}
