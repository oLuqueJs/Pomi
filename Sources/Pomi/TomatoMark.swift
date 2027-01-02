import AppKit
import SwiftUI

/// A marca: um tomate que é também um timer. A fatia apagada é o tempo já gasto.
/// Fonte única do ícone do app, do glifo da barra de menus e da visualização Tomate.
struct TomatoMark: Shape {
    /// Fração do tempo restante.
    var remaining = 0.75

    func path(in r: CGRect) -> Path {
        var mark = Self.body
        if remaining < 0.9995 {
            var slice = Path()
            let c = CGPoint(x: 50, y: 60)
            slice.move(to: c)
            slice.addArc(center: c, radius: 80, startAngle: .degrees(-90),
                         endAngle: .degrees(-90 + 360 * (1 - max(0, remaining))), clockwise: false)
            slice.closeSubpath()
            mark = remaining > 0.0005 ? mark.subtracting(slice) : Path()
        }
        mark.addPath(Self.leaves)
        let u = min(r.width, r.height) / 100
        return mark.applying(CGAffineTransform(translationX: r.midX - 50 * u, y: r.midY - 50 * u).scaledBy(x: u, y: u))
    }

    private static func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    // Desenhados uma vez, numa grade de 100 × 100.
    /// Cinco sépalas finas e um cabo curto e torto, como no tomate de verdade.
    private static let leaves: Path = {
        let c = pt(50, 26)
        func sepal(_ tip: CGPoint, _ above: CGPoint, _ below: CGPoint) -> Path {
            var p = Path()
            p.move(to: pt(c.x, c.y - 4))
            p.addQuadCurve(to: tip, control: above)
            p.addQuadCurve(to: pt(c.x, c.y + 5), control: below)
            p.closeSubpath()
            return p
        }
        var stem = Path()
        stem.move(to: pt(46.5, 26))
        stem.addQuadCurve(to: pt(53, 6), control: pt(47, 14))
        stem.addLine(to: pt(60, 9))
        stem.addQuadCurve(to: pt(53.5, 26), control: pt(53.5, 16))
        stem.closeSubpath()
        return [
            sepal(pt(20, 27), pt(34, 15), pt(36, 30)), sepal(pt(80, 27), pt(66, 15), pt(64, 30)),
            sepal(pt(33, 46), pt(36, 28), pt(46, 38)), sepal(pt(67, 46), pt(64, 28), pt(54, 38)),
        ].reduce(stem) { $0.union($1) }
    }()

    /// Mais largo que alto, com ombros cheios e um vão em volta das folhas.
    private static let body: Path = {
        var p = Path()
        p.move(to: pt(50, 23))
        p.addCurve(to: pt(96, 56), control1: pt(74, 13), control2: pt(96, 29))
        p.addCurve(to: pt(50, 95), control1: pt(96, 80), control2: pt(77, 95))
        p.addCurve(to: pt(4, 56), control1: pt(23, 95), control2: pt(4, 80))
        p.addCurve(to: pt(50, 23), control1: pt(4, 29), control2: pt(26, 13))
        p.closeSubpath()
        return p.subtracting(leaves.union(leaves.strokedPath(StrokeStyle(lineWidth: 6, lineJoin: .round))))
    }()

    /// Imagem-modelo para a barra de menus; o sistema aplica a cor.
    @MainActor static let menuBar: NSImage = {
        let size = NSSize(width: 17, height: 17)
        let image = NSImage(size: size, flipped: true) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            for (remaining, alpha) in [(1.0, 0.35), (0.75, 1.0)] {
                c.setFillColor(gray: 0, alpha: alpha)
                c.addPath(TomatoMark(remaining: remaining).path(in: r).cgPath)
                c.fillPath()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Pomi"
        return image
    }()
}

#if DEBUG
/// Ícone no molde do macOS: quadrado arredondado de 824 pt numa tela de 1024.
struct AppIcon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x1C1C1C), .black], startPoint: .top, endPoint: .bottom))
                .overlay {
                    RoundedRectangle(cornerRadius: 185, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom), lineWidth: 4)
                }
            ZStack {
                TomatoMark(remaining: 1).fill(Color(hex: 0x4A4A4A))
                TomatoMark().fill(.white)
            }
            .frame(width: 500, height: 500).offset(y: -12)
        }
        .frame(width: 824, height: 824)
        .frame(width: 1024, height: 1024)
    }
}
#endif
