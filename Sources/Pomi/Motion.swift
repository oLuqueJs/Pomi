import Observation
import SwiftUI

/// Movimento das visualizações como função analítica do tempo: nada é acumulado
/// quadro a quadro, então fica igualmente suave a 60 ou 120 Hz.
@MainActor @Observable
final class Motion {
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
