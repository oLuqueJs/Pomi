import AppKit
import PomiCore
import SwiftUI

typealias TimerEngine = PomiCore.Engine

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    var hex: UInt32 {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return 0 }
        func b(_ v: CGFloat) -> UInt32 { UInt32((min(max(v, 0), 1) * 255).rounded()) }
        return b(c.redComponent) << 16 | b(c.greenComponent) << 8 | b(c.blueComponent)
    }
}

/// Fonte escolhida pelo usuário, com as medidas usadas para encaixar os números.
@MainActor
struct Typeface {
    let family: String
    let weight: Int

    static let weights: [(name: String, value: NSFont.Weight)] =
        [("Leve", .light), ("Normal", .regular), ("Forte", .semibold), ("Máximo", .heavy)]

    static let featured: [(id: String, name: String)] = {
        let installed = Set(NSFontManager.shared.availableFontFamilies)
        let system = [("", "San Francisco"), (".rounded", "SF Rounded"), (".serif", "New York"), (".mono", "SF Mono")]
        let extra = ["Helvetica Neue", "Avenir Next", "Futura", "Didot", "Baskerville", "Menlo",
                     "JetBrains Mono", "Inter"].filter(installed.contains).map { ($0, $0) }
        return (system + extra).map { (id: $0.0, name: $0.1) }
    }()

    static let families = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }

    func nsFont(_ size: CGFloat) -> NSFont {
        let w = Self.weights[min(max(weight, 0), 3)].value
        let system = NSFont.systemFont(ofSize: size, weight: w)
        let design: NSFontDescriptor.SystemDesign
        switch family {
        case "": return system
        case ".rounded": design = .rounded
        case ".serif": design = .serif
        case ".mono": design = .monospaced
        default:
            let d = NSFontDescriptor(fontAttributes: [
                .family: family, .traits: [NSFontDescriptor.TraitKey.weight: w.rawValue],
            ])
            return NSFont(descriptor: d, size: size) ?? system
        }
        return system.fontDescriptor.withDesign(design).flatMap { NSFont(descriptor: $0, size: size) } ?? system
    }

    func font(_ size: CGFloat) -> Font { Font(nsFont(size) as CTFont) }

    struct Metrics { let digit, colon, cap: CGFloat }
    private static var cache: [String: Metrics] = [:]

    /// Proporções relativas ao tamanho da fonte.
    var metrics: Metrics {
        let key = "\(family)|\(weight)"
        if let m = Self.cache[key] { return m }
        let f = nsFont(100)
        func width(_ s: String) -> CGFloat { (s as NSString).size(withAttributes: [.font: f]).width / 100 }
        // Folga mínima entre dígitos, também em fontes de espaçamento apertado.
        let digit = (0...9).map { width("\($0)") }.max() ?? 0.6
        let m = Metrics(digit: digit, colon: width(":"), cap: f.capHeight / 100)
        Self.cache[key] = m
        return m
    }
}

/// No SDK do macOS 27 `@State` é uma macro cujo plugin só vem com o Xcode completo.
/// O alias usa o property wrapper original e compila também só com as Command Line Tools.
typealias Local<Value> = SwiftUI.State<Value>
