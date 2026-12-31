import Foundation

public enum Phase: String, Codable, CaseIterable, Sendable {
    case focus, short, long

    public var title: String {
        switch self {
        case .focus: "Foco"
        case .short: "Pausa"
        case .long: "Pausa longa"
        }
    }
}

/// Lógica pura do Pomodoro. Não conhece relógio nem interface: o "agora"
/// (segundos monotônicos) é sempre passado de fora, o que a torna testável.
public struct Engine: Sendable {
    public struct Config: Equatable, Sendable {
        public var focus, short, long: TimeInterval
        public var cycle: Int
        public init(focus: TimeInterval, short: TimeInterval, long: TimeInterval, cycle: Int) {
            self.focus = focus; self.short = short; self.long = long; self.cycle = max(1, cycle)
        }
        public func duration(_ p: Phase) -> TimeInterval {
            switch p { case .focus: focus; case .short: short; case .long: long }
        }
    }

    public enum Status: Equatable, Sendable {
        case idle
        case running(end: TimeInterval)
        case paused(remaining: TimeInterval)
    }

    public private(set) var config: Config
    public private(set) var phase: Phase = .focus
    public private(set) var status: Status = .idle
    /// Focos concluídos no ciclo atual.
    public private(set) var completed = 0
    public private(set) var total: TimeInterval

    public init(config: Config) {
        self.config = config
        total = config.focus
    }

    public var isRunning: Bool { if case .running = status { true } else { false } }
    public var isIdle: Bool { status == .idle }

    public func remaining(at now: TimeInterval) -> TimeInterval {
        switch status {
        case .idle: total
        case .running(let end): max(0, end - now)
        case .paused(let r): r
        }
    }

    public func fraction(at now: TimeInterval) -> Double {
        total > 0 ? min(1, remaining(at: now) / total) : 0
    }

    public mutating func start(at now: TimeInterval) {
        guard !isRunning else { return }
        status = .running(end: now + remaining(at: now))
    }

    public mutating func pause(at now: TimeInterval) {
        guard isRunning else { return }
        status = .paused(remaining: remaining(at: now))
    }

    public mutating func reset() { select(phase) }

    public mutating func select(_ p: Phase) {
        // Voltar ao foco com o ciclo completo (sem fazer a pausa longa) começa outro ciclo.
        if p == .focus, completed >= config.cycle { completed = 0 }
        phase = p
        status = .idle
        total = config.duration(p)
    }

    /// O mostrador tem dois dígitos para minutos.
    public static let maxRemaining: TimeInterval = 99 * 60 + 59

    public mutating func extend(by seconds: TimeInterval, at now: TimeInterval) {
        let s = min(seconds, Self.maxRemaining - remaining(at: now))
        guard s > 0 else { return }
        switch status {
        case .idle: return
        case .running(let end): status = .running(end: end + s)
        case .paused(let r): status = .paused(remaining: r + s)
        }
        total += s
    }

    /// Avança sem contar o foco atual como concluído.
    public mutating func skip() {
        if phase == .long { completed = 0 }
        select(phase == .focus ? .short : .focus)
    }

    /// Se o tempo acabou, avança de fase e devolve a que terminou e sua duração.
    public mutating func finishIfDue(at now: TimeInterval) -> (phase: Phase, duration: TimeInterval)? {
        guard isRunning, remaining(at: now) <= 0 else { return nil }
        let done = (phase, total)
        switch phase {
        case .focus:
            completed += 1
            select(completed >= config.cycle ? .long : .short)
        case .short:
            select(.focus)
        case .long:
            completed = 0
            select(.focus)
        }
        return done
    }

    /// Uma fase já em andamento mantém a duração com que começou.
    public mutating func update(_ c: Config) {
        config = c
        completed = min(completed, c.cycle)
        if isIdle { select(phase) }
    }
}
