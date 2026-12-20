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

enum AppTheme {
    nonisolated(unsafe) static var isOLEDMode: Bool = false

    static var background: Color {
        Color(
            UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return isOLEDMode ? UIColor.black : UIColor(rgb: 0x0B0B0D)
                }
                return UIColor(rgb: 0xFFFFFF)
            }
        )
    }

    static var surface: Color {
        Color(
            UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return isOLEDMode ? UIColor(white: 0.08, alpha: 1) : UIColor(rgb: 0x161618)
                }
                return UIColor(rgb: 0xF2F2F7)
            }
        )
    }

    static var hairline: Color {
        Color(
            UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return isOLEDMode ? UIColor(white: 0.16, alpha: 1) : UIColor(rgb: 0x2C2C2E)
                }
                return UIColor(rgb: 0xD1D1D6)
            }
        )
    }

    static let primaryText = Color(light: 0x1C1C1E, dark: 0xF5F5F7)
    static let secondaryText = Color(light: 0x6C6C70, dark: 0x8E8E93)
    static let accent = Color(light: 0x007AFF, dark: 0x0A84FF)

    static var codeBackground: Color {
        Color(
            UIColor { traits in
                if traits.userInterfaceStyle == .dark {
                    return isOLEDMode ? UIColor(white: 0.06, alpha: 1) : UIColor(rgb: 0x111113)
                }
                return UIColor(rgb: 0xF5F5F7)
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
