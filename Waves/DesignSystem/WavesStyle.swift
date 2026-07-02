import SwiftUI

enum WavesColor {
    static let ink = Color(hex: 0x0E2A38)
    static let ink2 = Color(hex: 0x26424F)
    static let secondary = Color(hex: 0x3F6472)
    static let muted = Color(hex: 0x7C949E)
    static let chip = Color(hex: 0xEEF4F6)
    static let ocean = Color(hex: 0x12678C)
    static let ocean2 = Color(hex: 0x2586B0)
    static let searchPlaceholder = Color(hex: 0x8299A2)
    static let sheetHandle = Color(hex: 0xD5DEE2)
    static let disclosure = Color(hex: 0xC3D1D6)
    static let tierEpic = Color(hex: 0x12A5A5)
    static let tierGood = Color(hex: 0x2DB87E)
    static let tierFair = Color(hex: 0xE79A34)
    static let tierFlat = Color(hex: 0x8798A2)
    static let tierEpicTint = Color(hex: 0xE1F4F4)
    static let tierGoodTint = Color(hex: 0xE4F6EE)
    static let tierFairTint = Color(hex: 0xFBEFDC)
    static let tierFlatTint = Color(hex: 0xEDF1F3)
    static let sunny = Color(hex: 0xF6C544)
    static let cloudy = Color(hex: 0xB7C4CC)
    static let overcast = Color(hex: 0x9FB0B8)
}

extension Color {
    init(hex: UInt, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

extension Font {
    static func bricolage(_ size: CGFloat, weight: Weight = .bold) -> Font {
        .custom("BricolageGrotesque-14ptBold", size: size)
    }

    static func hanken(_ size: CGFloat, weight: Weight = .medium) -> Font {
        .custom(hankenFontName(for: weight), size: size)
    }

    private static func hankenFontName(for weight: Weight) -> String {
        if weight == .bold {
            return "HankenGrotesk-Bold"
        }
        if weight == .semibold {
            return "HankenGrotesk-SemiBold"
        }
        if weight == .medium {
            return "HankenGrotesk-Medium"
        }
        return "HankenGrotesk-Regular"
    }
}
