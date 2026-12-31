import AppKit
import QuartzCore
import SwiftUI

/// Números desenhados em Core Animation. Cada glifo é rasterizado uma vez e a troca
/// anima só posição e opacidade no servidor de renderização, sem custo por quadro no app.
struct DigitRow: NSViewRepresentable {
    let text: String
    let face: Typeface
    let size: CGFloat
    let color: UInt32

    func makeNSView(context: Context) -> DigitRowView { DigitRowView() }
    func updateNSView(_ v: DigitRowView, context: Context) {
        v.update(Array(text), face, size.rounded(), color)
    }
    func sizeThatFits(_: ProposedViewSize, nsView: DigitRowView, context: Context) -> CGSize? {
        Self.fit(text, face, size.rounded())
    }

    static func fit(_ text: String, _ face: Typeface, _ size: CGFloat) -> CGSize {
        let m = face.metrics
        let units = text.reduce(0) { $0 + ($1 == ":" ? m.colon : m.digit) }
        return CGSize(width: units * size, height: m.cap * size)
    }
}

final class DigitRowView: NSView {
    private struct Style: Equatable { var family = "", weight = 0, size: CGFloat = 0, color: UInt32 = 0, scale: CGFloat = 0 }
    private var chars: [Character] = []
    private var cells: [CALayer] = []
    private var style = Style()
    private var face = Typeface(family: "", weight: 2)

    private static let cache: NSCache<NSString, CGImage> = {
        let c = NSCache<NSString, CGImage>(); c.countLimit = 64; return c
    }()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override func hitTest(_: NSPoint) -> NSView? { nil }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        if style.size > 0 { update(chars, face, style.size, style.color) }
    }

    func update(_ new: [Character], _ face: Typeface, _ size: CGFloat, _ color: UInt32) {
        let scale = window?.backingScaleFactor ?? 2
        let s = Style(family: face.family, weight: face.weight, size: size, color: color, scale: scale)
        guard new != chars || s != style else { return }
        self.face = face

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        let rebuild = new.count != chars.count
        if rebuild {
            cells.forEach { $0.removeFromSuperlayer() }
            cells = new.map { _ in CALayer() }
            cells.forEach { layer?.addSublayer($0) }
        }
        var restyled = s; restyled.color = style.color
        let recolorOnly = !rebuild && restyled == style

        let m = face.metrics
        var x: CGFloat = 0
        for (i, c) in new.enumerated() {
            let w = (c == ":" ? m.colon : m.digit) * size
            // Folga para curvas e serifas que passam da célula.
            let frame = CGRect(x: x, y: 0, width: w, height: m.cap * size).insetBy(dx: -size * 0.15, dy: -size * 0.3)
            let old = cells[i]
            if !rebuild, recolorOnly, chars[i] != c {
                roll(i, to: c, frame: frame, style: s)
            } else {
                old.frame = frame
                old.contentsScale = scale
                let image = glyph(c, frame.size, s)
                if recolorOnly, style.color != color {
                    let a = CABasicAnimation(keyPath: "contents")
                    a.fromValue = old.contents
                    a.duration = 0.6
                    old.add(a, forKey: "color")
                }
                old.contents = image
            }
            x += w
        }
        chars = new
        style = s
    }

    private func roll(_ i: Int, to c: Character, frame: CGRect, style s: Style) {
        let old = cells[i], new = CALayer()
        new.frame = frame
        new.contentsScale = s.scale
        new.contents = glyph(c, frame.size, s)
        layer?.addSublayer(new)
        cells[i] = new

        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let travel = still ? 0 : face.metrics.cap * s.size * 0.32
        let ease = CAMediaTimingFunction(controlPoints: 0.2, 0.8, 0.2, 1)
        // O dígito desce, como o nível do líquido.
        func run(_ l: CALayer, _ from: CGFloat, _ to: CGFloat, _ a: Float, _ b: Float, _ d: Double) {
            let y = CABasicAnimation(keyPath: "transform.translation.y")
            y.fromValue = from; y.toValue = to
            let o = CABasicAnimation(keyPath: "opacity")
            o.fromValue = a; o.toValue = b
            let g = CAAnimationGroup()
            g.animations = [y, o]; g.duration = d; g.timingFunction = ease
            l.add(g, forKey: "roll")
        }
        run(new, -travel, 0, 0, 1, 0.42)
        old.opacity = 0
        CATransaction.begin()
        CATransaction.setCompletionBlock { old.removeFromSuperlayer() }
        run(old, 0, travel, 1, 0, 0.26)
        CATransaction.commit()
    }

    private func glyph(_ c: Character, _ box: CGSize, _ s: Style) -> CGImage? {
        let key = "\(c)|\(s.family)|\(s.weight)|\(s.size)|\(s.color)|\(s.scale)" as NSString
        if let hit = Self.cache.object(forKey: key) { return hit }
        let w = Int((box.width * s.scale).rounded(.up)), h = Int((box.height * s.scale).rounded(.up))
        guard w > 0, h > 0, let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        ctx.scaleBy(x: s.scale, y: s.scale)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(c), attributes: [
            .font: face.nsFont(s.size), .foregroundColor: NSColor(Color(hex: s.color)),
        ]))
        ctx.textPosition = CGPoint(x: (box.width - CTLineGetTypographicBounds(line, nil, nil, nil)) / 2, y: s.size * 0.3)
        CTLineDraw(line, ctx)
        guard let image = ctx.makeImage() else { return nil }
        Self.cache.setObject(image, forKey: key)
        return image
    }
}
