import AppKit

enum BreakTheme: String, CaseIterable {
    case sage
    case mistBlue = "mist-blue"
    case dustyLavender = "dusty-lavender"

    static let defaultsKey = "theme"

    var title: String {
        switch self {
        case .sage: return "鼠尾草绿"
        case .mistBlue: return "雾霭蓝"
        case .dustyLavender: return "藕荷粉紫"
        }
    }

    static func saved(in defaults: UserDefaults) -> BreakTheme {
        return defaults.string(forKey: defaultsKey).flatMap(BreakTheme.init(rawValue:)) ?? .sage
    }

    func save(in defaults: UserDefaults) {
        defaults.set(rawValue, forKey: Self.defaultsKey)
    }
}

struct Palette {
    let stops: [NSColor]
    let ink: NSColor
    let ring: NSColor
    let backdrop: NSColor
    let displayWash: NSColor

    private static let sageLight: Palette = {
        let sage = color(0xA8C3B0)
        let mist = color(0xB9CCD9)
        let cream = color(0xF5F1E8)
        return Palette(stops: [cream.blended(withFraction: 0.19, of: mist) ?? cream,
                               cream,
                               cream.blended(withFraction: 0.35, of: sage) ?? cream],
                       ink: color(0x4A5A54), ring: color(0x708B7B), backdrop: color(0x4A5A54),
                       displayWash: mist.blended(withFraction: 0.45, of: sage) ?? mist)
    }()

    private static let sageDark = Palette(stops: [color(0x212926), color(0x29332F)],
                                          ink: color(0xD5DDD8), ring: color(0x7D9A89),
                                          backdrop: color(0x212926), displayWash: color(0x29332F))
    private static let mistLight = Palette(stops: [color(0xEAF0F3), color(0xE2EBEF), color(0xD6E2E8)],
                                          ink: color(0x344D5B), ring: color(0x526D7D),
                                          backdrop: color(0x455C69), displayWash: color(0xAABCC8))
    private static let mistDark = Palette(stops: [color(0x20282E), color(0x29343D), color(0x2D3A43)],
                                         ink: color(0xD6E1E8), ring: color(0x88A5B7),
                                         backdrop: color(0x20282E), displayWash: color(0x2D3A43))
    private static let lavenderLight = Palette(stops: [color(0xF4EEF1), color(0xEFE6EB), color(0xE7DCE5)],
                                              ink: color(0x574552), ring: color(0x785D72),
                                              backdrop: color(0x5A4655), displayWash: color(0xC6B3C2))
    private static let lavenderDark = Palette(stops: [color(0x2A232B), color(0x352B36), color(0x3A2F3C)],
                                             ink: color(0xE4D8E1), ring: color(0xB198AD),
                                             backdrop: color(0x2A232B), displayWash: color(0x3A2F3C))

    static func resolve(theme: BreakTheme, appearance: NSAppearance) -> Palette {
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        switch theme {
        case .sage: return dark ? sageDark : sageLight
        case .mistBlue: return dark ? mistDark : mistLight
        case .dustyLavender: return dark ? lavenderDark : lavenderLight
        }
    }

    private static func color(_ rgb: UInt32) -> NSColor {
        return NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                       green: CGFloat((rgb >> 8) & 255) / 255,
                       blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}
