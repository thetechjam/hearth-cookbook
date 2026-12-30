import SwiftUI
import UIKit

// MARK: - Editorial Card Modifier

struct EditorialCardModifier: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                Theme.card,
                in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
    }
}

extension View {
    func editorialCard(padding: CGFloat = 16) -> some View {
        modifier(EditorialCardModifier(padding: padding))
    }
}

// MARK: - Button Styles

struct TerracottaButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold, design: .default))
            .foregroundStyle(Color(red: 0.99, green: 0.98, blue: 0.96))
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(
                Theme.terracotta,
                in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.88 : 1.0) : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SecondarySandButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium, design: .default))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                Theme.sand,
                in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1.0) : 0.5)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

// MARK: - Tag Chip

struct TagChipView: View {
    let title: String
    let isSelected: Bool
    let action: (() -> Void)?

    init(title: String, isSelected: Bool = false, action: (() -> Void)? = nil) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        if let action {
            Button(action: action) {
                chipContent
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        } else {
            chipContent
        }
    }

    private var chipContent: some View {
        Text(title)
            .font(Theme.editorialCaption())
            .foregroundStyle(isSelected ? Color(red: 0.99, green: 0.98, blue: 0.96) : Theme.ink)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                isSelected ? Theme.terracotta : Theme.sand,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .stroke(isSelected ? Theme.terracotta : Theme.hairline, lineWidth: 1)
            )
    }
}

// MARK: - Editorial Empty State

struct EditorialEmptyStateView: View {
    let symbol: String
    let title: String
    let subtitle: String
    let actionTitle: String?
    let action: (() -> Void)?

    init(
        symbol: String,
        title: String,
        subtitle: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.symbol = symbol
        self.title = title
        self.subtitle = subtitle
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Theme.sand)
                    .frame(width: 72, height: 72)
                    .overlay(
                        Circle()
                            .stroke(Theme.hairline, lineWidth: 1)
                    )

                Image(systemName: symbol)
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(Theme.terracotta)
            }

            VStack(spacing: 6) {
                Text(title)
                    .font(Theme.editorialHeadline(21))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)

                Text(subtitle)
                    .font(Theme.editorialSubheadline(14))
                    .foregroundStyle(Theme.mutedInk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(TerracottaButtonStyle())
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: 340)
        .padding(.vertical, 36)
        .padding(.horizontal, Theme.pagePadding)
    }
}

// MARK: - Recipe Thumbnail

struct RecipeThumbnailView: View {
    let imageData: Data?
    let title: String
    let aspectRatio: CGFloat?

    init(imageData: Data?, title: String, aspectRatio: CGFloat? = nil) {
        self.imageData = imageData
        self.title = title
        self.aspectRatio = aspectRatio
    }

    var body: some View {
        if let aspectRatio {
            Color.clear
                .aspectRatio(aspectRatio, contentMode: .fit)
                .overlay {
                    thumbnailContent
                }
                .clipped()
        } else {
            Color.clear
                .overlay {
                    thumbnailContent
                }
                .clipped()
        }
    }

    @ViewBuilder
    private var thumbnailContent: some View {
        if let imageData, let uiImage = UIImage(data: imageData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else {
            editorialPlaceholder
        }
    }

    private var editorialPlaceholder: some View {
        let palette = PlaceholderPalette.forTitle(title)

        return ZStack {
            LinearGradient(
                colors: [palette.topColor, palette.bottomColor],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle botanical watermark in corner
            Image(systemName: palette.botanicalSymbol)
                .font(.system(size: 56, weight: .ultraLight))
                .foregroundStyle(palette.accentColor.opacity(0.18))
                .rotationEffect(.degrees(-14))
                .offset(x: 34, y: 24)

            // Framed editorial monogram
            VStack(spacing: 4) {
                Text(monogram)
                    .font(.system(size: 32, weight: .semibold, design: .serif))
                    .foregroundStyle(palette.accentColor.opacity(0.85))

                Rectangle()
                    .fill(palette.accentColor.opacity(0.35))
                    .frame(width: 24, height: 1)
            }
            .padding(12)
        }
        .accessibilityHidden(true)
    }

    private var monogram: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if let firstLetter = trimmed.first(where: { $0.isLetter || $0.isNumber }) {
            return String(firstLetter).uppercased()
        }
        return "H"
    }
}

// MARK: - Deterministic Editorial Placeholder Palette

private struct PlaceholderPalette {
    let topColor: Color
    let bottomColor: Color
    let accentColor: Color
    let botanicalSymbol: String

    private static let palettes: [PlaceholderPalette] = [
        // Warm Terracotta Clay
        PlaceholderPalette(
            topColor: adaptive(light: 0xF5E6DC, dark: 0x352520),
            bottomColor: adaptive(light: 0xEBD4C4, dark: 0x291E1A),
            accentColor: Theme.terracotta,
            botanicalSymbol: "leaf"
        ),
        // Culinary Sage
        PlaceholderPalette(
            topColor: adaptive(light: 0xE6EFE7, dark: 0x222D25),
            bottomColor: adaptive(light: 0xD7E5D9, dark: 0x1C251F),
            accentColor: Theme.sage,
            botanicalSymbol: "leaf.fill"
        ),
        // Golden Honey & Wheat
        PlaceholderPalette(
            topColor: adaptive(light: 0xF6EDD9, dark: 0x332C1E),
            bottomColor: adaptive(light: 0xECDFC2, dark: 0x272217),
            accentColor: adaptive(light: 0xA67834, dark: 0xCFA15A),
            botanicalSymbol: "sun.max"
        ),
        // Roasted Fig & Plum
        PlaceholderPalette(
            topColor: adaptive(light: 0xEFE4E8, dark: 0x2F2227),
            bottomColor: adaptive(light: 0xE4D3DA, dark: 0x251B1F),
            accentColor: adaptive(light: 0x8C5266, dark: 0xBD8397),
            botanicalSymbol: "flame"
        ),
        // Olive & Rosemary
        PlaceholderPalette(
            topColor: adaptive(light: 0xECEEE2, dark: 0x2A2C21),
            bottomColor: adaptive(light: 0xE0E3D1, dark: 0x21231A),
            accentColor: adaptive(light: 0x6F7848, dark: 0x9CA674),
            botanicalSymbol: "carrot"
        ),
        // Warm Linen & Espresso
        PlaceholderPalette(
            topColor: adaptive(light: 0xF2EAE1, dark: 0x2F2924),
            bottomColor: adaptive(light: 0xE6DACD, dark: 0x24201C),
            accentColor: adaptive(light: 0x7A5C47, dark: 0xB89882),
            botanicalSymbol: "cup.and.saucer"
        )
    ]

    static func forTitle(_ title: String) -> PlaceholderPalette {
        let seed = stableHash(title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
        let index = Int(seed % UInt64(palettes.count))
        return palettes[index]
    }

    /// Deterministic FNV-1a 64-bit hash so placeholder tints never shift between launches.
    private static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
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
