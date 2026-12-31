import PomiCore
import SwiftUI

/// Todas as visualizações: o tempo restante (`level`, 0…1) como uma única forma.
struct VizShape: Shape {
    var style: VizStyle
    var level: Double
    var amplitude = 0.0
    var time = 0.0
    /// Minutos da fase, para a grade de pontos.
    var units = 25
    /// Encosta o desenho à esquerda, na mesma margem dos números.
    var leading = false

    func path(in r: CGRect) -> Path {
        let side = min(r.width, r.height)
        let c = CGPoint(x: r.midX, y: r.midY)
        let level = min(max(level, 0), 1)
        switch style {
        case .ring:
            guard level > 0.0005 else { return Path() }
            let width = side * 0.05, radius = (side - width) / 2
            let steps = max(2, Int(200 * level)), from = 1 - level
            var p = Path()
            for i in 0...steps {
                let u = from + level * Double(i) / Double(steps)
                let a = (u - 0.25) * 2 * .pi
                // Vibra como uma corda; número inteiro de ondas para fechar sem emenda.
                let rr = radius + amplitude * 0.45 * sin(a * 7 + time * 6)
                let pt = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            if level > 0.9995 { p.closeSubpath() }
            return p.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))

        case .ticks:
            var p = Path()
            let outer = side / 2 - side * 0.01
            for i in 0..<60 {
                let on = min(1, max(0, Double(i + 1) - 60 * (1 - level)))
                guard on > 0.02 else { continue }
                let wave = 1 + amplitude * 0.05 * sin(Double(i) * 0.63 + time * 6)
                let len = side * (i % 5 == 0 ? 0.13 : 0.085) * on * wave
                let a = (Double(i) / 60 - 0.25) * 2 * .pi
                p.move(to: CGPoint(x: c.x + outer * cos(a), y: c.y + outer * sin(a)))
                p.addLine(to: CGPoint(x: c.x + (outer - len) * cos(a), y: c.y + (outer - len) * sin(a)))
            }
            return p.strokedPath(StrokeStyle(lineWidth: max(1.5, side * 0.014), lineCap: .butt))

        case .dots:
            let n = max(1, units)
            func cell(_ cols: Int) -> CGFloat { min(r.width / CGFloat(cols), r.height / CGFloat((n + cols - 1) / cols)) }
            let cols = (1...n).max { cell($0) < cell($1) } ?? 1
            let size = cell(cols), rows = (n + cols - 1) / cols
            let origin = CGPoint(x: leading ? r.minX - size * 0.15 : r.midX - size * CGFloat(cols) / 2, y: r.midY - size * CGFloat(rows) / 2)
            let left = level * Double(n)
            var p = Path()
            for i in 0..<n {
                let on = min(1, max(0, left - Double(i)))
                guard on > 0.001 else { continue }
                let ripple = 1 + amplitude * 0.022 * sin(Double(i % cols + i / cols) * 0.9 - time * 6)
                let d = size * 0.7 * on.squareRoot() * ripple
                p.addEllipse(in: CGRect(x: origin.x + (CGFloat(i % cols) + 0.5) * size - d / 2,
                                        y: origin.y + (CGFloat(i / cols) + 0.5) * size - d / 2, width: d, height: d))
            }
            return p

        case .eclipse:
            let disc = CGRect(x: leading ? r.minX : c.x - side / 2, y: c.y - side / 2, width: side, height: side)
            let shift = side * level + amplitude * 0.8 * sin(time * 5)
            guard shift < side else { return Path(ellipseIn: disc) }
            guard shift > 0 else { return Path() }
            return Path(ellipseIn: disc).subtracting(Path(ellipseIn: disc.offsetBy(dx: shift * 0.8, dy: -shift * 0.6)))

        case .line:
            let h = min(r.height, 6), w = r.width * level
            var p = Path()
            let steps = 60
            guard w > 0.5 else { return p }
            for i in 0...steps {
                let u = Double(i) / Double(steps)
                let y = r.midY + amplitude * 0.6 * sin(u * 16 + time * 7) * sin(u * .pi)
                let pt = CGPoint(x: r.minX + w * u, y: y)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            return p.strokedPath(StrokeStyle(lineWidth: h, lineJoin: .round))

        case .tomato:
            // Balança como gelatina, apoiado na base.
            let wobble = amplitude * 0.007 * sin(time * 9)
            let box = CGRect(x: leading ? r.minX : c.x - side / 2, y: c.y - side / 2, width: side, height: side)
            return TomatoMark(remaining: level).path(in: box).applying(
                CGAffineTransform(translationX: box.midX, y: box.maxY)
                    .scaledBy(x: 1 + wobble, y: 1 - wobble)
                    .translatedBy(x: -box.midX, y: -box.maxY))
        }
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
            TimelineView(.animation) { _ in shape(engine) }
        } else if engine.isRunning, step < 0.8 {
            TimelineView(.animation(minimumInterval: max(1.0 / 60, step))) { _ in shape(engine) }
        } else {
            // Um passo por segundo já é menor que um pixel: pega carona no relógio dos dígitos.
            let _ = model.seconds
            shape(engine)
        }
    }

    private func shape(_ engine: TimerEngine) -> some View {
        let t = now()
        return VizShape(style: style,
                        level: model.motion.level(target: engine.fraction(at: t), at: t),
                        amplitude: model.motion.amplitude(at: t),
                        time: t.truncatingRemainder(dividingBy: 3600),
                        units: Int((engine.total / 60).rounded(.up)),
                        leading: true)
    }
}
