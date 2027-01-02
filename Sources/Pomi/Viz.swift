import PomiCore
import SwiftUI

/// Todas as visualizações falam a mesma língua: o que resta é traço cheio,
/// o que passou vira marcas finas, uma por minuto.
struct VizShape: Shape {
    enum Part { case track, live }

    var style: VizStyle
    var part = Part.live
    /// Parte cheia do mostrador, de 0 a 1.
    var level = 1.0
    /// Espessura do traço: 1 contando, menor em pausa.
    var body = 1.0
    /// Progresso do toque de alarme; 0 quando em silêncio.
    var echo = 0.0
    /// Minutos da fase.
    var units = 25

    func path(in r: CGRect) -> Path {
        let side = min(r.width, r.height)
        let c = CGPoint(x: r.midX, y: r.midY)
        let level = min(max(level, 0), 1)
        let hair = max(1, side * 0.005)
        // Contas curtas e com tipo declarado: o compilador do Xcode 26 desiste das que misturam Double e CGFloat.
        let stroke = CGFloat(body), headScale: CGFloat = 0.55 + 0.45 * CGFloat(body)
        func at(_ u: Double, _ radius: CGFloat) -> CGPoint {
            let a: CGFloat = CGFloat(u - 0.25) * 2 * CGFloat.pi
            return CGPoint(x: c.x + radius * cos(a), y: c.y + radius * sin(a))
        }

        switch style {
        case .ring:
            let bead = max(8, side * 0.062), radius = (side - bead) / 2, mark = max(3, side * 0.026)
            if part == .track {
                // Pequeno demais para marcas: só um fio.
                guard side > 90 else { return circle(c, radius).strokedPath(StrokeStyle(lineWidth: 1)) }
                var p = Path()
                for i in 0..<units {
                    let u = Double(i) / Double(units)
                    p.move(to: at(u, radius - mark / 2)); p.addLine(to: at(u, radius + mark / 2))
                }
                return p.strokedPath(StrokeStyle(lineWidth: hair * 1.2))
            }
            var p = Path()
            if level > 0.0005 {
                var arc = Path()
                arc.addArc(center: c, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * level), clockwise: false)
                p.addPath(arc.strokedPath(StrokeStyle(lineWidth: max(1.5, mark * stroke), lineCap: .round)))
            }
            p.addPath(head(at(level, radius), bead / 2 * headScale))
            p.addPath(ripple(c, radius, side))
            return p

        case .ticks:
            let outer = side / 2
            var p = Path()
            // Em miniatura, só as doze marcas maiores.
            let small = side < 90
            for i in stride(from: 0, to: 60, by: small ? 5 : 1) {
                let on: CGFloat = part == .track ? 1 : CGFloat(min(1, max(0, 60 * level - Double(i))))
                guard on > 0.02 else { continue }
                let long = i % 5 == 0
                var len: CGFloat = side * (small ? 0.2 : long ? 0.062 : 0.04)
                if part == .live { len *= on * (0.6 + 0.4 * stroke) }
                let u = Double(i) / 60
                // No alarme as marcas crescem para fora, longe dos números.
                let grow: CGFloat = side * 0.045 * on * CGFloat(bump(u))
                p.move(to: at(u, outer + grow)); p.addLine(to: at(u, outer - len))
            }
            return p.strokedPath(StrokeStyle(lineWidth: part == .track ? hair : small ? 2 : hair * 2.2))

        case .dots:
            let n = max(1, units)
            func cell(_ cols: Int) -> CGFloat { min(r.width / CGFloat(cols), r.height / CGFloat((n + cols - 1) / cols)) }
            let cols = (1...n).max { cell($0) < cell($1) } ?? 1
            let size = min(cell(cols), 44), rows = (n + cols - 1) / cols
            let origin = CGPoint(x: c.x - size * CGFloat(cols) / 2, y: c.y - size * CGFloat(rows) / 2)
            var p = Path()
            for i in 0..<n {
                let col = i % cols, line = i / cols
                // Diâmetro em relação à célula.
                var d: Double = 0.14
                if part == .live {
                    let on: Double = min(1, max(0, level * Double(n) - Double(i)))
                    guard on > 0.001 else { continue }
                    let u: Double = Double(col + line) / Double(max(1, cols + rows - 2))
                    let fill: Double = 0.7 + 0.3 * body
                    d += 0.56 * on * fill
                    d *= 1 + 0.3 * bump(u)
                }
                let x: CGFloat = origin.x + (CGFloat(col) + 0.5) * size
                let y: CGFloat = origin.y + (CGFloat(line) + 0.5) * size
                p.addPath(circle(CGPoint(x: x, y: y), size * CGFloat(d) / 2))
            }
            return p

        case .eclipse:
            let radius = side / 2 - 1
            if part == .track { return circle(c, radius).strokedPath(StrokeStyle(lineWidth: hair)) }
            var p = Path()
            // Afasta-se na diagonal; a sombra cobre o disco conforme o tempo passa.
            let shift: CGFloat = radius * 2 * CGFloat(level)
            let disc = circle(c, radius)
            if shift >= radius * 2 - 0.01 { p = disc } else if shift > 0 {
                p = disc.subtracting(circle(CGPoint(x: c.x + shift * 0.8, y: c.y - shift * 0.6), radius))
            }
            p.addPath(ripple(c, radius, side))
            return p

        case .line:
            let bead = min(16, r.height, r.width * 0.24), h = bead * 0.375
            let left = r.minX + bead / 2, w = r.width - bead
            var p = Path()
            if part == .track {
                for i in 0...units {
                    let x = left + w * CGFloat(i) / CGFloat(units)
                    p.addRect(CGRect(x: x - 0.6, y: r.midY - h / 2, width: 1.2, height: h))
                }
                return p
            }
            let end: CGFloat = left + w * CGFloat(level), steps = echo > 0 ? 80 : 1
            func half(_ u: Double) -> CGFloat {
                let base: CGFloat = max(0.75, h / 2 * stroke)
                return base * CGFloat(1 + 1.2 * bump(u))
            }
            func x(_ u: Double) -> CGFloat { left + (end - left) * CGFloat(u) }
            p.move(to: CGPoint(x: left, y: r.midY - half(0)))
            for i in 0...steps { let u = Double(i) / Double(steps); p.addLine(to: CGPoint(x: x(u), y: r.midY - half(u))) }
            for i in (0...steps).reversed() { let u = Double(i) / Double(steps); p.addLine(to: CGPoint(x: x(u), y: r.midY + half(u))) }
            p.closeSubpath()
            p.addPath(circle(CGPoint(x: end, y: r.midY), bead / 2 * headScale))
            return p

        case .tomato:
            let box = CGRect(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side)
            let mark = TomatoMark(remaining: part == .track ? 1 : level).path(in: box)
            guard echo > 0, echo < 1 else { return mark }
            // Toca como um despertador: balança apoiado na base.
            let swing = CGFloat(0.07 * sin(echo * 30) * (1 - echo))
            return mark.applying(CGAffineTransform(translationX: c.x, y: box.maxY).rotated(by: swing).translatedBy(x: -c.x, y: -box.maxY))
        }
    }

    private func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }

    /// Mesmo sentido do contorno do traço: no sentido oposto, a sobreposição viraria um furo.
    private func head(_ c: CGPoint, _ r: CGFloat) -> Path {
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: .zero, endAngle: .degrees(360), clockwise: true)
        p.closeSubpath()
        return p
    }

    /// Crista que percorre a forma de ponta a ponta.
    private func bump(_ u: Double) -> Double {
        guard echo > 0, echo < 1 else { return 0 }
        let d = (echo * 1.5 - 0.25 - u) / 0.11
        return exp(-d * d)
    }

    /// Onda sonora: um fio que se abre e afina até sumir.
    private func ripple(_ c: CGPoint, _ radius: CGFloat, _ side: CGFloat) -> Path {
        var p = Path()
        guard echo > 0 else { return p }
        for delay in [0.0, 0.22] {
            let e = (echo - delay) / (1 - delay)
            guard e > 0, e < 1 else { continue }
            let out = CGFloat(1 - pow(1 - e, 3)), width = CGFloat(2.5 * (1 - e))
            p.addPath(circle(c, radius + side * 0.15 * out).strokedPath(StrokeStyle(lineWidth: width)))
        }
        return p
    }
}

/// A única view que acompanha o tempo contínuo.
struct LiveViz: View {
    let model: AppModel
    let style: VizStyle
    /// Percurso total em pontos; define quantos passos bastam para parecer contínuo.
    let travel: CGFloat

    var body: some View {
        let engine = model.engine
        let step = engine.total / Double(max(travel, 1) * 2)
        if model.motion.moving {
            TimelineView(.animation) { _ in shape() }
        } else if engine.isRunning, step < 0.8 {
            TimelineView(.animation(minimumInterval: max(1.0 / 60, step))) { _ in shape() }
        } else {
            // Um passo por segundo já é menor que um pixel: pega carona no relógio dos dígitos.
            let _ = model.seconds
            shape()
        }
    }

    private func shape() -> some View {
        let t = now(), echo = model.motion.echo(at: t)
        return ZStack {
            // O tomate balança inteiro, então a parte apagada acompanha.
            if style == .tomato { VizShape(style: style, part: .track, echo: echo).opacity(0.14) }
            VizShape(style: style,
                     level: model.motion.level(target: model.dial(style, at: t), at: t),
                     body: model.motion.body(at: t),
                     echo: echo,
                     units: model.units)
        }
    }
}
