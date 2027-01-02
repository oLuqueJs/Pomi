import Foundation

public struct Palette: Codable, Equatable, Hashable, Sendable {
    /// Cores 0xRRGGBB. As de fase pintam a visualização do tempo.
    public var background, ink, focus, short, long: UInt32
    public init(_ background: UInt32, _ ink: UInt32, _ focus: UInt32, _ short: UInt32, _ long: UInt32) {
        self.background = background; self.ink = ink
        self.focus = focus; self.short = short; self.long = long
    }
    public func fill(_ p: Phase) -> UInt32 {
        switch p { case .focus: focus; case .short: short; case .long: long }
    }
    public var isDark: Bool { Self.luminance(background) < 0.18 }

    public static func luminance(_ hex: UInt32) -> Double {
        func c(_ shift: UInt32) -> Double {
            let v = Double((hex >> shift) & 0xFF) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * c(16) + 0.7152 * c(8) + 0.0722 * c(0)
    }
    public static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}

public struct Theme: Identifiable, Sendable {
    public let id, name: String
    public let palette: Palette

    public static let monoLight = Palette(0xFAFAFA, 0x141414, 0x141414, 0x141414, 0x141414)
    public static let monoDark = Palette(0x0E0E0E, 0xF4F4F4, 0xF4F4F4, 0xF4F4F4, 0xF4F4F4)

    public static let autoID = "auto"
    public static let customID = "custom"

    public static let all: [Theme] = [
        .init(id: "light", name: "Papel", palette: monoLight),
        .init(id: "dark", name: "Tinta", palette: monoDark),
        .init(id: "bone", name: "Osso", palette: Palette(0xF2EDE4, 0x1F1B17, 0xC8401A, 0x3F6B4F, 0x2F5673)),
        .init(id: "cobalt", name: "Cobalto", palette: Palette(0xF4F4F0, 0x101426, 0x1F3BFF, 0x101426, 0xC2321F)),
        // As cores da Rayo, do RetroX: noite em índigo com rosa, dia em azul-céu com framboesa.
        .init(id: "rayo", name: "Rayo Paradise", palette: Palette(0x191A2E, 0xF6ECF0, 0xFEB5B8, 0x7BADFD, 0xB9B6DA)),
        .init(id: "rayo-light", name: "Rayo Light", palette: Palette(0xEDF3FF, 0x1E1E3A, 0xD63A62, 0x2F6FD0, 0x4E5175)),
        .init(id: "gruvbox", name: "Gruvbox", palette: Palette(0x282828, 0xEBDBB2, 0xFE8019, 0xB8BB26, 0x83A598)),
        .init(id: "gruvbox-light", name: "Gruvbox Light", palette: Palette(0xFBF1C7, 0x3C3836, 0xAF3A03, 0x79740E, 0x076678)),
        .init(id: "mocha", name: "Catppuccin Mocha", palette: Palette(0x1E1E2E, 0xCDD6F4, 0xCBA6F7, 0xA6E3A1, 0x89B4FA)),
        .init(id: "latte", name: "Catppuccin Latte", palette: Palette(0xEFF1F5, 0x4C4F69, 0x8839EF, 0x179299, 0x1E66F5)),
        .init(id: "nord", name: "Nord", palette: Palette(0x2E3440, 0xECEFF4, 0x88C0D0, 0xA3BE8C, 0xB48EAD)),
        .init(id: "tokyo", name: "Tokyo Night", palette: Palette(0x1A1B26, 0xC0CAF5, 0x7AA2F7, 0x9ECE6A, 0xBB9AF7)),
        .init(id: "rose", name: "Rosé Pine", palette: Palette(0x191724, 0xE0DEF4, 0xEBBCBA, 0x9CCFD8, 0xC4A7E7)),
        .init(id: "dawn", name: "Rosé Pine Dawn", palette: Palette(0xFAF4ED, 0x575279, 0xB4637A, 0x286983, 0x907AA9)),
        .init(id: "dracula", name: "Dracula", palette: Palette(0x282A36, 0xF8F8F2, 0xBD93F9, 0x50FA7B, 0x8BE9FD)),
        .init(id: "everforest", name: "Everforest", palette: Palette(0x2D353B, 0xD3C6AA, 0xA7C080, 0x7FBBB3, 0xD699B6)),
        .init(id: "solarized", name: "Solarized", palette: Palette(0x002B36, 0xEEE8D5, 0xB58900, 0x2AA198, 0x268BD2)),
        .init(id: "kanagawa", name: "Kanagawa", palette: Palette(0x1F1F28, 0xDCD7BA, 0x7E9CD8, 0x98BB6C, 0x957FB8)),
    ]
}
