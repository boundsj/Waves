import CoreText
import Foundation

enum AppFontRegistry {
    static let bundledFontNames = [
        "BricolageGrotesque-Bold",
        "HankenGrotesk-Regular",
        "HankenGrotesk-Medium",
        "HankenGrotesk-SemiBold",
        "HankenGrotesk-Bold",
    ]

    static func registerBundledFonts(bundle: Bundle = .main) {
        for fontName in bundledFontNames {
            guard let url = bundle.url(forResource: fontName, withExtension: "ttf") else {
                continue
            }
            _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
