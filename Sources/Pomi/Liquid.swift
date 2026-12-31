import Observation
import SwiftUI

/// Movimento do líquido como função analítica do tempo: nada é acumulado
/// quadro a quadro, então fica igualmente suave a 60 ou 120 Hz.
@MainActor @Observable
final class Liquid {
    /// Só durante a transição redesenhamos na taxa cheia da tela.
    private(set) var moving = false
    @ObservationIgnored private var start: TimeInterval = -100
    @ObservationIgnored private var offset = 0.0
    @ObservationIgnored private var energy = 0.0
    @ObservationIgnored private var settle: Task<Void, Never>?
    @ObservationIgnored let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

    static let duration = 2.6

    func kick(offset: Double, energy: Double, at t: TimeInterval) {
        let leftover = self.energy * decay(t)
        self.offset = offset
        self.energy = max(energy, leftover)
        start = t
        moving = true
        settle?.cancel()
        settle = Task {
            try? await Task.sleep(for: .seconds(Self.duration))
            if !Task.isCancelled { moving = false }
        }
    }

    /// Mola criticamente amortecida: chega ao alvo sem passar dele.
    func level(target: Double, at t: TimeInterval) -> Double {
        let x = 4.6 * max(0, t - start)
        return target + offset * (1 + x) * exp(-x)
    }

    private func decay(_ t: TimeInterval) -> Double {
        let e = t - start
        guard e < Self.duration else { return 0 }
        // Chega a zero exatamente no fim, sem corte visível.
        return exp(-1.5 * e) * (1 - e / Self.duration)
    }

    func amplitude(at t: TimeInterval) -> Double {
        guard !reduceMotion else { return 0 }
        let rise = min(1, (t - start) / 0.18)
        return 13 * energy * decay(t) * rise
    }
}

struct LiquidShape: Shape {
    var level: Double
    var amplitude: Double
    var time: Double

    func path(in r: CGRect) -> Path {
        let y0 = r.minY + r.height * (1 - level)
        guard amplitude > 0.05 else {
            return Path(CGRect(x: r.minX, y: y0, width: r.width, height: max(0, r.maxY - y0)))
        }
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        var x = r.minX
        while true {
            let u = Double((x - r.minX) / r.width)
            let y = sin(u * 5.2 + time * 5.5) * 0.7 + sin(u * 9.1 - time * 4.1) * 0.3
            p.addLine(to: CGPoint(x: x, y: y0 + y * amplitude))
            if x >= r.maxX { break }
            x = min(r.maxX, x + 4)
        }
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
