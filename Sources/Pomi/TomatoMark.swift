import AppKit
import SwiftUI

/// A marca: um tomate que é também um timer. A fatia apagada é o tempo já gasto.
/// Fonte única do ícone do app e do glifo da barra de menus.
struct TomatoMark: Shape {
    /// Fração do tempo restante.
    var remaining = 0.75

    func path(in r: CGRect) -> Path {
        let u = min(r.width, r.height) / 100
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.midX + (x - 50) * u, y: r.midY + (y - 50) * u) }

        // Corpo: mais largo que alto, com ombros cheios.
        var body = Path()
        body.move(to: pt(50, 23))
        body.addCurve(to: pt(95, 58), control1: pt(74, 14), control2: pt(95, 32))
        body.addCurve(to: pt(50, 97), control1: pt(95, 83), control2: pt(75, 97))
        body.addCurve(to: pt(5, 58), control1: pt(25, 97), control2: pt(5, 83))
        body.addCurve(to: pt(50, 23), control1: pt(5, 32), control2: pt(26, 14))
        body.closeSubpath()

        // Folhas e cabo.
        var leaves = Path()
        leaves.move(to: pt(47, 3))
        leaves.addLine(to: pt(54, 3))
        leaves.addQuadCurve(to: pt(55, 17), control: pt(53.5, 10))
        leaves.addQuadCurve(to: pt(76, 19), control: pt(66, 13))
        leaves.addQuadCurve(to: pt(58, 27), control: pt(68, 27))
        leaves.addQuadCurve(to: pt(50, 41), control: pt(56, 35))
        leaves.addQuadCurve(to: pt(42, 27), control: pt(44, 35))
        leaves.addQuadCurve(to: pt(24, 19), control: pt(32, 27))
        leaves.addQuadCurve(to: pt(46, 17), control: pt(34, 13))
        leaves.addQuadCurve(to: pt(47, 3), control: pt(47.5, 10))
        leaves.closeSubpath()

        let gap = leaves.union(leaves.strokedPath(StrokeStyle(lineWidth: 7 * u, lineJoin: .round)))
        var mark = body.subtracting(gap)
        if remaining < 1 {
            var slice = Path()
            let c = pt(50, 60)
            slice.move(to: c)
            slice.addArc(center: c, radius: 80 * u, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * (1 - remaining)), clockwise: false)
            slice.closeSubpath()
            mark = mark.subtracting(slice)
        }
        return mark.union(leaves)
    }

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
