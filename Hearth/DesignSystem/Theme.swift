import SwiftUI
import UIKit

/// Warm Editorial Cookbook design tokens with adaptive Light and Dark Mode palettes.
enum Theme {
    // MARK: - Adaptive Color Tokens

    /// Warm paper canvas background (#FAF6F0 light / #1A1715 dark).
    static let paper = adaptiveColor(light: 0xFAF6F0, dark: 0x1A1715)

    /// Elevated editorial card surface (#FFFDF9 light / #24201D dark).
    static let card = adaptiveColor(light: 0xFFFDF9, dark: 0x24201D)

    /// Tactile warm sand fill for secondary buttons, chips, and wells (#F2EBE0 light / #2F2A26 dark).
    static let sand = adaptiveColor(light: 0xF2EBE0, dark: 0x2F2A26)

    /// Primary ink text color (#231F1C light / #F5EFE6 dark).
    static let ink = adaptiveColor(light: 0x231F1C, dark: 0xF5EFE6)

    /// Secondary muted ink for captions and metadata (#6B6056 light / #AEA295 dark).
    static let mutedInk = adaptiveColor(light: 0x6B6056, dark: 0xAEA295)

    /// Signature terracotta accent for primary actions and highlights (#C45B3C light / #DA7354 dark).
    static let terracotta = adaptiveColor(light: 0xC45B3C, dark: 0xDA7354)

    /// Fresh culinary sage for completion, tags, and grocery checkmarks (#5C7A63 light / #7EA086 dark).
    static let sage = adaptiveColor(light: 0x5C7A63, dark: 0x7EA086)

    /// Subtle editorial divider and card border (#E6DDD0 light / #38322C dark).
    static let hairline = adaptiveColor(light: 0xE6DDD0, dark: 0x38322C)

    // MARK: - Typography

    static func editorialTitle(_ size: CGFloat = 28) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }

    static func editorialHeadline(_ size: CGFloat = 19) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }

    static func editorialSubheadline(_ size: CGFloat = 15) -> Font {
        .system(size: size, weight: .medium, design: .default)
    }

    static func editorialCaption() -> Font {
        .system(size: 12, weight: .medium, design: .default)
    }

    // MARK: - Layout & Radii

    static let cornerRadius: CGFloat = 16
    static let smallRadius: CGFloat = 10
    static let pagePadding: CGFloat = 20

    // MARK: - Color Helper

    private static func adaptiveColor(light: UInt32, dark: UInt32) -> Color {
        Color(
            UIColor { traits in
                let hex = traits.userInterfaceStyle == .dark ? dark : light
                let red = CGFloat((hex >> 16) & 0xFF) / 255.0
                let green = CGFloat((hex >> 8) & 0xFF) / 255.0
                let blue = CGFloat(hex & 0xFF) / 255.0
                return UIColor(red: red, green: green, blue: blue, alpha: 1.0)
            }
        )
    }
}
