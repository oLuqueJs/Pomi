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
    @ObservationIgnored private var ringing: TimeInterval = -100
    @ObservationIgnored private var bodyFrom = 1.0
    @ObservationIgnored private var bodyTo = 1.0
    @ObservationIgnored private var settle: Task<Void, Never>?
    @ObservationIgnored let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

    private static let settleTime = 1.6, ringTime = 1.9

    /// Parte de onde o desenho está. `ring` faz o mostrador tocar.
    func kick(offset: Double, body: Double? = nil, ring: Bool = false, at t: TimeInterval) {
        bodyFrom = self.body(at: t)
        if let body { bodyTo = body }
        self.offset = reduceMotion ? 0 : offset
        start = t
        if ring { ringing = t }
        moving = true
        settle?.cancel()
        let wait = max(Self.settleTime, ringing + Self.ringTime - t)
        settle = Task {
            try? await Task.sleep(for: .seconds(wait))
            if !Task.isCancelled { moving = false }
        }
    }

    /// Mola criticamente amortecida: chega ao alvo sem passar dele.
    private func spring(_ t: TimeInterval, _ rate: Double) -> Double {
        let x = rate * max(0, t - start)
        return (1 + x) * exp(-x)
    }

    func level(target: Double, at t: TimeInterval) -> Double { target + offset * spring(t, 6.5) }
    func body(at t: TimeInterval) -> Double { bodyTo + (bodyFrom - bodyTo) * spring(t, 12) }

    func echo(at t: TimeInterval) -> Double {
        let e = (t - ringing) / Self.ringTime
        return reduceMotion || e >= 1 ? 0 : max(0, e)
    }
}
